import 'dart:async';

import 'package:flutter/foundation.dart';

import '../l10n/app_localizations.dart';
import '../tak/location_source.dart';
import 'nav_settings.dart';
import 'nav_text.dart';
import 'route_bridge.dart';
import 'routing_service.dart';

/// 把路線分享出去的通道（TAK Server、Mesh）。
abstract class RouteSharer {
  /// 目前能送（已連線）。
  bool get canShare;

  /// 定期更新的最短間隔（Mesh 頻寬小，間隔長）。
  Duration get updateInterval;

  /// 送出的最多路線點數（呼叫端先簡化）。
  int get maxPoints;

  void share(SharedRouteDto route);
  void remove(String uid);
}

/// 語音輸出。
abstract class VoicePrompter {
  Future<void> speak(String text, String languageTag);
  Future<void> stop();
}

/// 自己的身分（uid 與呼號）。
class NavIdentity {
  const NavIdentity({required this.uid, required this.callsign});
  final String uid;
  final String callsign;
}

enum NavPhase { idle, planning, preview, navigating, arrived }

/// 導航：規劃路線、逐步指示（畫面與語音）、偏離重算、抵達、把路線與進度分享給隊友，
/// 抵達或結束後撤除（依設定）。
class NavController extends ChangeNotifier {
  NavController({
    required this.routing,
    required this.bridge,
    required this.location,
    required this.settingsStore,
    required this.identity,
    required this.strings,
    this.sharers = const [],
    this.voice,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final RoutingService routing;
  final RouteBridge bridge;
  final LocationSource location;
  final NavSettingsStore settingsStore;
  final Future<NavIdentity> Function() identity;

  /// 語音與分享文字的語系（目前 App 語系）。
  final AppLocalizations Function() strings;
  final List<RouteSharer> sharers;
  final VoicePrompter? voice;
  final DateTime Function() _clock;

  /// 偏離後兩次重算的最短間隔。
  static const rerouteInterval = Duration(seconds: 15);

  /// 等第一筆定位的上限。
  static const fixTimeout = Duration(seconds: 20);

  /// Mesh 等慢速通道強制更新（重算後）的最短間隔。
  static const minForcedInterval = Duration(seconds: 60);

  NavSettings _settings = const NavSettings();
  NavPhase _phase = NavPhase.idle;
  GeoPointDto? _destination;
  RouteDto? _route;
  NavProgressDto? _progress;
  String? _errorCode;
  LocationFix? _fix;
  StreamSubscription<LocationFix>? _fixes;
  Completer<LocationFix>? _firstFix;
  String? _routeUid;
  final Map<RouteSharer, DateTime> _lastShared = {};
  final Set<String> _announced = {};
  DateTime? _lastReroute;
  bool _rerouting = false;
  bool _shared = false;
  int _routeCounter = 0;

  NavSettings get settings => _settings;
  NavPhase get phase => _phase;
  GeoPointDto? get destination => _destination;
  RouteDto? get route => _route;
  NavProgressDto? get progress => _progress;
  String? get errorCode => _errorCode;
  LocationFix? get fix => _fix;
  bool get active =>
      _phase == NavPhase.navigating || _phase == NavPhase.preview;

  /// 下一個指示。
  ManeuverDto? get nextManeuver {
    final r = _route;
    final i = _progress?.nextManeuver;
    if (r == null) return null;
    if (i == null) {
      return r.maneuvers.length > 1 ? r.maneuvers[1] : r.maneuvers.firstOrNull;
    }
    return i < r.maneuvers.length ? r.maneuvers[i] : null;
  }

  /// 方向箭頭指向的點：下一個指示的位置，沒有時為目的地。
  GeoPointDto? get pointerTarget {
    final r = _route;
    final m = nextManeuver;
    if (r != null && m != null && m.pointIndex < r.points.length) {
      return r.points[m.pointIndex];
    }
    return _destination;
  }

  /// 預計抵達時間。
  DateTime? get eta {
    final r = _route;
    if (r == null) return null;
    final s = _progress?.remainingS ?? r.durationS;
    return _clock().add(Duration(milliseconds: (s * 1000).round()));
  }

  double? get remainingM => _progress?.remainingM ?? _route?.distanceM;

  Future<void> init() async {
    _settings = await settingsStore.load();
    notifyListeners();
  }

  Future<void> updateSettings(NavSettings s) async {
    _settings = s;
    notifyListeners();
    await settingsStore.save(s);
  }

  Future<void> _ensureLocation() async {
    if (_fixes != null) return;
    if (await location.ensureAccess() != LocationAccess.granted) {
      throw const RoutingException('ROUTE_NO_LOCATION');
    }
    _fixes = location.fixes().listen(_onFix, onError: (_) {});
  }

  Future<LocationFix> _currentFix() async {
    await _ensureLocation();
    final f = _fix;
    if (f != null) return f;
    final c = _firstFix ??= Completer<LocationFix>();
    try {
      return await c.future.timeout(fixTimeout);
    } on TimeoutException {
      throw const RoutingException('ROUTE_NO_LOCATION');
    }
  }

  /// 規劃到 `dest` 的路線並進入預覽。
  Future<void> planTo(GeoPointDto dest, {TravelModeDto? mode}) async {
    if (_phase == NavPhase.navigating) await stop();
    if (mode != null && mode != _settings.mode) {
      await updateSettings(_settings.copyWith(mode: mode));
    }
    _destination = dest;
    _route = null;
    _progress = null;
    _errorCode = null;
    _phase = NavPhase.planning;
    notifyListeners();
    try {
      final f = await _currentFix();
      _route = await routing.plan(
        GeoPointDto(lat: f.lat, lon: f.lon),
        dest,
        _settings.mode,
        _settings,
      );
      _phase = NavPhase.preview;
    } on RoutingException catch (e) {
      _errorCode = e.code;
      _phase = NavPhase.idle;
    } catch (e) {
      _errorCode = routeErrorCode(e) ?? 'ROUTE_NOT_FOUND';
      _phase = NavPhase.idle;
    }
    notifyListeners();
  }

  /// 預覽時切換開車／步行並重新規劃。
  Future<void> setMode(TravelModeDto mode) async {
    final d = _destination;
    if (d == null || _phase == NavPhase.navigating) {
      await updateSettings(_settings.copyWith(mode: mode));
      return;
    }
    await planTo(d, mode: mode);
  }

  /// 取消預覽或清除錯誤。
  Future<void> dismiss() async {
    if (_phase == NavPhase.navigating) {
      await stop();
      return;
    }
    _reset();
  }

  /// 開始導航。
  Future<void> start() async {
    final r = _route;
    if (r == null || _phase != NavPhase.preview) return;
    final me = await identity();
    _ownerUid = me.uid;
    _callsign = me.callsign;
    _routeUid =
        '${me.uid}.nav.${_clock().millisecondsSinceEpoch}.${_routeCounter++}';
    _announced.clear();
    _lastShared.clear();
    _shared = false;
    bridge.navStart(r, _settings.arriveRadiusM.toDouble(), _offRouteM);
    _phase = NavPhase.navigating;
    notifyListeners();
    _share(force: true);
    final f = _fix;
    if (f != null) _onFix(f);
    _speakNext(force: true);
  }

  double get _offRouteM => _settings.mode == TravelModeDto.drive ? 40 : 25;

  /// 結束導航（依設定撤除已分享的路線）。
  Future<void> stop() async {
    if (_phase == NavPhase.navigating) {
      _removeShared();
      bridge.navStop();
      unawaited(voice?.stop());
    }
    _reset();
  }

  void _reset() {
    _phase = NavPhase.idle;
    _route = null;
    _progress = null;
    _destination = null;
    _errorCode = null;
    _routeUid = null;
    unawaited(_fixes?.cancel());
    _fixes = null;
    _fix = null;
    _firstFix = null;
    notifyListeners();
  }

  void _onFix(LocationFix f) {
    _fix = f;
    final c = _firstFix;
    if (c != null && !c.isCompleted) c.complete(f);
    if (_phase != NavPhase.navigating) {
      notifyListeners();
      return;
    }
    final p = bridge.navUpdate(f.lat, f.lon, f.accuracyM);
    if (p == null) return;
    _progress = p;
    if (p.arrived) {
      _arrive();
      return;
    }
    _speakNext();
    if (p.offRoute) unawaited(_reroute(f));
    _share();
    notifyListeners();
  }

  Future<void> _reroute(LocationFix f) async {
    final d = _destination;
    final last = _lastReroute;
    if (d == null || _rerouting) return;
    if (last != null && _clock().difference(last) < rerouteInterval) return;
    _rerouting = true;
    _lastReroute = _clock();
    try {
      final r = await routing.plan(
        GeoPointDto(lat: f.lat, lon: f.lon),
        d,
        _settings.mode,
        _settings,
      );
      if (_phase != NavPhase.navigating) return;
      _route = r;
      _progress = null;
      _announced.clear();
      bridge.navStart(r, _settings.arriveRadiusM.toDouble(), _offRouteM);
      _speak(strings().navRerouted);
      _speakNext(force: true);
      _share(force: true);
      notifyListeners();
    } catch (_) {
      // 重算失敗：保留原路線，下一次偏離再試。
    } finally {
      _rerouting = false;
    }
  }

  void _arrive() {
    _phase = NavPhase.arrived;
    bridge.navStop();
    _speak(strings().navArrived);
    _removeShared();
    unawaited(_fixes?.cancel());
    _fixes = null;
    notifyListeners();
  }

  // ------------------------------------------------------------ 語音

  void _speak(String text) {
    final v = voice;
    if (v == null || !_settings.voice) return;
    unawaited(v.speak(text, strings().localeName).catchError((_) {}));
  }

  List<double> get _tiers => _settings.mode == TravelModeDto.drive
      ? const [1000, 300, 60]
      : const [100, 25];

  void _speakNext({bool force = false}) {
    final r = _route;
    if (r == null) return;
    final idx = _progress?.nextManeuver ?? (r.maneuvers.length > 1 ? 1 : null);
    if (idx == null || idx >= r.maneuvers.length) return;
    final m = r.maneuvers[idx];
    final dist = _progress?.distanceToNextM ?? m.distanceM;
    final tiers = _tiers;
    // 找到已進入的最小級距；較大的級距一起標記為已提示。
    int? hit;
    for (var i = 0; i < tiers.length; i++) {
      if (dist <= tiers[i]) hit = i;
    }
    final t = strings();
    if (hit == null) {
      if (force) {
        _speak(spokenInstruction(t, m, dist));
        _announced.add('$idx:start');
      }
      return;
    }
    final key = '$idx:$hit';
    if (_announced.contains(key)) return;
    for (var i = 0; i <= hit; i++) {
      _announced.add('$idx:$i');
    }
    final last = hit == tiers.length - 1;
    _speak(spokenInstruction(t, m, last ? null : dist));
  }

  // ------------------------------------------------------------ 分享

  void _share({bool force = false}) {
    final uid = _routeUid;
    final r = _route;
    if (!_settings.shareWithTeam || uid == null || r == null) return;
    final now = _clock();
    for (final s in sharers) {
      if (!s.canShare) continue;
      final last = _lastShared[s];
      final minGap = force
          ? (s.updateInterval < minForcedInterval
                ? Duration.zero
                : minForcedInterval)
          : s.updateInterval;
      if (last != null && now.difference(last) < minGap) continue;
      s.share(_buildShared(uid, r, s.maxPoints, now));
      _lastShared[s] = now;
      _shared = true;
    }
  }

  SharedRouteDto _buildShared(
    String uid,
    RouteDto r,
    int maxPoints,
    DateTime now,
  ) {
    final p = _progress;
    // 只分享尚未走過的部分：從目前對到路線的位置開始。
    final along = p?.alongM ?? 0;
    final pts = <GeoPointDto>[];
    if (p != null) pts.add(p.snapped);
    for (var i = 0; i < r.points.length; i++) {
      if (r.cumDistM[i] > along + 1) pts.add(r.points[i]);
    }
    if (pts.length < 2) {
      pts
        ..clear()
        ..addAll(r.points);
    }
    final simplified = bridge.simplify(pts, maxPoints);
    final remainingS = p?.remainingS ?? r.durationS;
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    final etaMs = nowMs + (remainingS * 1000).round();
    // 有效期限：預估剩餘時間的兩倍，至少 15 分、最多 12 小時；之後由下一次更新延長。
    final staleS = (remainingS * 2).clamp(15 * 60, 12 * 3600).toDouble();
    return SharedRouteDto(
      uid: uid,
      name: _routeName(),
      ownerUid: _ownerUid ?? '',
      ownerCallsign: _callsign ?? '',
      mode: r.mode,
      points: simplified,
      etaMs: etaMs,
      remainingM: p?.remainingM ?? r.distanceM,
      timestampMs: nowMs,
      staleMs: nowMs + (staleS * 1000).round(),
    );
  }

  String? _callsign;
  String? _ownerUid;

  String _routeName() => '${_callsign ?? 'NexTAK'} NAV';

  void _removeShared() {
    final uid = _routeUid;
    if (uid == null || !_shared || !_settings.autoRemoveOnArrival) return;
    for (final s in sharers) {
      if (s.canShare) s.remove(uid);
    }
    _shared = false;
  }

  @override
  void dispose() {
    unawaited(_fixes?.cancel());
    super.dispose();
  }
}
