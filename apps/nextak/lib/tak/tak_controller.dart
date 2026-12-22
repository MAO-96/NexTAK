import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chat/chat_hub.dart';
import '../emergency/emergency_controller.dart'
    show EmergencyAlertDto, EmergencyLink;
import '../exercise/exercise_controller.dart'
    show ExerciseEventDto, ExerciseLink;
import '../markers/marker_controller.dart' show MapMarkerDto, MarkerSharer;
import '../nav/nav_controller.dart' show RouteSharer;
import '../shapes/shape_controller.dart' show MapShapeDto, ShapeLink;
import '../ui/unit_age.dart' show localStaleMs, defaultAgingAfter;
import '../src/rust/api/route.dart' show SharedRouteDto;

import 'location_source.dart';
import 'tak_bridge.dart';
import 'tak_settings.dart';
import 'team.dart';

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
    required this.receivedMs,
    this.agingAfter = defaultAgingAfter,
    this.team,
    this.role,
    this.remarks,
  });

  final String uid;
  final String callsign;
  final double lat;
  final double lon;

  /// 有通訊端點的人員或裝置（可私訊）；否則為標記。
  final bool isContact;
  final String cotType;
  final int staleMs;

  /// 本機收到最後一次更新的時間（UTC 毫秒），淡化顯示用。
  final int receivedMs;

  /// 超過多久沒更新開始淡化（Mesh 依回報間隔放寬）。
  final Duration agingAfter;

  /// 使用者的隊伍顏色與職務（TAK 名稱）；標記為 null。
  final String? team;
  final String? role;

  /// 標記的備註。
  final String? remarks;
}

/// TAK Server 連線、位置回報、單位清單與聊天紀錄。
class TakController extends ChangeNotifier with ChatLog implements ChatHub {
  TakController({
    required this.bridge,
    required this.settingsStore,
    required this.location,
    DateTime Function()? clock,
    this.keepStale,
  }) : _clock = clock ?? DateTime.now;

  final TakBridge bridge;
  final TakSettingsStore settingsStore;
  final LocationSource location;
  final DateTime Function() _clock;

  /// 位置回報間隔。
  static const reportInterval = Duration(seconds: 10);

  /// 自己位置的 stale（對方超過此時間沒收到更新就視為過期）。
  static const selfStale = Duration(minutes: 2);

  /// 單位過期後再保留多久才從地圖移除（地圖上淡化顯示；設定可調，ROADMAP 1.8）。
  Duration get staleGrace => keepStale?.call() ?? defaultStaleGrace;

  static const defaultStaleGrace = Duration(seconds: 30);

  /// 使用者設定的保留時間（DisplaySettings）；null 時用 [defaultStaleGrace]。
  final Duration Function()? keepStale;

  TakServerSettings? _settings;

  /// 裝置固定的 uid；在房間裡改用房間給的 uid（見 [uid]）。
  String? _uid;

  /// 正在連線或已進入房間。
  bool _inRoom = false;
  RoomStatusDto? _room;

  /// 房間裡收到的圖形 uid，重新進入或換陣營時通知移除。
  final Set<String> _roomShapes = {};
  TakStatus _status = TakStatus.idle;
  String? _errorCode;
  String? _serverVersion;
  LocationFix? _fix;
  LocationAccess? _locationAccess;
  final Map<String, TakUnit> _units = {};
  final Map<String, SharedRouteDto> _routes = {};
  StreamSubscription<TakEventDto>? _events;
  StreamSubscription<LocationFix>? _fixes;
  Timer? _timer;

  TakServerSettings? get settings => _settings;

  /// 目前的 uid。房間裡每個陣營各有一個，和裝置 uid 無關：以前建立的標記因此不會
  /// 被當成自己的而送進房間，場地方也無法用 uid 追蹤裝置。
  @override
  String? get uid => _inRoom ? _room?.uid : _uid;

  /// 建立標記、圖形與路線時的身分。
  Future<String> ownUid() async => _room?.uid ?? await settingsStore.uid();

  /// 目前使用的呼號；沒有設定時為空字串。
  String get callsign => _room?.callsign ?? _settings?.callsign ?? '';

  /// 連線對象是房間（不是 TAK Server）。
  bool get inRoom => _inRoom;

  /// 進入房間後的狀態；尚未進入為 null。
  RoomStatusDto? get room => _room;

  /// 房間連線停止、不再重試（資格失效、被移出、房間結束、在別處連線）。
  void Function(String code)? onRoomClosed;

  /// 自己的 uid 改變（進入或離開房間、換陣營）：先前收到的隊友資料要清除。
  VoidCallback? onIdentityChanged;

  /// 可以送出（或在斷線時排隊）標記、路線、演練與警報。房間要先收到自己的身分。
  bool get _canShare => _inRoom ? _room != null : active;
  TakStatus get status => _status;

  /// 最近一次錯誤碼（`TLS_*`、`NET_*`、`TAK_*`）；連上後清除。
  String? get errorCode => _errorCode;
  String? get serverVersion => _serverVersion;
  LocationFix? get fix => _fix;
  LocationAccess? get locationAccess => _locationAccess;
  @override
  bool get active => _status != TakStatus.idle;
  List<TakUnit> get units => _units.values.toList(growable: false);

  /// 隊友分享的路線（含 ATAK 使用者畫的路線）。
  List<SharedRouteDto> get routes => _routes.values.toList(growable: false);

  /// 把路線分享到 TAK Server 的通道（給導航用）。
  late final RouteSharer routeSharer = _TakRouteSharer(this);
  late final MarkerSharer markerSharer = _TakMarkerSharer(this);
  late final ExerciseLink exerciseLink = _TakExerciseLink(this);
  late final EmergencyLink emergencyLink = _TakEmergencyLink(this);
  late final ShapeLink shapeLink = _TakShapeLink(this);
  final _shapes = StreamController<MapShapeDto>.broadcast();
  final _removals = StreamController<String>.broadcast();
  final _emergencies = StreamController<EmergencyAlertDto>.broadcast();
  final _exerciseEvents = StreamController<ExerciseEventDto>.broadcast();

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
    if (_inRoom) {
      // 房間與 TAK Server 共用同一條連線，要先離開房間。
      _errorCode = 'TAK_IN_ROOM';
      notifyListeners();
      return;
    }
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

  /// 連線房間。斷線會自動重連；不再重試時呼叫 [onRoomClosed]。
  Future<void> connectRoom(String url, String credential) async {
    await disconnect();
    _inRoom = true;
    _errorCode = null;
    _status = TakStatus.connecting;
    clearMessages();
    notifyListeners();
    _events = bridge
        .connectRoom(url, credential)
        .listen(_onEvent, onError: (Object _) {});
    await _startLocation();
    _timer = Timer.periodic(reportInterval, (_) => _tick());
  }

  void _onRoom(RoomStatusDto r) {
    final moved = _room?.uid != r.uid;
    _room = r;
    if (r.reset) {
      _units.clear();
      _routes.clear();
      _dropRoomShapes();
    }
    if (moved) {
      clearMessages();
      onIdentityChanged?.call();
    }
    _status = TakStatus.connected;
    _errorCode = null;
    if (r.reset) _sendPosition();
  }

  void _dropRoomShapes() {
    for (final uid in _roomShapes) {
      _removals.add(uid);
    }
    _roomShapes.clear();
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
    if (_inRoom) {
      _inRoom = false;
      _room = null;
      _dropRoomShapes();
      clearMessages();
      onIdentityChanged?.call();
    }
    if (_status != TakStatus.idle) {
      _status = TakStatus.idle;
      _units.clear();
      _routes.clear();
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
    final uid = this.uid;
    if (f == null || uid == null || !active) return;
    if (s == null && !_inRoom) return;
    final now = _clock().toUtc().millisecondsSinceEpoch;
    bridge.sendPosition(
      PositionDto(
        uid: uid,
        callsign: callsign.isEmpty ? uid : callsign,
        lat: f.lat,
        lon: f.lon,
        haeM: f.altitudeM,
        accuracyM: f.accuracyM,
        timestampMs: now,
        staleMs: now + selfStale.inMilliseconds,
      ),
      s?.team ?? defaultTeam,
      s?.role ?? defaultRole,
    );
  }

  void _pruneStale() {
    final now = _clock().toUtc().millisecondsSinceEpoch;
    final before = _units.length + _routes.length;
    _units.removeWhere((_, u) => u.staleMs + staleGrace.inMilliseconds < now);
    _routes.removeWhere((_, r) => r.staleMs + staleGrace.inMilliseconds < now);
    if (_units.length + _routes.length != before) notifyListeners();
  }

  void _onEvent(TakEventDto e) {
    switch (e.kind) {
      case TakEventKind.connecting:
        _status = TakStatus.connecting;
      case TakEventKind.connected:
        // 房間要等收到自己的身分（room 事件）才算連上。
        if (!_inRoom) {
          _status = TakStatus.connected;
          _errorCode = null;
          _sendPosition();
        }
      case TakEventKind.disconnected:
        if (e.retryInMs == null) {
          // 由 disconnect 觸發的停止，狀態已在 disconnect 處理；其餘只發生在房間。
          final code = e.code;
          if (_inRoom && code != null && code != 'STOPPED') {
            onRoomClosed?.call(code);
          }
          return;
        }
        _status = TakStatus.retrying;
        _errorCode = e.code;
      case TakEventKind.serverVersion:
        _serverVersion = e.version;
      case TakEventKind.unit:
        final p = e.position!;
        final received = _clock().toUtc().millisecondsSinceEpoch;
        _units[p.uid] = TakUnit(
          uid: p.uid,
          callsign: p.callsign,
          lat: p.lat,
          lon: p.lon,
          isContact: e.isContact,
          cotType: e.cotType ?? '',
          staleMs: localStaleMs(
            receivedMs: received,
            timestampMs: p.timestampMs,
            staleMs: p.staleMs,
          ),
          receivedMs: received,
          team: e.team,
          role: e.role,
          remarks: e.remarks,
        );
      case TakEventKind.unitRemoved:
        _units.remove(e.uid);
        _routes.remove(e.uid);
        _removals.add(e.uid!);
      case TakEventKind.chat:
        addMessage(e.message!, incoming: true);
      case TakEventKind.chatReceipt:
        final state = receiptStateOfCotType(e.cotType);
        if (state == null || e.uid == null) return;
        if (!applyReceipt(e.uid!, state, from: e.receiptFrom)) return;
      case TakEventKind.route:
        final r = e.route!;
        _routes[r.uid] = r;
      case TakEventKind.exercise:
        _exerciseEvents.add(e.exercise!);
      case TakEventKind.emergency:
        _emergencies.add(e.emergency!);
      case TakEventKind.shape:
        if (_inRoom) _roomShapes.add(e.shape!.uid);
        _shapes.add(e.shape!);
      case TakEventKind.room:
        _onRoom(e.room!);
    }
    notifyListeners();
  }

  @override
  Map<String, String> get contactPeers => {
    for (final u in _units.values.where((u) => u.isContact)) u.uid: u.callsign,
  };

  @override
  bool sendReceipt(ChatDto original, {required bool read}) {
    if (_settings == null && !_inRoom) return false;
    return bridge.sendReceipt(
      original,
      read: read,
      lat: _fix?.lat,
      lon: _fix?.lon,
    );
  }

  /// 送出聊天；回傳 false 表示尚未設定連線。
  @override
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  }) {
    final uid = this.uid;
    final trimmed = text.trim();
    if (_settings == null && !_inRoom) return false;
    if (uid == null || trimmed.isEmpty || !active) return false;
    final m = ChatDto(
      messageId: messageId ?? newMessageId(),
      senderUid: uid,
      senderCallsign: callsign.isEmpty ? uid : callsign,
      toUid: toUid,
      toCallsign: toCallsign,
      text: trimmed,
      timestampMs: _clock().toUtc().millisecondsSinceEpoch,
    );
    final ok = bridge.sendChat(m, lat: _fix?.lat, lon: _fix?.lon);
    if (ok) {
      addMessage(m, incoming: false);
      notifyListeners();
    }
    return ok;
  }

  @override
  void dispose() {
    unawaited(disconnect());
    unawaited(_exerciseEvents.close());
    unawaited(_emergencies.close());
    unawaited(_shapes.close());
    unawaited(_removals.close());
    super.dispose();
  }
}

class _TakRouteSharer implements RouteSharer {
  _TakRouteSharer(this._c);

  final TakController _c;

  @override
  bool get canShare => _c._canShare;

  @override
  Duration get updateInterval => const Duration(seconds: 30);

  @override
  int get maxPoints => 100;

  @override
  void share(SharedRouteDto route) => _c.bridge.sendRoute(route);

  @override
  void remove(String uid) => _c.bridge.deleteRoute(uid);
}

class _TakMarkerSharer implements MarkerSharer {
  _TakMarkerSharer(this._c);

  final TakController _c;

  @override
  bool get canShare => _c._canShare;

  @override
  Listenable get changes => _c;

  @override
  void share(MapMarkerDto marker) => _c.bridge.sendMarker(marker);

  @override
  void remove(String uid, String cotType) =>
      _c.bridge.deleteMarker(uid, cotType);
}

class _TakExerciseLink implements ExerciseLink {
  _TakExerciseLink(this._c);

  final TakController _c;

  @override
  bool get active => _c._canShare;

  @override
  Listenable get changes => _c;

  @override
  Stream<ExerciseEventDto> get events => _c._exerciseEvents.stream;

  @override
  void send(ExerciseEventDto event) => _c.bridge.sendExercise(event);
}

class _TakEmergencyLink implements EmergencyLink {
  _TakEmergencyLink(this._c);

  final TakController _c;

  @override
  bool get active => _c._canShare;

  @override
  Listenable get changes => _c;

  @override
  Stream<EmergencyAlertDto> get alerts => _c._emergencies.stream;

  @override
  Future<bool> send(EmergencyAlertDto alert) async =>
      _c.bridge.sendEmergency(alert);
}

class _TakShapeLink implements ShapeLink {
  _TakShapeLink(this._c);

  final TakController _c;

  /// 只在真正連上時算可送：自動重連期間為 false，重新連上時就會補送全部圖形與刪除。
  @override
  bool get active => _c.status == TakStatus.connected;

  @override
  Listenable get changes => _c;

  @override
  Stream<MapShapeDto> get shapes => _c._shapes.stream;

  @override
  Stream<String> get removed => _c._removals.stream;

  @override
  void share(MapShapeDto shape) => _c.bridge.sendShape(shape);

  @override
  void remove(String uid, String cotType) =>
      _c.bridge.deleteMarker(uid, cotType);
}
