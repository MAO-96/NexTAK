import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../nav/nav_controller.dart' show RouteSharer;
import '../nav/route_bridge.dart';

/// 規劃路線（ROADMAP 1.18）：在地圖上逐點規劃的路線，或從資料包匯入的路線（含 ATAK 的
/// `b-m-r`）。存於 `<ApplicationSupport>/routes/plans.json`；可分享給隊友（與導航分享相同的
/// `b-m-r`），可導航到終點，可打包進資料包。
class PlannedRoute {
  const PlannedRoute({
    required this.uid,
    required this.name,
    required this.mode,
    required this.points,
    required this.ownerUid,
    required this.ownerCallsign,
    required this.timestampMs,
    this.imported = false,
    this.shared = false,
  });

  final String uid;
  final String name;
  final TravelModeDto mode;
  final List<GeoPointDto> points;
  final String ownerUid;
  final String ownerCallsign;

  /// 最後修改時間（Unix 毫秒，UTC）；匯入時用來比較新舊。
  final int timestampMs;

  /// 從資料包匯入（別人建立的路線）。
  final bool imported;

  /// 已分享給隊友（刪除時要一併撤回）。
  final bool shared;

  PlannedRoute copyWith({
    String? name,
    TravelModeDto? mode,
    int? timestampMs,
    bool? shared,
  }) => PlannedRoute(
    uid: uid,
    name: name ?? this.name,
    mode: mode ?? this.mode,
    points: points,
    ownerUid: ownerUid,
    ownerCallsign: ownerCallsign,
    timestampMs: timestampMs ?? this.timestampMs,
    imported: imported,
    shared: shared ?? this.shared,
  );

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'mode': mode.name,
    'points': [
      for (final p in points) [p.lat, p.lon],
    ],
    'ownerUid': ownerUid,
    'ownerCallsign': ownerCallsign,
    'timestampMs': timestampMs,
    'imported': imported,
    'shared': shared,
  };

  static PlannedRoute? fromJson(Object? j) {
    if (j is! Map) return null;
    final uid = j['uid'];
    final pts = j['points'];
    if (uid is! String || uid.isEmpty || pts is! List) return null;
    final points = <GeoPointDto>[];
    for (final p in pts) {
      if (p is List && p.length == 2 && p[0] is num && p[1] is num) {
        points.add(
          GeoPointDto(
            lat: (p[0] as num).toDouble(),
            lon: (p[1] as num).toDouble(),
          ),
        );
      }
    }
    if (points.length < 2) return null;
    return PlannedRoute(
      uid: uid,
      name: j['name'] is String ? j['name'] as String : '',
      mode: j['mode'] == TravelModeDto.drive.name
          ? TravelModeDto.drive
          : TravelModeDto.walk,
      points: points,
      ownerUid: j['ownerUid'] is String ? j['ownerUid'] as String : '',
      ownerCallsign: j['ownerCallsign'] is String
          ? j['ownerCallsign'] as String
          : '',
      timestampMs: j['timestampMs'] is int ? j['timestampMs'] as int : 0,
      imported: j['imported'] == true,
      shared: j['shared'] == true,
    );
  }

  /// 轉成分享格式；有效期限從 [nowMs] 起 [lifetime]。[keepTimestamp] 時帶最後修改時間
  /// （打包資料包：匯入端依此比較新舊），否則帶 [nowMs]（即時分享：對方以較新者為準）。
  SharedRouteDto toShared(
    int nowMs,
    Duration lifetime, {
    bool keepTimestamp = false,
  }) => SharedRouteDto(
    uid: uid,
    name: name,
    ownerUid: ownerUid,
    ownerCallsign: ownerCallsign,
    mode: mode,
    points: points,
    timestampMs: keepTimestamp ? timestampMs : nowMs,
    staleMs: nowMs + lifetime.inMilliseconds,
  );

  static PlannedRoute fromShared(SharedRouteDto r, {bool imported = true}) =>
      PlannedRoute(
        uid: r.uid,
        name: r.name,
        mode: r.mode,
        points: r.points,
        ownerUid: r.ownerUid,
        ownerCallsign: r.ownerCallsign,
        timestampMs: r.timestampMs,
        imported: imported,
      );
}

/// 自己的身分。
typedef RoutePlanIdentity = Future<({String uid, String callsign})> Function();

class RoutePlanController extends ChangeNotifier {
  RoutePlanController({
    this.rootDir,
    required this.identity,
    this.sharers = const [],
    this.simplify,
    this.links,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    links?.addListener(flushRemovals);
  }

  /// 通道狀態變化（連上時補送撤回）。
  final Listenable? links;

  final Directory? rootDir;
  final RoutePlanIdentity identity;
  final List<RouteSharer> sharers;

  /// 依通道的點數上限簡化路線（Mesh 封包小）；null 時取等距抽樣。
  final List<GeoPointDto> Function(List<GeoPointDto> points, int max)? simplify;
  final DateTime Function() _clock;

  /// 分享出去的路線在隊友端的有效期限。
  static const sharedLifetime = Duration(hours: 24);

  /// 一條規劃路線最多幾個點（逐點規劃與匯入都適用）。
  static const maxPoints = 500;

  final List<PlannedRoute> _routes = [];

  /// 離線時刪除的已分享路線：uid → 還沒送出撤回的通道（[sharers] 的索引）。
  /// 連線恢復時補送（[flushRemovals]），隊友地圖才不會留著已刪的路線。
  final Map<String, Set<int>> _pendingRemovals = {};
  Future<void> _saving = Future.value();
  int _seq = 0;

  List<PlannedRoute> get routes => List.unmodifiable(_routes);

  PlannedRoute? byUid(String uid) =>
      _routes.where((r) => r.uid == uid).firstOrNull;

  /// 地圖線 id（`plan:<uid>`）→ 路線。
  static const linePrefix = 'plan:';
  PlannedRoute? byLineId(String id) =>
      id.startsWith(linePrefix) ? byUid(id.substring(linePrefix.length)) : null;

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/plans.json');

  Future<void> init() async {
    final f = _file;
    if (f == null || !await f.exists()) return;
    try {
      final j = jsonDecode(await f.readAsString());
      final list = j is Map ? j['routes'] : j;
      if (list is List) {
        for (final x in list) {
          final r = PlannedRoute.fromJson(x);
          if (r != null && byUid(r.uid) == null) _routes.add(r);
        }
      }
      final pending = j is Map ? j['pendingRemovals'] : null;
      if (pending is Map) {
        for (final e in pending.entries) {
          if (e.key is String && e.value is List) {
            final idx = (e.value as List)
                .whereType<int>()
                .where((k) => k >= 0 && k < sharers.length)
                .toSet();
            if (idx.isNotEmpty) _pendingRemovals[e.key as String] = idx;
          }
        }
      }
    } on FormatException {
      // 損壞時從空白開始。
    } on FileSystemException {
      // 同上。
    }
    notifyListeners();
  }

  /// 新增逐點規劃的路線。
  Future<PlannedRoute> add({
    required String name,
    required TravelModeDto mode,
    required List<GeoPointDto> points,
  }) async {
    final me = await identity();
    final now = _clock().toUtc();
    final r = PlannedRoute(
      uid: 'NEXTAK-PLAN-${now.microsecondsSinceEpoch}-${_seq++}',
      name: name,
      mode: mode,
      points: _limit(points, maxPoints),
      ownerUid: me.uid,
      ownerCallsign: me.callsign,
      timestampMs: now.millisecondsSinceEpoch,
    );
    _routes.add(r);
    notifyListeners();
    await _save();
    return r;
  }

  /// 改名稱或交通方式；已分享的路線重新分享一次，讓隊友看到新名稱。
  Future<void> update(String uid, {String? name, TravelModeDto? mode}) async {
    final i = _routes.indexWhere((r) => r.uid == uid);
    if (i < 0) return;
    _routes[i] = _routes[i].copyWith(
      name: name,
      mode: mode,
      timestampMs: _clock().toUtc().millisecondsSinceEpoch,
    );
    notifyListeners();
    await _save();
    // 存檔期間清單可能已變動，重新查一次。
    if (byUid(uid)?.shared ?? false) await share(uid);
  }

  /// 刪除路線；分享過的同時從隊友地圖撤回。
  Future<void> remove(String uid) async {
    final r = byUid(uid);
    if (r == null) return;
    if (r.shared) {
      final left = <int>{};
      for (var k = 0; k < sharers.length; k++) {
        if (sharers[k].canShare) {
          sharers[k].remove(uid);
        } else {
          left.add(k);
        }
      }
      if (left.isNotEmpty) _pendingRemovals[uid] = left;
    }
    _routes.remove(r);
    if (_followUid == uid) _followUid = null;
    notifyListeners();
    await _save();
  }

  /// 補送離線時刪除的撤回（通道連上時自動呼叫）。
  void flushRemovals() {
    if (_pendingRemovals.isEmpty) return;
    var changed = false;
    for (final uid in _pendingRemovals.keys.toList()) {
      final left = _pendingRemovals[uid]!;
      for (final k in left.toList()) {
        if (sharers[k].canShare) {
          sharers[k].remove(uid);
          left.remove(k);
          changed = true;
        }
      }
      if (left.isEmpty) _pendingRemovals.remove(uid);
    }
    if (changed) unawaited(_save());
  }

  /// 經所有已連線的通道分享；回傳送出的通道數。匯入的別人路線先另存成自己的
  /// （新 uid、自己為建立者），不重送或撤回原建立者的路線。
  Future<int> share(String uid) async {
    if (!sharers.any((s) => s.canShare)) return 0;
    var cur = byUid(uid);
    if (cur == null) return 0;
    if (cur.imported) {
      final me = await identity();
      final now = _clock().toUtc();
      final k = _routes.indexWhere((r) => r.uid == uid);
      if (k < 0) return 0;
      cur = _routes[k] = PlannedRoute(
        uid: 'NEXTAK-PLAN-${now.microsecondsSinceEpoch}-${_seq++}',
        name: cur.name,
        mode: cur.mode,
        points: cur.points,
        ownerUid: me.uid,
        ownerCallsign: me.callsign,
        timestampMs: now.millisecondsSinceEpoch,
      );
      notifyListeners();
    }
    final i = _routes.indexOf(cur);
    if (i < 0) return 0;
    final nowMs = _clock().toUtc().millisecondsSinceEpoch;
    final base = _routes[i].toShared(nowMs, sharedLifetime);
    var sent = 0;
    for (final s in sharers) {
      if (!s.canShare) continue;
      final pts = base.points.length <= s.maxPoints
          ? base.points
          : (simplify?.call(base.points, s.maxPoints) ??
                _sample(base.points, s.maxPoints));
      s.share(
        SharedRouteDto(
          uid: base.uid,
          name: base.name,
          ownerUid: base.ownerUid,
          ownerCallsign: base.ownerCallsign,
          mode: base.mode,
          points: pts,
          timestampMs: base.timestampMs,
          staleMs: base.staleMs,
        ),
      );
      sent++;
    }
    if (sent > 0 && !_routes[i].shared) {
      _routes[i] = _routes[i].copyWith(shared: true);
      notifyListeners();
      unawaited(_save());
    }
    return sent;
  }

  /// 匯入資料包的路線；同 uid 只在較新時取代。回傳新增或更新的條數。
  Future<int> importRoutes(List<SharedRouteDto> list) async {
    var n = 0;
    for (final s in list) {
      if (s.uid.isEmpty || s.points.length < 2) continue;
      final incoming = PlannedRoute.fromShared(
        SharedRouteDto(
          uid: s.uid,
          name: s.name,
          ownerUid: s.ownerUid,
          ownerCallsign: s.ownerCallsign,
          mode: s.mode,
          points: _limit(s.points, maxPoints),
          timestampMs: s.timestampMs,
          staleMs: s.staleMs,
        ),
      );
      final i = _routes.indexWhere((r) => r.uid == s.uid);
      if (i < 0) {
        _routes.add(incoming);
      } else if (s.timestampMs > _routes[i].timestampMs) {
        // 自己的路線被自己的舊資料包覆蓋時，保留「自己的」與分享狀態。
        final old = _routes[i];
        _routes[i] = PlannedRoute(
          uid: incoming.uid,
          name: incoming.name,
          mode: incoming.mode,
          points: incoming.points,
          ownerUid: incoming.ownerUid,
          ownerCallsign: incoming.ownerCallsign,
          timestampMs: incoming.timestampMs,
          imported: old.imported,
          shared: old.shared,
        );
        // 跟隨中的路線被新版本取代：檢查點重新計算，從頭開始。
        if (_followUid == s.uid) follow(s.uid);
      } else {
        continue;
      }
      n++;
    }
    if (n > 0) {
      notifyListeners();
      await _save();
    }
    return n;
  }

  /// 超過點數上限時簡化（保留起點與終點）。
  List<GeoPointDto> _limit(List<GeoPointDto> pts, int max) {
    if (pts.length <= max) return List.unmodifiable(pts);
    return List.unmodifiable(simplify?.call(pts, max) ?? _sample(pts, max));
  }

  /// 正在跟隨的路線（ROADMAP 1.22）：走到檢查點時自動回報。
  String? _followUid;

  /// 跟隨中路線的檢查點（路線點的索引，不含起點，最後一個為終點）。
  List<int> _checkpoints = const [];
  int _next = 0;

  /// 第一次進入下一個檢查點範圍的位置；要再有一個不同的位置也在範圍內才算到達，
  /// 避免單一次 GPS 跳動誤報。
  (double, double)? _pendingFix;
  int? _pendingK;

  /// 到檢查點的距離在這以內算到達。
  static const checkpointRadiusM = 30.0;

  /// 檢查點之間至少相隔這麼遠（太密的路線點合併，避免洗版）。
  static const checkpointSpacingM = 100.0;

  /// 一條路線最多幾個檢查點。
  static const maxCheckpoints = 50;

  String? get followingUid => _followUid;

  /// 下一個檢查點的編號（1 起算）。
  int get nextCheckpoint => _next + 1;

  /// 路線點 → 檢查點索引：相隔至少 [spacing]，終點一定是檢查點，最多 [maxCheckpoints] 個。
  static List<int> checkpointsOf(List<GeoPointDto> pts, {double? spacing}) {
    if (pts.length < 2) return const [];
    var gap = spacing ?? checkpointSpacingM;
    while (true) {
      final out = <int>[];
      var last = pts.first;
      for (var k = 1; k < pts.length - 1; k++) {
        if (_distanceM(last.lat, last.lon, pts[k].lat, pts[k].lon) >= gap) {
          out.add(k);
          last = pts[k];
        }
      }
      out.add(pts.length - 1);
      if (out.length <= maxCheckpoints) return out;
      gap *= 2;
    }
  }

  /// 跟隨時到達檢查點是否送聊天回報（沿軌跡返回不回報）。
  bool _report = true;
  bool get reportCheckpoints => _report;

  /// 檢查點總數（跟隨中）。
  int get checkpointCount => _checkpoints.length;

  /// 跟隨中的下一個檢查點位置（方向箭頭用）；沒有跟隨時為 null。
  (double, double)? get nextTarget {
    final uid = _followUid;
    final r = uid == null ? null : byUid(uid);
    if (r == null || _next >= _checkpoints.length) return null;
    final k = _checkpoints[_next];
    if (k >= r.points.length) return null;
    return (r.points[k].lat, r.points[k].lon);
  }

  /// 開始或停止跟隨（[uid] 為 null 停止）。[report] 為 false 時到達檢查點不回報。
  void follow(String? uid, {bool report = true}) {
    final r = uid == null ? null : byUid(uid);
    _report = report;
    _followUid = r?.uid;
    _checkpoints = r == null ? const [] : checkpointsOf(r.points);
    _next = 0;
    _pendingFix = null;
    _pendingK = null;
    notifyListeners();
  }

  /// 目前位置；到達下一個（或再下一個）檢查點時回傳 (路線, 檢查點編號, 是否終點)，
  /// 到達終點後自動停止跟隨。終點不能從起點直接跳到（繞圈路線的終點就在起點旁）。
  ({PlannedRoute route, int index, bool end})? onPosition(
    double lat,
    double lon,
  ) {
    final r = _followUid == null ? null : byUid(_followUid!);
    if (r == null || _next >= _checkpoints.length) return null;
    int? hit;
    final last = _checkpoints.length - 1;
    for (var c = _next; c <= math.min(_next + 1, last); c++) {
      if (c == last && c != _next && _next == 0) continue;
      final k = _checkpoints[c];
      if (k >= r.points.length) break;
      final p = r.points[k];
      if (_distanceM(lat, lon, p.lat, p.lon) <= checkpointRadiusM) {
        hit = c;
        break;
      }
    }
    if (hit == null) {
      _pendingFix = null;
      _pendingK = null;
      return null;
    }
    // 需要兩個不同位置都在範圍內。
    if (_pendingK != hit || _pendingFix == null) {
      _pendingK = hit;
      _pendingFix = (lat, lon);
      return null;
    }
    if (_pendingFix == (lat, lon)) return null;
    _pendingFix = null;
    _pendingK = null;
    final end = hit == last;
    if (end) {
      _followUid = null;
      _checkpoints = const [];
      _next = 0;
    } else {
      _next = hit + 1;
    }
    notifyListeners();
    return (route: r, index: hit + 1, end: end);
  }

  static double _distanceM(double la1, double lo1, double la2, double lo2) {
    const rad = 6371008.8;
    final p1 = la1 * math.pi / 180;
    final p2 = la2 * math.pi / 180;
    final dp = p2 - p1;
    final dl = (lo2 - lo1) * math.pi / 180;
    final h =
        math.sin(dp / 2) * math.sin(dp / 2) +
        math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
    return 2 * rad * math.asin(math.min(1, math.sqrt(h)));
  }

  @override
  void dispose() {
    links?.removeListener(flushRemovals);
    super.dispose();
  }

  static List<GeoPointDto> _sample(List<GeoPointDto> pts, int max) {
    if (max < 2 || pts.length <= max) return pts;
    final step = (pts.length - 1) / (max - 1);
    return [for (var k = 0; k < max; k++) pts[(k * step).round()]];
  }

  Future<void> _save() {
    final f = _file;
    if (f == null) return Future.value();
    final data = jsonEncode({
      'routes': [for (final r in _routes) r.toJson()],
      'pendingRemovals': {
        for (final e in _pendingRemovals.entries) e.key: e.value.toList(),
      },
    });
    return _saving = _saving
        .then((_) async {
          await f.parent.create(recursive: true);
          final tmp = File('${f.path}.tmp');
          await tmp.writeAsString(data);
          await tmp.rename(f.path);
        })
        .catchError((Object _) {
          // 寫入失敗時保留記憶體中的內容，下次變更再寫。
        });
  }
}
