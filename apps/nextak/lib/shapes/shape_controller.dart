import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../src/rust/api/route.dart' show GeoPointDto;
import '../src/rust/api/shape.dart';

export '../src/rust/api/route.dart' show GeoPointDto;
export '../src/rust/api/shape.dart' show MapShapeDto, ShapeKindDto;

/// 圖形種類 → CoT 類型（刪除時要帶，TAK 用戶端依此找到同一個物件）。
String shapeCotType(ShapeKindDto k) => switch (k) {
  ShapeKindDto.polyline || ShapeKindDto.polygon => 'u-d-f',
  ShapeKindDto.rectangle => 'u-d-r',
  ShapeKindDto.circle => 'u-d-c-c',
};

/// ARGB → 地圖顏色 `#RRGGBB`（忽略透明度）。
String argbHex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// 可選的線條顏色（ARGB）：黃、紅、藍、綠、橘、白、紫、黑。
const shapeColors = <int>[
  0xFFFFEB3B,
  0xFFF44336,
  0xFF2196F3,
  0xFF4CAF50,
  0xFFFF9800,
  0xFFFFFFFF,
  0xFF9C27B0,
  0xFF000000,
];

/// 填色的透明度（約 25%）。
const shapeFillAlpha = 0x40;

/// 由線條顏色產生半透明填色。
int shapeFillOf(int strokeArgb) =>
    (shapeFillAlpha << 24) | (strokeArgb & 0xFFFFFF);

/// 幾何計算（Rust 核心）；測試時可替換。
abstract class ShapeGeometry {
  List<(double, double)> outline(MapShapeDto shape, {int segments = 48});
  List<(double, double)> rectangle((double, double) a, (double, double) b);
  double distanceM((double, double) a, (double, double) b);
  bool isValid(MapShapeDto shape);
}

class RustShapeGeometry implements ShapeGeometry {
  const RustShapeGeometry();

  static GeoPointDto _p((double, double) p) =>
      GeoPointDto(lat: p.$1, lon: p.$2);

  @override
  List<(double, double)> outline(MapShapeDto shape, {int segments = 48}) => [
    for (final p in shapeOutline(shape: shape, segments: segments))
      (p.lat, p.lon),
  ];

  @override
  List<(double, double)> rectangle((double, double) a, (double, double) b) => [
    for (final p in shapeRectangle(a: _p(a), b: _p(b))) (p.lat, p.lon),
  ];

  @override
  double distanceM((double, double) a, (double, double) b) =>
      shapeDistanceM(a: _p(a), b: _p(b));

  @override
  bool isValid(MapShapeDto shape) => shapeIsValid(shape: shape);
}

/// 圖形分享管道（TAK Server、Mesh）。
abstract class ShapeLink {
  /// 目前能送（已連線）。
  bool get active;

  /// 連線狀態改變時通知（重新連上後補送自己的圖形）。
  Listenable get changes;

  /// 隊友畫的圖形（新增或更新）。
  Stream<MapShapeDto> get shapes;

  /// 被刪除的物件 uid（可能不是圖形，由控制器自行比對）。
  Stream<String> get removed;

  void share(MapShapeDto shape);
  void remove(String uid, String cotType);
}

/// 建立圖形時的身分（與 TAK Server、Mesh 共用 uid 與呼號）。
typedef ShapeIdentity = Future<({String uid, String callsign})> Function();

/// 地圖圖形（ROADMAP 1.14）：自己畫的線、多邊形、矩形、圓形存在本機
/// （`shapes/shapes.json`）並分享給所有已連線的管道，重新連上時補送；
/// 隊友畫的圖形只留在記憶體，過期後移除。
class ShapeController extends ChangeNotifier {
  ShapeController({
    this.rootDir,
    required this.identity,
    this.links = const [],
    this.geometry = const RustShapeGeometry(),
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  /// 存檔資料夾；null 時不存檔（測試用）。
  final Directory? rootDir;
  final ShapeIdentity identity;
  final List<ShapeLink> links;
  final ShapeGeometry geometry;
  final DateTime Function() _clock;
  final Random _random;

  /// 自己圖形的有效期限；重新連線或修改時以新的時間重送。
  static const lifetime = Duration(days: 7);

  /// 收到的圖形過期後再保留多久才移除。
  static const staleGrace = Duration(minutes: 5);

  final Map<String, MapShapeDto> _own = {};
  final Map<String, MapShapeDto> _received = {};

  /// 已刪除、還要請隊友移除的圖形（uid → CoT 類型與刪除時間）。連線恢復時再送，
  /// 保留到原本的有效期限過去（隊友那邊那時也已過期）。
  final Map<String, ({String cotType, int atMs})> _deleted = {};
  final Map<ShapeLink, bool> _wasUp = {};
  final List<StreamSubscription<Object>> _subs = [];
  Timer? _pruneTimer;
  Future<void> _saving = Future.value();

  /// 隱藏隊友圖形（不影響自己的圖形）。
  bool _showReceived = true;
  bool get showReceived => _showReceived;
  set showReceived(bool v) {
    if (v == _showReceived) return;
    _showReceived = v;
    notifyListeners();
  }

  List<MapShapeDto> get own => _own.values.toList(growable: false);
  List<MapShapeDto> get received => _received.values.toList(growable: false);

  /// 要畫在地圖上的圖形。
  List<MapShapeDto> get visible => [
    ..._own.values,
    if (_showReceived) ..._received.values,
  ];

  MapShapeDto? byUid(String uid) => _own[uid] ?? _received[uid];

  bool isOwn(String uid) => _own.containsKey(uid);

  /// 沒有建立者資訊的匯入圖形用的建立者 uid。
  static const importedCreator = 'NEXTAK-IMPORTED';

  /// 自己的 uid（連線改變與新增圖形時更新，房間裡的 uid 會隨陣營改變）；別人建立、從資料包匯入的圖形只存在本機：
  /// 不補送、修改不分享、刪除不要求隊友移除。
  String? _meUid;

  bool _mine(MapShapeDto s) =>
      s.creatorUid.isEmpty || (_meUid != null && s.creatorUid == _meUid);

  /// 匯入資料包裡的圖形（只存本機、不自動分享）；同一 uid 以較新的為準。回傳新增或更新的數量。
  Future<int> importShapes(List<MapShapeDto> list) async {
    _meUid ??= (await identity()).uid;
    var n = 0;
    for (final raw in list) {
      final s = raw.creatorUid.isEmpty
          ? _copy(raw, creatorUid: importedCreator)
          : raw;
      final old = _own[s.uid];
      if (old != null && old.timestampMs >= s.timestampMs) continue;
      if (old != null && _mine(old)) continue;
      // 隊友正在即時分享較新的版本時以即時版本為準。
      final live = _received[s.uid];
      if (live != null && live.timestampMs >= s.timestampMs) continue;
      // 重新匯入自己刪掉的圖形：取消待送的刪除，以免隊友那邊一出現就被刪掉。
      _deleted.remove(s.uid);
      _own[s.uid] = s;
      _received.remove(s.uid);
      n++;
    }
    if (n > 0) {
      await _save();
      notifyListeners();
    }
    return n;
  }

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/shapes.json');

  int _now() => _clock().toUtc().millisecondsSinceEpoch;

  Future<void> init() async {
    _meUid = (await identity()).uid;
    final f = _file;
    if (f != null && await f.exists()) {
      try {
        final data = jsonDecode(await f.readAsString());
        // 舊格式是圖形陣列；新格式另含待送的刪除。
        final list = data is Map<String, dynamic> ? data['shapes'] : data;
        for (final j
            in (list as List<dynamic>).whereType<Map<String, dynamic>>()) {
          final s = shapeFromJson(j);
          if (s != null) _own[s.uid] = s;
        }
        if (data is Map<String, dynamic> && data['deleted'] is List) {
          for (final d
              in (data['deleted'] as List<dynamic>)
                  .whereType<Map<String, dynamic>>()) {
            final uid = d['uid'];
            final type = d['cotType'];
            final at = d['atMs'];
            if (uid is String && type is String && at is int) {
              _deleted[uid] = (cotType: type, atMs: at);
            }
          }
        }
      } on FormatException {
        // 檔案損壞時從空白開始，不讓 App 無法啟動。
      } on TypeError {
        // 同上。
      }
    }
    for (final l in links) {
      _wasUp[l] = l.active;
      l.changes.addListener(() => _onLinkChanged(l));
      _subs.add(l.shapes.listen(_onShape));
      _subs.add(l.removed.listen(_onRemoved));
    }
    _pruneTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      prune();
      unawaited(refreshAging());
    });
    notifyListeners();
  }

  /// 自己的 uid 改變（進出房間、換陣營）後更新，並把新身分建立的圖形送到已連上的管道。
  Future<void> refreshIdentity() async {
    final uid = (await identity()).uid;
    if (uid == _meUid) return;
    _meUid = uid;
    for (final l in links.where((l) => l.active)) {
      _shareMine(l, _now());
    }
    unawaited(_save());
    notifyListeners();
  }

  void _shareMine(ShapeLink l, int now) {
    for (final s in _own.values.where(_mine).toList()) {
      final fresh = _copy(
        s,
        timestampMs: now,
        staleMs: now + lifetime.inMilliseconds,
      );
      _own[s.uid] = fresh;
      l.share(fresh);
    }
  }

  void _onLinkChanged(ShapeLink l) {
    final up = l.active;
    final was = _wasUp[l] ?? false;
    _wasUp[l] = up;
    if (up && !was) {
      final now = _now();
      _shareMine(l, now);
      _dropOldDeletes(now);
      for (final e in _deleted.entries) {
        l.remove(e.key, e.value.cotType);
      }
      unawaited(_save());
    }
  }

  void _onShape(MapShapeDto s) {
    if (_deleted.containsKey(s.uid)) return;
    final stored = _own[s.uid];
    if (stored != null) {
      // 自己的圖形經伺服器或其他節點繞回來時不當成隊友的；從資料包匯入的別人圖形
      // 收到較新的即時版本時，改由即時版本取代（之後跟著隊友更新、刪除、過期）。
      if (_mine(stored) || stored.timestampMs > s.timestampMs) return;
      _own.remove(s.uid);
      unawaited(_save());
    }
    final old = _received[s.uid];
    if (old != null && old.timestampMs > s.timestampMs) return;
    _received[s.uid] = s;
    notifyListeners();
  }

  void _onRemoved(String uid) {
    var changed = _received.remove(uid) != null;
    final stored = _own[uid];
    if (stored != null && !_mine(stored)) {
      // 建立者刪除了：匯入的副本也移除。
      _own.remove(uid);
      unawaited(_save());
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void _dropOldDeletes(int now) =>
      _deleted.removeWhere((_, d) => d.atMs + lifetime.inMilliseconds < now);

  /// 自己的圖形快到有效期限時（剩不到一天），以新的時間重送，連線一直沒斷的隊友也不會讓它過期。
  Future<void> refreshAging() async {
    if (!links.any((l) => l.active)) return;
    final now = _now();
    final soon = now + const Duration(days: 1).inMilliseconds;
    final aging = _own.values
        .where((s) => _mine(s) && s.staleMs < soon)
        .toList();
    if (aging.isEmpty) return;
    for (final s in aging) {
      final fresh = _copy(
        s,
        timestampMs: now,
        staleMs: now + lifetime.inMilliseconds,
      );
      _own[s.uid] = fresh;
      _share(fresh);
    }
    await _save();
  }

  /// 移除過期的隊友圖形。
  void prune() {
    final cutoff = _now() - staleGrace.inMilliseconds;
    final before = _received.length;
    _received.removeWhere((_, s) => s.staleMs < cutoff);
    if (_received.length != before) notifyListeners();
  }

  String _newUid() {
    final hex = List.generate(
      8,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join().toUpperCase();
    return 'NEXTAK-SHP-$hex';
  }

  /// 新增圖形並分享。圖形無效（點數不足、半徑為 0）時回傳 null。
  Future<MapShapeDto?> add({
    required ShapeKindDto kind,
    required List<(double, double)> points,
    double radiusM = 0,
    required String name,
    int strokeArgb = 0xFFFFEB3B,
    bool fill = false,
    String remarks = '',
  }) async {
    final me = await identity();
    _meUid = me.uid;
    final now = _now();
    final s = MapShapeDto(
      uid: _newUid(),
      name: name,
      kind: kind,
      points: [
        for (final (lat, lon) in points) GeoPointDto(lat: lat, lon: lon),
      ],
      radiusM: kind == ShapeKindDto.circle ? radiusM : 0,
      strokeArgb: strokeArgb,
      strokeWeight: 3,
      fillArgb: fill && kind != ShapeKindDto.polyline
          ? shapeFillOf(strokeArgb)
          : null,
      remarks: remarks,
      creatorUid: me.uid,
      creatorCallsign: me.callsign,
      timestampMs: now,
      staleMs: now + lifetime.inMilliseconds,
    );
    if (!geometry.isValid(s)) return null;
    _own[s.uid] = s;
    await _save();
    notifyListeners();
    _share(s);
    return s;
  }

  /// 修改名稱、顏色、填色或備註（同一個 uid，隊友原地更新）。
  Future<void> update(
    String uid, {
    String? name,
    int? strokeArgb,
    bool? fill,
    String? remarks,
  }) async {
    final old = _own[uid];
    if (old == null) return;
    final now = _now();
    final stroke = strokeArgb ?? old.strokeArgb;
    final wantFill = fill ?? old.fillArgb != null;
    final s = _copy(
      old,
      name: name,
      strokeArgb: stroke,
      fillArgb: wantFill && old.kind != ShapeKindDto.polyline
          ? shapeFillOf(stroke)
          : null,
      clearFill: !wantFill,
      remarks: remarks,
      timestampMs: now,
      staleMs: now + lifetime.inMilliseconds,
    );
    _own[uid] = s;
    await _save();
    notifyListeners();
    if (_mine(s)) _share(s);
  }

  /// 刪除自己的圖形並請隊友移除；隊友的圖形只從本機地圖移除（對方再送時會再出現）。
  Future<void> delete(String uid) async {
    final s = _own.remove(uid);
    if (s != null && !_mine(s)) {
      await _save();
      notifyListeners();
      return;
    }
    if (s != null) {
      final type = shapeCotType(s.kind);
      // 記下刪除：目前沒連上的管道在連上時補送（已連上的也會再送一次，無害）。
      _deleted[uid] = (cotType: type, atMs: _now());
      await _save();
      notifyListeners();
      for (final l in links.where((l) => l.active)) {
        l.remove(uid, type);
      }
      return;
    }
    if (_received.remove(uid) != null) notifyListeners();
  }

  void _share(MapShapeDto s) {
    for (final l in links.where((l) => l.active)) {
      l.share(s);
    }
  }

  /// 依序寫入（tmp 再改名），避免同時修改時舊內容蓋掉新內容。
  Future<void> _save() {
    final f = _file;
    if (f == null) return Future.value();
    final data = jsonEncode({
      'shapes': [for (final s in _own.values) shapeToJson(s)],
      'deleted': [
        for (final e in _deleted.entries)
          {'uid': e.key, 'cotType': e.value.cotType, 'atMs': e.value.atMs},
      ],
    });
    return _saving = _saving
        .then((_) async {
          await f.parent.create(recursive: true);
          final tmp = File('${f.path}.tmp');
          await tmp.writeAsString(data);
          await tmp.rename(f.path);
        })
        .catchError((Object _) {
          // 寫入失敗（例如空間不足）時保留記憶體中的內容，下次變更再寫；不讓之後的存檔卡住。
        });
  }

  @override
  void dispose() {
    _pruneTimer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    super.dispose();
  }

  static MapShapeDto _copy(
    MapShapeDto s, {
    String? name,
    int? strokeArgb,
    int? fillArgb,
    bool clearFill = false,
    String? remarks,
    int? timestampMs,
    int? staleMs,
    String? creatorUid,
  }) => MapShapeDto(
    uid: s.uid,
    name: name ?? s.name,
    kind: s.kind,
    points: s.points,
    radiusM: s.radiusM,
    strokeArgb: strokeArgb ?? s.strokeArgb,
    strokeWeight: s.strokeWeight,
    fillArgb: clearFill ? null : (fillArgb ?? s.fillArgb),
    remarks: remarks ?? s.remarks,
    creatorUid: creatorUid ?? s.creatorUid,
    creatorCallsign: s.creatorCallsign,
    timestampMs: timestampMs ?? s.timestampMs,
    staleMs: staleMs ?? s.staleMs,
  );
}

Map<String, Object?> shapeToJson(MapShapeDto s) => {
  'uid': s.uid,
  'name': s.name,
  'kind': s.kind.name,
  'points': [
    for (final p in s.points) [p.lat, p.lon],
  ],
  'radiusM': s.radiusM,
  'strokeArgb': s.strokeArgb,
  'strokeWeight': s.strokeWeight,
  'fillArgb': s.fillArgb,
  'remarks': s.remarks,
  'creatorUid': s.creatorUid,
  'creatorCallsign': s.creatorCallsign,
  'timestampMs': s.timestampMs,
  'staleMs': s.staleMs,
};

MapShapeDto? shapeFromJson(Map<String, dynamic> j) {
  final uid = j['uid'];
  final pts = j['points'];
  final kind = ShapeKindDto.values.where((k) => k.name == j['kind']);
  if (uid is! String || pts is! List || kind.isEmpty) return null;
  final points = <GeoPointDto>[];
  for (final p in pts) {
    if (p is! List || p.length != 2 || p[0] is! num || p[1] is! num) {
      return null;
    }
    points.add(
      GeoPointDto(lat: (p[0] as num).toDouble(), lon: (p[1] as num).toDouble()),
    );
  }
  num n(String k, num d) => j[k] is num ? j[k] as num : d;
  return MapShapeDto(
    uid: uid,
    name: j['name'] as String? ?? '',
    kind: kind.first,
    points: points,
    radiusM: n('radiusM', 0).toDouble(),
    strokeArgb: n('strokeArgb', 0xFFFFEB3B).toInt(),
    strokeWeight: n('strokeWeight', 3).toDouble(),
    fillArgb: j['fillArgb'] is int ? j['fillArgb'] as int : null,
    remarks: j['remarks'] as String? ?? '',
    creatorUid: j['creatorUid'] as String? ?? '',
    creatorCallsign: j['creatorCallsign'] as String? ?? '',
    timestampMs: n('timestampMs', 0).toInt(),
    staleMs: n('staleMs', 0).toInt(),
  );
}
