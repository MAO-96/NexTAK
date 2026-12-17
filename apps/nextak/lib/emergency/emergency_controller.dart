import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../src/rust/api/emergency.dart';

export '../src/rust/api/emergency.dart'
    show EmergencyAlertDto, EmergencyKindDto;

/// 傳送警報的管道（TAK Server、Mesh）。
abstract class EmergencyLink {
  bool get active;

  /// 連線狀態改變時通知（重新連上後立刻重送進行中的警報）。
  Listenable get changes;
  Stream<EmergencyAlertDto> get alerts;
  void send(EmergencyAlertDto alert);
}

/// 發出警報時的身分與位置。
typedef EmergencyIdentity = Future<({String uid, String callsign})> Function();
typedef EmergencyPosition = ({double lat, double lon})? Function();

/// 緊急求救（ADR-027）：發出、取消、接收隊友（含 ATAK）的警報。
///
/// 自己的警報在取消前每 [resendInterval] 以目前位置重送；狀態存在本機，重開 App 仍持續。
/// 收到的警報保留到取消或過期。
class EmergencyController extends ChangeNotifier {
  EmergencyController({
    this.rootDir,
    required this.identity,
    required this.position,
    this.links = const [],
    this.onIncoming,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Directory? rootDir;
  final EmergencyIdentity identity;
  final EmergencyPosition position;
  final List<EmergencyLink> links;

  /// 收到新的（不是重送的）警報時呼叫，例如震動提醒。
  final void Function(EmergencyAlertDto alert)? onIncoming;
  final DateTime Function() _clock;

  static const resendInterval = Duration(seconds: 30);
  static const alertLifetime = Duration(minutes: 2);

  /// 取消要多送幾次（間隔 [resendInterval]），降低對方沒收到而一直顯示的機會。
  static const cancelRepeats = 2;

  EmergencyKindDto? _active;
  ({double lat, double lon})? _lastPosition;
  int _cancelsLeft = 0;
  final Map<String, EmergencyAlertDto> _incoming = {};
  final List<StreamSubscription<EmergencyAlertDto>> _subs = [];
  final Map<EmergencyLink, bool> _wasUp = {};
  Timer? _timer;
  String? _uid;
  String _callsign = '';

  /// 自己目前發出中的警報；null 表示沒有。
  EmergencyKindDto? get active => _active;

  /// 隊友發出、尚未取消或過期的警報（新的在前）。
  List<EmergencyAlertDto> get incoming =>
      _incoming.values.toList()
        ..sort((a, b) => b.timestampMs.compareTo(a.timestampMs));

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/emergency.json');

  Future<void> init() async {
    for (final l in links) {
      _subs.add(l.alerts.listen(_onAlert));
      _wasUp[l] = l.active;
      l.changes.addListener(() => _onLinkChange(l));
    }
    try {
      final j = jsonDecode(await _file!.readAsString());
      if (j is Map) {
        _active = EmergencyKindDto.values
            .where((k) => k.name == j['active'])
            .firstOrNull;
        final lat = j['lat'], lon = j['lon'];
        if (lat is num && lon is num) {
          _lastPosition = (lat: lat.toDouble(), lon: lon.toDouble());
        }
      }
    } catch (_) {}
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    if (_active != null) await _send(cancelled: false);
    notifyListeners();
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    await f.writeAsString(
      jsonEncode({
        'active': ?_active?.name,
        'lat': ?_lastPosition?.lat,
        'lon': ?_lastPosition?.lon,
      }),
    );
  }

  DateTime? _lastSent;

  /// 發出警報（已在發出中時改為新的種類）。
  Future<void> raise(EmergencyKindDto kind) async {
    _active = kind;
    _cancelsLeft = 0;
    await _send(cancelled: false);
    await _save();
    notifyListeners();
  }

  /// 取消自己的警報。
  Future<void> cancel() async {
    if (_active == null) return;
    await _send(cancelled: true);
    _active = null;
    _cancelsLeft = cancelRepeats - 1;
    await _save();
    notifyListeners();
  }

  /// 在地圖上清掉一則收到的警報（只影響本機）。
  void dismiss(String uid) {
    if (_incoming.remove(uid) != null) notifyListeners();
  }

  Future<void> _send({required bool cancelled}) async {
    final id = await identity();
    _uid = id.uid;
    _callsign = id.callsign;
    final p = position() ?? _lastPosition;
    if (p != null) _lastPosition = p;
    final now = _clock().toUtc();
    final alert = EmergencyAlertDto(
      uid: '${id.uid}-9-1-1',
      authorUid: id.uid,
      callsign: id.callsign,
      kind: _active ?? EmergencyKindDto.alert911,
      cancelled: cancelled,
      lat: p?.lat ?? 0,
      lon: p?.lon ?? 0,
      timestampMs: now.millisecondsSinceEpoch,
      staleMs: now.add(alertLifetime).millisecondsSinceEpoch,
    );
    _lastSent = now;
    for (final l in links) {
      if (l.active) l.send(alert);
    }
  }

  void _onLinkChange(EmergencyLink l) {
    final up = l.active, was = _wasUp[l] ?? false;
    _wasUp[l] = up;
    if (up && !was && _active != null) unawaited(_send(cancelled: false));
  }

  void _onAlert(EmergencyAlertDto a) => handle(a);

  /// 處理收到的警報（測試也直接呼叫）。
  void handle(EmergencyAlertDto a) {
    if (_uid != null && a.authorUid == _uid) return;
    if (a.cancelled) {
      if (_incoming.remove(a.uid) != null) notifyListeners();
      return;
    }
    final isNew =
        !_incoming.containsKey(a.uid) || _incoming[a.uid]!.kind != a.kind;
    // 對方沒有位置時（0,0）沿用上一筆位置。
    final prev = _incoming[a.uid];
    _incoming[a.uid] = (a.lat == 0 && a.lon == 0 && prev != null)
        ? EmergencyAlertDto(
            uid: a.uid,
            authorUid: a.authorUid,
            callsign: a.callsign,
            kind: a.kind,
            cancelled: false,
            lat: prev.lat,
            lon: prev.lon,
            timestampMs: a.timestampMs,
            staleMs: a.staleMs,
          )
        : a;
    if (isNew) onIncoming?.call(a);
    notifyListeners();
  }

  /// 每秒：重送自己的警報、補送取消、移除過期的警報（測試也直接呼叫）。
  Future<void> tick() async {
    final now = _clock().toUtc();
    final due =
        _lastSent == null || now.difference(_lastSent!) >= resendInterval;
    if (_active != null && due) {
      await _send(cancelled: false);
    } else if (_active == null && _cancelsLeft > 0 && due) {
      _cancelsLeft--;
      await _send(cancelled: true);
    }
    final ms = now.millisecondsSinceEpoch;
    final before = _incoming.length;
    _incoming.removeWhere((_, a) => a.staleMs < ms);
    if (_incoming.length != before) notifyListeners();
  }

  /// 清除所有資料時呼叫：取消並刪除存檔。
  Future<void> clear() async {
    await cancel();
    _incoming.clear();
    final f = _file;
    if (f != null && await f.exists()) await f.delete();
    notifyListeners();
  }

  String get callsign => _callsign;

  @override
  void dispose() {
    _timer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    super.dispose();
  }
}
