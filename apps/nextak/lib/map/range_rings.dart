import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// 從 (lat, lon) 沿真方位 [bearingDeg] 走 [distM] 公尺的位置（球面近似）。
(double, double) destinationPoint(
  double lat,
  double lon,
  double bearingDeg,
  double distM,
) {
  const r = 6371008.8;
  double rad(double d) => d * math.pi / 180;
  double deg(double r) => r * 180 / math.pi;
  final d = distM / r;
  final b = rad(bearingDeg);
  final p1 = rad(lat);
  final l1 = rad(lon);
  final p2 = math.asin(
    math.sin(p1) * math.cos(d) + math.cos(p1) * math.sin(d) * math.cos(b),
  );
  final l2 =
      l1 +
      math.atan2(
        math.sin(b) * math.sin(d) * math.cos(p1),
        math.cos(d) - math.sin(p1) * math.sin(p2),
      );
  var lonOut = (deg(l2) + 540) % 360 - 180;
  if (lonOut == -180) lonOut = 180;
  return (deg(p2), lonOut);
}

/// 圓的外框（首尾相同）。
List<(double, double)> circlePoints(
  double lat,
  double lon,
  double radiusM, {
  int segments = 72,
}) {
  final pts = [
    for (var i = 0; i < segments; i++)
      destinationPoint(lat, lon, 360 * i / segments, radiusM),
  ];
  return [...pts, pts.first];
}

/// 一組範圍環：同心圓，每圈間隔 [spacingM]，共 [count] 圈。
/// [center] 為 null 時以自己的位置為中心（跟著移動）。
@immutable
class RangeRing {
  const RangeRing({
    required this.id,
    required this.center,
    required this.count,
    required this.spacingM,
    this.bearingLines = false,
  });

  final String id;
  final (double, double)? center;
  final int count;
  final double spacingM;

  /// 是否加畫每 45° 的方位線（靶心）。
  final bool bearingLines;

  bool get followsSelf => center == null;

  double get outerM => count * spacingM;

  /// 要畫的線：每一圈與方位線。`self` 為自己目前的位置（跟隨自己時需要）。
  List<({String id, List<(double, double)> points})> lines(
    (double, double)? self,
  ) {
    final c = center ?? self;
    if (c == null) return const [];
    return [
      for (var k = 1; k <= count; k++)
        (id: 'ring:$id:$k', points: circlePoints(c.$1, c.$2, k * spacingM)),
      if (bearingLines)
        for (var b = 0; b < 360; b += 45)
          (
            id: 'ring:$id:b$b',
            points: [c, destinationPoint(c.$1, c.$2, b.toDouble(), outerM)],
          ),
    ];
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'lat': center?.$1,
    'lon': center?.$2,
    'count': count,
    'spacingM': spacingM,
    'bearingLines': bearingLines,
  };

  static RangeRing? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final count = j['count'];
    final spacing = j['spacingM'];
    final lat = j['lat'];
    final lon = j['lon'];
    if (id is! String || count is! int || spacing is! num) return null;
    if (count < 1 || count > RangeRingController.maxCount || spacing <= 0) {
      return null;
    }
    return RangeRing(
      id: id,
      center: lat is num && lon is num
          ? (lat.toDouble(), lon.toDouble())
          : null,
      count: count,
      spacingM: spacing.toDouble(),
      bearingLines: j['bearingLines'] == true,
    );
  }
}

/// 範圍環與靶心：以地圖上一點或自己為中心的同心距離圈，只在本機（存
/// `shapes/range_rings.json`）。
class RangeRingController extends ChangeNotifier {
  RangeRingController({this.rootDir});

  final Directory? rootDir;

  static const maxCount = 10;
  static const maxSpacingM = 100000.0;

  /// 間隔的建議值（公尺）。
  static const spacings = <double>[50, 100, 250, 500, 1000, 2000, 5000];

  final List<RangeRing> _rings = [];
  int _seq = 0;
  Future<void> _saving = Future.value();

  List<RangeRing> get rings => List.unmodifiable(_rings);

  RangeRing? byId(String id) => _rings.where((r) => r.id == id).firstOrNull;

  /// 路線 id（`ring:<id>:…`）→ 範圍環。
  RangeRing? byLineId(String lineId) {
    final parts = lineId.split(':');
    if (parts.length < 3 || parts.first != 'ring') return null;
    return byId(parts[1]);
  }

  bool get followsSelf => _rings.any((r) => r.followsSelf);

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/range_rings.json');

  Future<void> init() async {
    final f = _file;
    if (f == null || !await f.exists()) return;
    try {
      final list = jsonDecode(await f.readAsString()) as List<dynamic>;
      for (final j in list.whereType<Map<String, dynamic>>()) {
        final r = RangeRing.fromJson(j);
        if (r != null) _rings.add(r);
      }
      _seq = _rings.length;
    } on FormatException {
      // 損壞時從空白開始。
    } on TypeError {
      // 同上。
    }
    notifyListeners();
  }

  /// 新增範圍環；[center] 為 null 時跟著自己。
  Future<RangeRing> add({
    (double, double)? center,
    required int count,
    required double spacingM,
    bool bearingLines = false,
  }) async {
    final r = RangeRing(
      id: 'r${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      center: center,
      count: count.clamp(1, maxCount),
      spacingM: spacingM.clamp(1, maxSpacingM).toDouble(),
      bearingLines: bearingLines,
    );
    _rings.add(r);
    notifyListeners();
    await _save();
    return r;
  }

  Future<void> remove(String id) async {
    final before = _rings.length;
    _rings.removeWhere((r) => r.id == id);
    if (_rings.length == before) return;
    notifyListeners();
    await _save();
  }

  Future<void> clear() async {
    if (_rings.isEmpty) return;
    _rings.clear();
    notifyListeners();
    await _save();
  }

  Future<void> _save() {
    final f = _file;
    if (f == null) return Future.value();
    final data = jsonEncode([for (final r in _rings) r.toJson()]);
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
}
