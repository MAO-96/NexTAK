import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'location_source.dart';
import 'tak_bridge.dart';
import 'tak_settings.dart';

/// 連線狀態。
enum TakStatus { idle, connecting, connected, retrying }

/// 地圖上一個由 TAK Server 收到的單位或標記。
class TakUnit {
  const TakUnit({
    required this.uid,
    required this.callsign,
    required this.lat,
    required this.lon,
    required this.isContact,
    required this.cotType,
    required this.staleMs,
  });

  final String uid;
  final String callsign;
  final double lat;
  final double lon;

  /// 有通訊端點的人員或裝置（可私訊）；否則為標記。
  final bool isContact;
  final String cotType;
  final int staleMs;
}

/// 私訊或公開聊天室的識別：null 表示 All Chat Rooms。
typedef ConversationId = String?;

/// TAK Server 連線、位置回報、單位清單與聊天紀錄。
class TakController extends ChangeNotifier {
  TakController({
    required this.bridge,
    required this.settingsStore,
    required this.location,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final TakBridge bridge;
  final TakSettingsStore settingsStore;
  final LocationSource location;
  final DateTime Function() _clock;

  /// 位置回報間隔。
  static const reportInterval = Duration(seconds: 10);

  /// 自己位置的 stale（對方超過此時間沒收到更新就視為過期）。
  static const selfStale = Duration(minutes: 2);

  /// 單位過期後再保留多久才從地圖移除（容忍裝置時鐘誤差）。
  static const staleGrace = Duration(seconds: 30);

  TakServerSettings? _settings;
  String? _uid;
  TakStatus _status = TakStatus.idle;
  String? _errorCode;
  String? _serverVersion;
  LocationFix? _fix;
  LocationAccess? _locationAccess;
  final Map<String, TakUnit> _units = {};
  final List<ChatDto> _messages = [];
  final Set<String> _messageIds = {};
  final Map<ConversationId, int> _unread = {};
  StreamSubscription<TakEventDto>? _events;
  StreamSubscription<LocationFix>? _fixes;
  Timer? _timer;

  TakServerSettings? get settings => _settings;
  String? get uid => _uid;
  TakStatus get status => _status;

  /// 最近一次錯誤碼（`TLS_*`、`NET_*`、`TAK_*`）；連上後清除。
  String? get errorCode => _errorCode;
  String? get serverVersion => _serverVersion;
  LocationFix? get fix => _fix;
  LocationAccess? get locationAccess => _locationAccess;
  bool get active => _status != TakStatus.idle;
  List<TakUnit> get units => _units.values.toList(growable: false);
  List<ChatDto> get messages => List.unmodifiable(_messages);
  int get unreadTotal => _unread.values.fold(0, (a, b) => a + b);
  int unread(ConversationId c) => _unread[c] ?? 0;

  String? _clientSubject;
  int? _caCount;

  /// 已匯入的使用者憑證主體（例如 `CN=user1`）；沒有時為 null。
  String? get clientSubject => _clientSubject;

  /// 已匯入的伺服器 CA 憑證數；沒有時為 null。
  int? get caCount => _caCount;

  Future<void> init() async {
    _settings = await settingsStore.load();
    _uid = await settingsStore.uid();
    // 憑證狀態只用於顯示，讀取失敗不影響啟動。
    try {
      final c = await settingsStore.readClientCert();
      if (c != null) {
        _clientSubject = await bridge.inspectIdentity(
          c,
          await settingsStore.clientPassword(),
        );
      }
      final a = await settingsStore.readCa();
      if (a != null) {
        _caCount = await bridge.inspectCa(a, await settingsStore.caPassword());
      }
    } catch (_) {
      // 忽略
    }
    notifyListeners();
  }

  /// 讀取連線資料包（不儲存）。
  Future<TakPackageDto> readPackage(String path) => bridge.readPackage(path);

  /// 檢查並儲存使用者憑證；密碼錯誤時丟出含 `TLS_*` 錯誤碼的例外。
  Future<String> importClientCert(Uint8List data, String password) async {
    final subject = await bridge.inspectIdentity(data, password);
    await settingsStore.saveClientCert(data, password);
    _clientSubject = subject;
    notifyListeners();
    return subject;
  }

  /// 檢查並儲存伺服器 CA。
  Future<int> importCa(Uint8List data, String password) async {
    final count = await bridge.inspectCa(data, password);
    await settingsStore.saveCa(data, password);
    _caCount = count;
    notifyListeners();
    return count;
  }

  Future<void> saveSettings(TakServerSettings s) async {
    await settingsStore.save(s);
    _settings = s;
    notifyListeners();
  }

  /// 依已儲存的設定與憑證連線。
  Future<void> connect() async {
    final s = _settings;
    if (s == null || s.host.trim().isEmpty) {
      _fail('TAK_CONFIG_INVALID');
      return;
    }
    await disconnect();
    final uid = _uid ??= await settingsStore.uid();
    Uint8List cert = Uint8List(0);
    Uint8List ca = Uint8List(0);
    if (s.tls) {
      final c = await settingsStore.readClientCert();
      final a = await settingsStore.readCa();
      if (c == null) {
        _fail('TAK_NO_CLIENT_CERT');
        return;
      }
      if (a == null) {
        _fail('TAK_NO_CA');
        return;
      }
      cert = c;
      ca = a;
    }
    final config = TakConnectDto(
      host: s.host.trim(),
      port: s.port,
      tls: s.tls,
      clientP12: cert,
      clientPassword: s.tls ? await settingsStore.clientPassword() : '',
      ca: ca,
      caPassword: s.tls ? await settingsStore.caPassword() : '',
      verifyHostname: s.verifyHostname,
      uid: uid,
    );
    _errorCode = null;
    _status = TakStatus.connecting;
    notifyListeners();
    _events = bridge
        .connect(config)
        .listen(
          _onEvent,
          onError: (Object e) => _fail(takErrorCode(e) ?? 'TAK_UNKNOWN'),
        );
    await _startLocation();
    _timer = Timer.periodic(reportInterval, (_) => _tick());
  }

  Future<void> disconnect() async {
    _timer?.cancel();
    _timer = null;
    await _fixes?.cancel();
    _fixes = null;
    final events = _events;
    _events = null;
    if (events != null) {
      await bridge.disconnect();
      await events.cancel();
    }
    if (_status != TakStatus.idle) {
      _status = TakStatus.idle;
      _units.clear();
      notifyListeners();
    }
  }

  void _fail(String code) {
    _errorCode = code;
    _status = TakStatus.idle;
    notifyListeners();
  }

  Future<void> _startLocation() async {
    _locationAccess = await location.ensureAccess();
    notifyListeners();
    if (_locationAccess != LocationAccess.granted) return;
    _fixes = location.fixes().listen((f) {
      final first = _fix == null;
      _fix = f;
      if (first) _sendPosition();
      notifyListeners();
    }, onError: (_) {});
  }

  void _tick() {
    _sendPosition();
    _pruneStale();
  }

  void _sendPosition() {
    final f = _fix;
    final s = _settings;
    final uid = _uid;
    if (f == null || s == null || uid == null || !active) return;
    final now = _clock().toUtc().millisecondsSinceEpoch;
    bridge.sendPosition(
      PositionDto(
        uid: uid,
        callsign: s.callsign.isEmpty ? uid : s.callsign,
        lat: f.lat,
        lon: f.lon,
        haeM: f.altitudeM,
        accuracyM: f.accuracyM,
        timestampMs: now,
        staleMs: now + selfStale.inMilliseconds,
      ),
    );
  }

  void _pruneStale() {
    final now = _clock().toUtc().millisecondsSinceEpoch;
    final before = _units.length;
    _units.removeWhere((_, u) => u.staleMs + staleGrace.inMilliseconds < now);
    if (_units.length != before) notifyListeners();
  }

  void _onEvent(TakEventDto e) {
    switch (e.kind) {
      case TakEventKind.connecting:
        _status = TakStatus.connecting;
      case TakEventKind.connected:
        _status = TakStatus.connected;
        _errorCode = null;
        _sendPosition();
      case TakEventKind.disconnected:
        if (e.retryInMs == null) {
          // 停止（由 disconnect 觸發），狀態已在 disconnect 處理。
          return;
        }
        _status = TakStatus.retrying;
        _errorCode = e.code;
      case TakEventKind.serverVersion:
        _serverVersion = e.version;
      case TakEventKind.unit:
        final p = e.position!;
        _units[p.uid] = TakUnit(
          uid: p.uid,
          callsign: p.callsign,
          lat: p.lat,
          lon: p.lon,
          isContact: e.isContact,
          cotType: e.cotType ?? '',
          staleMs: p.staleMs,
        );
      case TakEventKind.unitRemoved:
        _units.remove(e.uid);
      case TakEventKind.chat:
        _addMessage(e.message!, incoming: true);
    }
    notifyListeners();
  }

  /// 這則訊息屬於哪個對話（從自己的角度）。
  ConversationId conversationOf(ChatDto m) {
    if (m.toUid == null) return null;
    return m.senderUid == _uid ? m.toUid : m.senderUid;
  }

  List<ChatDto> conversation(ConversationId c) =>
      _messages.where((m) => conversationOf(m) == c).toList(growable: false);

  /// 有私訊往來或可私訊的對象：uid → 呼號。
  Map<String, String> get directPeers {
    final peers = <String, String>{};
    for (final u in _units.values.where((u) => u.isContact)) {
      peers[u.uid] = u.callsign;
    }
    for (final m in _messages) {
      final c = conversationOf(m);
      if (c == null) continue;
      peers[c] ??= m.senderUid == _uid ? (m.toCallsign ?? c) : m.senderCallsign;
    }
    return peers;
  }

  void markRead(ConversationId c) {
    if (_unread.remove(c) != null) notifyListeners();
  }

  void _addMessage(ChatDto m, {required bool incoming}) {
    if (!_messageIds.add(m.messageId)) return;
    _messages.add(m);
    _messages.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    if (incoming) {
      final c = conversationOf(m);
      _unread[c] = (_unread[c] ?? 0) + 1;
    }
  }

  /// 送出聊天；回傳 false 表示尚未設定連線。
  bool sendChat(String text, {String? toUid, String? toCallsign}) {
    final s = _settings;
    final uid = _uid;
    final trimmed = text.trim();
    if (s == null || uid == null || trimmed.isEmpty || !active) return false;
    final m = ChatDto(
      messageId: _newMessageId(),
      senderUid: uid,
      senderCallsign: s.callsign.isEmpty ? uid : s.callsign,
      toUid: toUid,
      toCallsign: toCallsign,
      text: trimmed,
      timestampMs: _clock().toUtc().millisecondsSinceEpoch,
    );
    final ok = bridge.sendChat(m, lat: _fix?.lat, lon: _fix?.lon);
    if (ok) {
      _addMessage(m, incoming: false);
      notifyListeners();
    }
    return ok;
  }

  static String _newMessageId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; // UUID v4
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  void dispose() {
    unawaited(disconnect());
    super.dispose();
  }
}
