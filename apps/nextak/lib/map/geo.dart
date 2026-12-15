import 'dart:math' as math;

/// 經緯度範圍（WGS84）。NexTAK 自有型別，不依賴 MapLibre（AGENTS.md §7）。
class GeoBounds {
  const GeoBounds({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  final double west;
  final double south;
  final double east;
  final double north;

  Map<String, Object> toJson() => {
    'west': west,
    'south': south,
    'east': east,
    'north': north,
  };

  factory GeoBounds.fromJson(Map<String, dynamic> j) => GeoBounds(
    west: (j['west'] as num).toDouble(),
    south: (j['south'] as num).toDouble(),
    east: (j['east'] as num).toDouble(),
    north: (j['north'] as num).toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      other is GeoBounds &&
      other.west == west &&
      other.south == south &&
      other.east == east &&
      other.north == north;

  @override
  int get hashCode => Object.hash(west, south, east, north);
}

/// XYZ 圖磚座標（y 由北往南）。
class TileXyz {
  const TileXyz(this.z, this.x, this.y);

  final int z;
  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is TileXyz && other.z == z && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(z, x, y);

  @override
  String toString() => '$z/$x/$y';
}

/// Web Mercator 圖磚計算。
class TileMath {
  static const double maxLat = 85.0511287798;

  static int lonToX(double lon, int z) {
    final n = 1 << z;
    final x = ((lon + 180) / 360 * n).floor();
    return x.clamp(0, n - 1);
  }

  static int latToY(double lat, int z) {
    final n = 1 << z;
    final r = lat.clamp(-maxLat, maxLat) * math.pi / 180;
    final y = ((1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n)
        .floor();
    return y.clamp(0, n - 1);
  }

  /// 某縮放層級涵蓋 [b] 的圖磚範圍（含端點）。跨換日線時 east < west，分兩段計算。
  static List<(int, int, int, int)> ranges(GeoBounds b, int z) {
    final y0 = latToY(b.north, z);
    final y1 = latToY(b.south, z);
    if (b.east >= b.west) {
      return [(lonToX(b.west, z), lonToX(b.east, z), y0, y1)];
    }
    return [
      (lonToX(b.west, z), (1 << z) - 1, y0, y1),
      (0, lonToX(b.east, z), y0, y1),
    ];
  }

  static int count(GeoBounds b, int minZoom, int maxZoom) {
    var total = 0;
    for (var z = minZoom; z <= maxZoom; z++) {
      for (final (x0, x1, y0, y1) in ranges(b, z)) {
        total += (x1 - x0 + 1) * (y1 - y0 + 1);
      }
    }
    return total;
  }

  /// 依縮放層級由低到高列出圖磚。
  static Iterable<TileXyz> tiles(GeoBounds b, int minZoom, int maxZoom) sync* {
    for (var z = minZoom; z <= maxZoom; z++) {
      for (final (x0, x1, y0, y1) in ranges(b, z)) {
        for (var x = x0; x <= x1; x++) {
          for (var y = y0; y <= y1; y++) {
            yield TileXyz(z, x, y);
          }
        }
      }
    }
  }

  /// 容量估計：向量圖磚約 15 KB、點陣圖磚約 25 KB（OpenFreeMap 與常見地形圖實測平均的保守值）。
  static int estimateBytes(int tiles, {required bool vector}) =>
      tiles * (vector ? 15 : 25) * 1024;
}

/// 位元組轉成易讀字串（KB／MB／GB）。
String formatBytes(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
