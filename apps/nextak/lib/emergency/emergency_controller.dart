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

  /// 送出；回傳是否真的交給網路（例如 Mesh 不是 TAK V2 網路時為 false）。
  Future<bool> send(EmergencyAlertDto alert);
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

  /// 收到的警報在本機的過期時間（以收到時間計，不依賴對方的 stale 與時鐘）。
  final Map<String, DateTime> _expires = {};

  /// 本機關閉的警報 uid → 當時的種類；同種類重送不再顯示，取消或改種類時解除。
  final Map<String, EmergencyKindDto> _dismissed = {};
  bool _delivered = true;
  bool _ticking = false;
  Timer? _timer;
  String? _uid;
  String _callsign = '';

  /// 自己目前發出中的警報；null 表示沒有。
  EmergencyKindDto? get active => _active;

  /// 目前有沒有可用的連線。
  bool get reachable => links.any((l) => l.active);

  /// 上一次發出（或取消）是否至少送到一個網路。
  bool get delivered => _delivered;

  /// 隊友警報是否帶有位置（0,0 表示對方沒有定位）。
  static bool hasPosition(EmergencyAlertDto a) => a.lat != 0 || a.lon != 0;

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
        final cancels = j['cancels'];
        if (_active == null && cancels is int) _cancelsLeft = cancels;
        final lat = j['lat'], lon = j['lon'];
        if (lat is num && lon is num) {
          _lastPosition = (lat: lat.toDouble(), lon: lon.toDouble());
        }
      }
    } catch (_) {}
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    final kind = _active;
    if (kind != null) {
      _lastKind = kind;
      await _send(kind, cancelled: false);
    } else if (_cancelsLeft > 0) {
      await _sendCancel();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    await f.writeAsString(
      jsonEncode({
        'active': ?_active?.name,
        'cancels': _cancelsLeft,
        'lat': ?_lastPosition?.lat,
        'lon': ?_lastPosition?.lon,
      }),
    );
  }

  DateTime? _lastSent;

  /// 發出警報（已在發出中時改為新的種類）。
  Future<void> raise(EmergencyKindDto kind) async {
    _active = kind;
    _lastKind = kind;
    _cancelsLeft = 0;
    await _send(kind, cancelled: false);
    await _save();
    notifyListeners();
  }

  /// 取消自己的警報；之後再補送，沒有連線時等連上再送。
  Future<void> cancel() async {
    final kind = _active;
    if (kind == null) return;
    // 先清掉狀態，避免正在進行的重送在取消之後才送出。
    _active = null;
    _cancelsLeft = cancelRepeats;
    notifyListeners();
    if (await _send(kind, cancelled: true)) _cancelsLeft--;
    await _save();
    notifyListeners();
  }

  /// 電子圍籬觸發（ROADMAP 1.11）：送一次「圍籬警報」給隊友（ATAK 相容的 `b-a-g`），
  /// 不會變成持續重送的求救；隊友端過了警報有效時間自動消失。回傳是否送到任一網路。
  Future<bool> sendGeofenceAlert({
    required String fenceId,
    required double lat,
    required double lon,
  }) async {
    final id = await identity();
    // 收到自己的警報（經伺服器或 Mesh 轉回）時要能認出來。
    _uid = id.uid;
    _callsign = id.callsign;
    final now = _clock().toUtc();
    final alert = EmergencyAlertDto(
      // 每次觸發用新的 uid：隊友關掉上一則後，下一次觸發仍會顯示。
      uid: '${id.uid}-geofence-$fenceId-${now.millisecondsSinceEpoch}',
      authorUid: id.uid,
      callsign: id.callsign,
      kind: EmergencyKindDto.geoFenceBreached,
      cancelled: false,
      lat: lat,
      lon: lon,
      timestampMs: now.millisecondsSinceEpoch,
      staleMs: now.add(alertLifetime).millisecondsSinceEpoch,
    );
    var any = false;
    for (final l in links) {
      if (l.active && await l.send(alert)) any = true;
    }
    return any;
  }

  /// 在地圖上清掉一則收到的警報（只影響本機；對方改種類或取消後解除）。
  void dismiss(String uid) {
    final a = _incoming.remove(uid);
    _expires.remove(uid);
    if (a != null) {
      _dismissed[uid] = a.kind;
      notifyListeners();
    }
  }

  /// 本機定位更新（沒有任何連線時也記住最後位置，發出警報時使用）。
  void notePosition(double lat, double lon) =>
      _lastPosition = (lat: lat, lon: lon);

  /// 送出；回傳是否至少送到一個網路。發出中的警報在身分查詢期間被取消時不送。
  Future<bool> _send(EmergencyKindDto kind, {required bool cancelled}) async {
    final id = await identity();
    _uid = id.uid;
    _callsign = id.callsign;
    if (!cancelled && _active != kind) return false;
    final p = position() ?? _lastPosition;
    if (p != null) _lastPosition = p;
    final now = _clock().toUtc();
    final alert = EmergencyAlertDto(
      uid: '${id.uid}-9-1-1',
      authorUid: id.uid,
      callsign: id.callsign,
      kind: kind,
      cancelled: cancelled,
      lat: p?.lat ?? 0,
      lon: p?.lon ?? 0,
      timestampMs: now.millisecondsSinceEpoch,
      staleMs: now.add(alertLifetime).millisecondsSinceEpoch,
    );
    _lastSent = now;
    var any = false;
    for (final l in links) {
      if (l.active && await l.send(alert)) any = true;
    }
    if (_delivered != any) {
      _delivered = any;
      notifyListeners();
    }
    return any;
  }

  EmergencyKindDto _lastKind = EmergencyKindDto.alert911;

  void _onLinkChange(EmergencyLink l) {
    final up = l.active, was = _wasUp[l] ?? false;
    _wasUp[l] = up;
    if (up && !was) {
      final kind = _active;
      if (kind != null) {
        unawaited(_send(kind, cancelled: false));
      } else if (_cancelsLeft > 0) {
        unawaited(_sendCancel());
      }
    }
    notifyListeners();
  }

  Future<void> _sendCancel() async {
    if (await _send(_lastKind, cancelled: true)) {
      _cancelsLeft--;
      await _save();
    }
  }

  void _onAlert(EmergencyAlertDto a) => handle(a);

  /// 處理收到的警報（測試也直接呼叫）。
  void handle(EmergencyAlertDto a) {
    if (_uid != null && a.authorUid == _uid) return;
    if (a.cancelled) {
      _dismissed.remove(a.uid);
      _expires.remove(a.uid);
      if (_incoming.remove(a.uid) != null) notifyListeners();
      return;
    }
    final dismissedKind = _dismissed[a.uid];
    if (dismissedKind == a.kind) return;
    _dismissed.remove(a.uid);
    _expires[a.uid] = _clock().toUtc().add(alertLifetime);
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
    final before = _incoming.length;
    _expires.removeWhere((uid, at) {
      if (!at.isBefore(now)) return false;
      _incoming.remove(uid);
      return true;
    });
    if (_incoming.length != before) notifyListeners();
    // 前一次還在送時不重疊。
    if (_ticking) return;
    final due =
        _lastSent == null || now.difference(_lastSent!) >= resendInterval;
    if (!due) return;
    _ticking = true;
    _lastSent = now;
    try {
      final kind = _active;
      if (kind != null) {
        await _send(kind, cancelled: false);
      } else if (_cancelsLeft > 0) {
        await _sendCancel();
      }
    } finally {
      _ticking = false;
    }
  }

  /// 清除所有資料時呼叫：取消並刪除存檔。
  Future<void> clear() async {
    await cancel();
    _incoming.clear();
    _expires.clear();
    _dismissed.clear();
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
