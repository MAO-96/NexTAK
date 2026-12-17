import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../chat/chat_hub.dart';
import '../ui/unit_age.dart' show localStaleMs, defaultAgingAfter;
import '../emergency/emergency_controller.dart'
    show EmergencyAlertDto, EmergencyLink;
import '../exercise/exercise_controller.dart'
    show ExerciseEventDto, ExerciseLink;
import '../markers/marker_controller.dart' show MapMarkerDto, MarkerSharer;
import '../nav/nav_controller.dart' show RouteSharer;
import '../shapes/shape_controller.dart' show MapShapeDto, ShapeLink;
import '../src/rust/api/route.dart' show SharedRouteDto;
import '../src/rust/api/core.dart' show PositionDto;
import '../tak/location_source.dart';
import '../tak/tak_controller.dart' show TakUnit;
import '../tak/team.dart';
import 'mesh_bridge.dart';
import 'mesh_link.dart';
import 'mesh_settings.dart';

/// 電台連線狀態。
enum MeshStatus { idle, connecting, handshaking, ready, reconnecting }

/// 自己在 Mesh 上的身分（與 TAK Server 連線共用 uid 與呼號）。
class MeshIdentity {
  const MeshIdentity({
    required this.uid,
    required this.callsign,
    this.team = defaultTeam,
    this.role = defaultRole,
  });

  final String uid;
  final String callsign;

  /// 隊伍顏色與職務（TAK 名稱），寫進 TAK 模組封包。
  final String team;
  final String role;
}

/// Meshtastic 電台：BLE 連線、握手、TAK 位置與聊天收發、頻道與區域設定（ROADMAP 0.6）。
class MeshController extends ChangeNotifier with ChatLog implements ChatHub {
  MeshController({
    required this.bridge,
    required this.link,
    required this.location,
    required this.settingsStore,
    required this.identity,
    this.appVersion = '0.1.0',
    DateTime Function()? clock,
    this.keepStale,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final MeshBridge bridge;
  final MeshLink link;
  final LocationSource location;
  final MeshSettingsStore settingsStore;
  final Future<MeshIdentity> Function() identity;
  final String appVersion;
  final DateTime Function() _clock;
  final Random _random;

  /// 預設位置廣播間隔：LoRa 頻寬有限，比 TAK Server 慢。
  static const defaultReportInterval = Duration(seconds: 60);

  /// 可選的位置廣播間隔。
  static const reportIntervals = [
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
  ];

  /// 可在 App 裡選的電台角色（其他角色仍保留，只是不在選單）。
  static const deviceRoles = ['CLIENT', 'CLIENT_MUTE', 'TAK', 'TAK_TRACKER'];

  /// 自己位置的有效期限。
  static const selfStale = Duration(minutes: 5);

  /// 心跳間隔。
  static const heartbeatInterval = Duration(minutes: 5);

  /// 補讀間隔（避免漏掉通知）。
  static const pollInterval = Duration(seconds: 15);

  /// 聊天內容上限（位元組）。
  static const maxChatBytes = 200;

  /// 單位過期後再保留多久才從地圖移除（地圖上淡化顯示；設定可調，ROADMAP 1.8）。
  Duration get staleGrace => keepStale?.call() ?? defaultStaleGrace;

  static const defaultStaleGrace = Duration(seconds: 30);

  /// 使用者設定的保留時間（DisplaySettings）；null 時用 [defaultStaleGrace]。
  final Duration Function()? keepStale;

  MeshStatus _status = MeshStatus.idle;
  Duration _reportInterval = defaultReportInterval;
  String? _errorCode;
  MeshSavedRadio? _saved;
  MeshIdentity? _me;
  MeshRadioDto? _radio;
  List<MeshNodeDto> _nodes = const [];
  LocationFix? _fix;
  int _undecodable = 0;
  int _reconnectAttempt = 0;
  final Map<String, TakUnit> _units = {};
  final Map<String, SharedRouteDto> _routes = {};
  StreamSubscription<void>? _dataSub;
  StreamSubscription<void>? _lostSub;
  StreamSubscription<LocationFix>? _fixes;
  Timer? _reportTimer;
  Timer? _heartbeatTimer;
  Timer? _pollTimer;
  Timer? _reconnectTimer;
  Future<void> _io = Future.value();
  bool _draining = false;
  bool _drainAgain = false;

  bool get supported => bridge.supported;
  MeshStatus get status => _status;

  /// 最近一次錯誤碼（`BLE_*`、`MESH_*`）。
  String? get errorCode => _errorCode;
  MeshSavedRadio? get savedRadio => _saved;
  MeshRadioDto? get radio => _radio;

  /// 目前的位置廣播間隔。
  Duration get reportInterval => _reportInterval;
  List<MeshNodeDto> get nodes => _nodes;
  LocationFix? get fix => _fix;

  /// 收到但無法解讀的 TAK 封包數。
  int get undecodable => _undecodable;
  List<TakUnit> get units => _units.values.toList(growable: false);

  /// 隊友經 Mesh 分享的路線。
  List<SharedRouteDto> get routes => _routes.values.toList(growable: false);

  /// 把路線分享到 Mesh 的通道（給導航用）。LoRa 頻寬小：最多 17 點、5 分鐘更新一次。
  late final RouteSharer routeSharer = _MeshRouteSharer(this);
  late final MarkerSharer markerSharer = _MeshMarkerSharer(this);
  late final ExerciseLink exerciseLink = _MeshExerciseLink(this);
  late final EmergencyLink emergencyLink = _MeshEmergencyLink(this);
  late final ShapeLink shapeLink = _MeshShapeLink(this);
  final _shapes = StreamController<MapShapeDto>.broadcast();
  final _removals = StreamController<String>.broadcast();
  final _emergencies = StreamController<EmergencyAlertDto>.broadcast();
  final _exerciseEvents = StreamController<ExerciseEventDto>.broadcast();

  @override
  String? get uid => _me?.uid;

  @override
  bool get active => _status == MeshStatus.ready;

  bool get connectedOrTrying => _status != MeshStatus.idle;

  /// 電台需要先設定 LoRa 區域才會發射。
  bool get needsRegion => _radio?.ready == true && _radio?.region == 'UNSET';

  @override
  Map<String, String> get contactPeers => {
    for (final u in _units.values.where((u) => u.isContact)) u.uid: u.callsign,
  };

  Future<void> init() async {
    _saved = await settingsStore.load();
    final secs = await settingsStore.loadReportSeconds();
    if (secs != null) _reportInterval = Duration(seconds: secs);
    notifyListeners();
    if (supported && _saved?.autoConnect == true) {
      unawaited(connectSaved());
    }
  }

  /// 掃描附近的 Meshtastic 電台。
  Stream<MeshRadioDevice> scan() async* {
    await link.ensureReady();
    yield* link.scan();
  }

  Future<void> connectSaved() async {
    final s = _saved;
    if (s != null) await connect(MeshRadioDevice(id: s.id, name: s.name));
  }

  /// 連線到電台並握手。
  Future<void> connect(MeshRadioDevice device) async {
    await disconnect(remember: false);
    _saved = MeshSavedRadio(
      id: device.id,
      name: device.name,
      autoConnect: true,
    );
    await settingsStore.save(_saved!);
    _errorCode = null;
    _status = MeshStatus.connecting;
    notifyListeners();
    _me = await identity();
    final ok = await _openLink(device.id);
    if (!ok) {
      _status = MeshStatus.idle;
      notifyListeners();
      return;
    }
    await _handshake(fresh: true);
    await _startLocation();
    _reportTimer = Timer.periodic(reportInterval, (_) => _tick());
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      final hb = bridge.heartbeat();
      if (hb != null) unawaited(_write([hb]));
    });
    _pollTimer = Timer.periodic(pollInterval, (_) => unawaited(_drain()));
  }

  Future<bool> _openLink(String id) async {
    try {
      await link.ensureReady();
      await link.connect(id);
    } catch (e) {
      _errorCode = meshErrorCode(e) ?? 'BLE_CONNECT_FAILED';
      notifyListeners();
      return false;
    }
    _dataSub = link.dataAvailable.listen((_) => unawaited(_drain()));
    _lostSub = link.lost.listen((_) => _onLost());
    return true;
  }

  Future<void> _handshake({required bool fresh}) async {
    _status = MeshStatus.handshaking;
    notifyListeners();
    final me = _me!;
    final start = fresh
        ? bridge.open(
            MeshSelfDto(
              uid: me.uid,
              callsign: me.callsign,
              appVersion: appVersion,
              team: me.team,
              role: me.role,
            ),
            _random.nextInt(1 << 32),
          )
        : bridge.restart();
    await _write([start]);
  }

  void _onLost() {
    if (_status == MeshStatus.idle) return;
    _status = MeshStatus.reconnecting;
    _errorCode = 'BLE_CONNECTION_LOST';
    _cancelLinkSubs();
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final delay = Duration(seconds: min(60, 5 << min(_reconnectAttempt, 4)));
    _reconnectAttempt++;
    _reconnectTimer = Timer(delay, () async {
      final s = _saved;
      if (s == null || _status != MeshStatus.reconnecting) return;
      if (await _openLink(s.id)) {
        _reconnectAttempt = 0;
        await _handshake(fresh: false);
      } else {
        _status = MeshStatus.reconnecting;
        notifyListeners();
        _scheduleReconnect();
      }
    });
  }

  void _cancelLinkSubs() {
    unawaited(_dataSub?.cancel());
    unawaited(_lostSub?.cancel());
    _dataSub = null;
    _lostSub = null;
  }

  /// 中斷連線。`remember` 為 true 時（使用者手動中斷）下次啟動不自動重連。
  Future<void> disconnect({bool remember = true}) async {
    _reportTimer?.cancel();
    _heartbeatTimer?.cancel();
    _pollTimer?.cancel();
    _reconnectTimer?.cancel();
    _reportTimer = _heartbeatTimer = _pollTimer = _reconnectTimer = null;
    await _fixes?.cancel();
    _fixes = null;
    _cancelLinkSubs();
    final bye = bridge.close();
    if (_status != MeshStatus.idle) {
      if (bye != null && _status == MeshStatus.ready) {
        try {
          await link.write(bye);
        } catch (_) {
          // 已斷線
        }
      }
      await link.disconnect();
      _status = MeshStatus.idle;
      _units.clear();
      _routes.clear();
      _radio = null;
      if (remember && _saved != null) {
        _saved = MeshSavedRadio(
          id: _saved!.id,
          name: _saved!.name,
          autoConnect: false,
        );
        await settingsStore.save(_saved!);
      }
      notifyListeners();
    }
  }

  /// 依序寫入封包，之後讀取回應。
  Future<void> _write(List<Uint8List> packets) {
    final next = _io.then((_) async {
      for (final p in packets) {
        await link.write(p);
      }
    });
    _io = next.catchError((Object e) {
      _errorCode = meshErrorCode(e) ?? 'BLE_WRITE_FAILED';
      notifyListeners();
    });
    return _io.then((_) => _drain());
  }

  /// 把電台佇列裡的 FromRadio 讀到空為止。
  Future<void> _drain() async {
    if (_draining) {
      _drainAgain = true;
      return;
    }
    if (_status == MeshStatus.idle || _status == MeshStatus.reconnecting) {
      return;
    }
    _draining = true;
    try {
      do {
        _drainAgain = false;
        while (true) {
          final data = await link.read();
          if (data.isEmpty) break;
          final now = _clock().toUtc().millisecondsSinceEpoch;
          for (final e in await bridge.handle(data, now)) {
            _onEvent(e);
          }
        }
      } while (_drainAgain);
    } catch (e) {
      _errorCode = meshErrorCode(e) ?? 'BLE_READ_FAILED';
    } finally {
      _draining = false;
      notifyListeners();
    }
  }

  void _onEvent(MeshEventDto e) {
    switch (e.kind) {
      case MeshEventKind.radioChanged:
        _radio = bridge.radio();
      case MeshEventKind.ready:
        _radio = bridge.radio();
        _nodes = bridge.nodes();
        _status = MeshStatus.ready;
        _errorCode = null;
        _sendPosition();
      case MeshEventKind.rebooted:
        _status = MeshStatus.handshaking;
        unawaited(_write([bridge.restart()]));
      case MeshEventKind.node:
        _nodes = bridge.nodes();
      case MeshEventKind.unit:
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
          // 隊友通常用相同回報間隔：錯過兩次回報才淡化。
          agingAfter: _reportInterval * 2 > defaultAgingAfter
              ? _reportInterval * 2
              : defaultAgingAfter,
          team: e.team,
          role: e.role,
          remarks: e.remarks,
        );
      case MeshEventKind.chat:
        // 一般 Meshtastic 文字不是 TAK GeoChat，對方不認得回條。
        if (e.nativeText) _nativeTextIds.add(e.message!.messageId);
        addMessage(e.message!, incoming: true);
      case MeshEventKind.chatReceipt:
        final state = receiptStateOfCotType(e.cotType);
        if (state != null && e.uid != null) {
          applyReceipt(e.uid!, state, from: e.receiptFrom);
        }
      case MeshEventKind.undecodable:
        _undecodable++;
      case MeshEventKind.route:
        final r = e.route!;
        _routes[r.uid] = r;
      case MeshEventKind.removed:
        _units.remove(e.uid);
        _routes.remove(e.uid);
        _removals.add(e.uid!);
      case MeshEventKind.exercise:
        _exerciseEvents.add(e.exercise!);
      case MeshEventKind.emergency:
        _emergencies.add(e.emergency!);
      case MeshEventKind.shape:
        _shapes.add(e.shape!);
    }
  }

  Future<void> _startLocation() async {
    if (await location.ensureAccess() != LocationAccess.granted) return;
    _fixes = location.fixes().listen((f) {
      final first = _fix == null;
      _fix = f;
      if (first) _sendPosition();
      notifyListeners();
    }, onError: (_) {});
  }

  void _tick() {
    _sendPosition();
    final now = _clock().toUtc().millisecondsSinceEpoch;
    final before = _units.length + _routes.length;
    _units.removeWhere((_, u) => u.staleMs + staleGrace.inMilliseconds < now);
    _routes.removeWhere((_, r) => r.staleMs + staleGrace.inMilliseconds < now);
    if (_units.length + _routes.length != before) notifyListeners();
  }

  void _sendPosition() {
    final f = _fix;
    final me = _me;
    if (f == null || me == null || !active) return;
    final now = _clock().toUtc().millisecondsSinceEpoch;
    unawaited(
      bridge
          .positionPackets(
            PositionDto(
              uid: me.uid,
              callsign: me.callsign,
              lat: f.lat,
              lon: f.lon,
              haeM: f.altitudeM,
              accuracyM: f.accuracyM,
              timestampMs: now,
              staleMs: now + selfStale.inMilliseconds,
            ),
          )
          .then(_write, onError: _fail),
    );
  }

  void _fail(Object e) {
    _errorCode = meshErrorCode(e) ?? 'MESH_UNKNOWN';
    notifyListeners();
  }

  @override
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  }) {
    final me = _me;
    final trimmed = text.trim();
    if (me == null || trimmed.isEmpty || !active) return false;
    // LoRa 封包有限，聊天內容上限 200 位元組（ADR-012；Rust 也會檢查）。
    if (utf8.encode(trimmed).length > maxChatBytes) {
      _fail('MESH_TOO_LARGE');
      return false;
    }
    final m = ChatDto(
      messageId: messageId ?? newMessageId(),
      senderUid: me.uid,
      senderCallsign: me.callsign,
      toUid: toUid,
      toCallsign: toCallsign,
      text: trimmed,
      timestampMs: _clock().toUtc().millisecondsSinceEpoch,
    );
    unawaited(
      bridge
          .chatPackets(m, lat: _fix?.lat, lon: _fix?.lon)
          .then(_write, onError: _fail),
    );
    addMessage(m, incoming: false);
    notifyListeners();
    return true;
  }

  final Set<String> _nativeTextIds = {};

  /// LoRa 頻寬有限：只回已讀回條（已讀包含送達），不回送達回條。
  @override
  bool sendReceipt(ChatDto original, {required bool read}) {
    // 不需要回的（送達、一般文字）視為已處理；沒連上時回 false，之後再試。
    if (!read || _nativeTextIds.contains(original.messageId)) return true;
    if (!active) return false;
    unawaited(
      bridge.receiptPackets(original, read: true).then(_write, onError: _fail),
    );
    return true;
  }

  void _shareRoute(SharedRouteDto r) {
    if (!active) return;
    unawaited(bridge.routePackets(r).then(_write, onError: _fail));
  }

  void _removeRoute(String uid) {
    if (!active) return;
    // 刪除封包送兩次，降低 LoRa 掉包造成路線殘留的機會。
    unawaited(
      bridge
          .deleteRoutePackets(uid)
          .then((p) => _write([...p, ...p]), onError: _fail),
    );
  }

  void _shareMarker(MapMarkerDto m) {
    if (!active) return;
    unawaited(bridge.markerPackets(m).then(_write, onError: _fail));
  }

  /// 送出警報；不是 TAK V2 網路（沒有封包）或失敗時回傳 false。
  Future<bool> _sendEmergency(EmergencyAlertDto a) async {
    if (!active) return false;
    try {
      final packets = await bridge.emergencyPackets(a);
      if (packets.isEmpty) return false;
      await _write(packets);
      return true;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  void _sendExercise(ExerciseEventDto e) {
    if (!active) return;
    unawaited(bridge.exercisePackets(e).then(_write, onError: _fail));
  }

  void _shareShape(MapShapeDto s) {
    if (!active) return;
    unawaited(bridge.shapePackets(s).then(_write, onError: _fail));
  }

  void _removeMarker(String uid, String cotType) {
    if (!active) return;
    // 刪除封包送兩次，降低 LoRa 掉包造成標記殘留的機會。
    unawaited(
      bridge
          .deleteMarkerPackets(uid, cotType)
          .then((p) => _write([...p, ...p]), onError: _fail),
    );
  }

  /// 解析頻道網址（給確認畫面）；格式錯誤時丟出含 `MESH_*` 錯誤碼的例外。
  MeshChannelUrlDto parseChannelUrl(String url) => bridge.parseChannelUrl(url);

  /// 依頻道網址設定電台。
  Future<void> joinChannel(String url, {required bool add}) async {
    await _write(await bridge.joinPackets(url, add: add));
    _radio = bridge.radio();
    notifyListeners();
  }

  /// 設定 LoRa 區域。
  Future<void> setRegion(String region) async {
    await _write(await bridge.regionPackets(region));
    _radio = bridge.radio();
    notifyListeners();
  }

  /// 設定位置廣播間隔；連線中立刻套用。
  Future<void> setReportInterval(Duration interval) async {
    if (interval <= Duration.zero) return;
    _reportInterval = interval;
    await settingsStore.saveReportSeconds(interval.inSeconds);
    if (_reportTimer != null) {
      _reportTimer!.cancel();
      _reportTimer = Timer.periodic(interval, (_) => _tick());
    }
    notifyListeners();
  }

  /// 設定電台角色。TAK 類角色會一併寫入目前的隊伍色與職務；電台套用後會重開機，
  /// App 會自動重新握手。
  Future<void> setDeviceRole(String role) async {
    _pushSelf(_me = await identity());
    await _write(await bridge.rolePackets(role));
    _radio = bridge.radio();
    notifyListeners();
  }

  void _pushSelf(MeshIdentity me) {
    bridge.setSelf(
      MeshSelfDto(
        uid: me.uid,
        callsign: me.callsign,
        appVersion: appVersion,
        team: me.team,
        role: me.role,
      ),
    );
  }

  /// 把電台名稱設成自己的呼號。
  Future<void> syncOwnerName() async {
    final me = _me = await identity();
    _pushSelf(me);
    final short = me.callsign
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    await _write(
      await bridge.ownerPackets(
        me.callsign,
        short.isEmpty ? 'NTAK' : short.substring(0, min(4, short.length)),
      ),
    );
    _radio = bridge.radio();
    notifyListeners();
  }

  /// 目前頻道的分享網址。
  String? get channelUrl => bridge.channelUrl();

  List<String> get regions => bridge.regions();

  @override
  void dispose() {
    unawaited(disconnect(remember: false));
    unawaited(_exerciseEvents.close());
    unawaited(_emergencies.close());
    unawaited(_shapes.close());
    unawaited(_removals.close());
    super.dispose();
  }
}

class _MeshRouteSharer implements RouteSharer {
  _MeshRouteSharer(this._c);

  final MeshController _c;

  @override
  bool get canShare => _c.active;

  @override
  Duration get updateInterval => const Duration(minutes: 5);

  @override
  int get maxPoints => 17;

  @override
  void share(SharedRouteDto route) => _c._shareRoute(route);

  @override
  void remove(String uid) => _c._removeRoute(uid);
}

class _MeshMarkerSharer implements MarkerSharer {
  _MeshMarkerSharer(this._c);

  final MeshController _c;

  @override
  bool get canShare => _c.active;

  @override
  Listenable get changes => _c;

  @override
  void share(MapMarkerDto marker) => _c._shareMarker(marker);

  @override
  void remove(String uid, String cotType) => _c._removeMarker(uid, cotType);
}

class _MeshExerciseLink implements ExerciseLink {
  _MeshExerciseLink(this._c);

  final MeshController _c;

  @override
  bool get active => _c.active;

  @override
  Listenable get changes => _c;

  @override
  Stream<ExerciseEventDto> get events => _c._exerciseEvents.stream;

  @override
  void send(ExerciseEventDto event) => _c._sendExercise(event);
}

class _MeshEmergencyLink implements EmergencyLink {
  _MeshEmergencyLink(this._c);

  final MeshController _c;

  @override
  bool get active => _c.active;

  @override
  Listenable get changes => _c;

  @override
  Stream<EmergencyAlertDto> get alerts => _c._emergencies.stream;

  @override
  Future<bool> send(EmergencyAlertDto alert) => _c._sendEmergency(alert);
}

class _MeshShapeLink implements ShapeLink {
  _MeshShapeLink(this._c);

  final MeshController _c;

  @override
  bool get active => _c.active;

  @override
  Listenable get changes => _c;

  @override
  Stream<MapShapeDto> get shapes => _c._shapes.stream;

  @override
  Stream<String> get removed => _c._removals.stream;

  @override
  void share(MapShapeDto shape) => _c._shareShape(shape);

  @override
  void remove(String uid, String cotType) => _c._removeMarker(uid, cotType);
}
