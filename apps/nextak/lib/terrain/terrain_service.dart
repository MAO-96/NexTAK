import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../map/map_data_bridge.dart';
import '../src/rust/api/route.dart' show GeoPointDto;
import '../map/offline/raster_downloader.dart' show nextakUserAgent;
import '../src/rust/api/terrain.dart' as rust;

export '../src/rust/api/terrain.dart'
    show
        ExposureSampleDto,
        HlzDto,
        LineOfSightDto,
        TerrainProfilePointDto,
        ViewshedDto;

/// 高程圖磚來源：Terrain Tiles on AWS（Terrarium 編碼，公開資料集）。
/// 來源標示見 NOTICE.md；App 內列在「設定 → 開源與資料來源」。
const terrainTileUrl =
    'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png';

/// 單次分析最多下載的圖磚數（通視 50 公里約 20 張；可視範圍半徑 10 公里約 9–16 張）。
const maxTerrainDownload = 60;

/// 通視分析失敗；`code` 為穩定錯誤碼（`TERRAIN_*`）。
class TerrainException implements Exception {
  const TerrainException(this.code, [this.detail]);
  final String code;
  final String? detail;

  @override
  String toString() => '$code: ${detail ?? ''}';
}

/// 從核心錯誤訊息取出 `TERRAIN_*`／`MAPDATA_*` 錯誤碼。
String terrainErrorCode(Object e) {
  if (e is TerrainException) return e.code;
  final m = RegExp(r'(TERRAIN|MAPDATA)_[A-Z_]+').firstMatch(e.toString());
  return m?.group(0) ?? 'TERRAIN_UNKNOWN';
}

/// Rust 地形計算的介面（測試時替換）。
abstract class TerrainBackend {
  List<TileIdDto> tilesForLine((double, double) a, (double, double) b);
  bool tileValid(Uint8List data);
  List<TileIdDto> tilesForArea((double, double) center, double radiusM);
  Future<List<TileIdDto>> tilesForExposure(
    (double, double) observer,
    List<GeoPointDto> route,
  );
  Future<List<rust.ExposureSampleDto>> routeExposure(
    String path,
    (double, double) observer,
    List<GeoPointDto> route, {
    required double observerHeightM,
    required double targetHeightM,
  });
  Future<rust.ViewshedDto> viewshed(
    String path,
    (double, double) center,
    double radiusM, {
    required double observerHeightM,
    required double targetHeightM,
  });
  Future<rust.LineOfSightDto> lineOfSight(
    String path,
    (double, double) a,
    (double, double) b, {
    required double observerHeightM,
    required double targetHeightM,
  });
  List<TileIdDto> tilesForPoints(List<GeoPointDto> points);
  Future<List<double?>> elevations(String path, List<GeoPointDto> points);
  List<TileIdDto> tilesForHlz((double, double) center, double radiusM);
  Future<rust.HlzDto> hlz(String path, (double, double) center, double radiusM);
}

class RustTerrainBackend implements TerrainBackend {
  const RustTerrainBackend();

  @override
  List<TileIdDto> tilesForLine((double, double) a, (double, double) b) =>
      rust.terrainTilesForLine(lat1: a.$1, lon1: a.$2, lat2: b.$1, lon2: b.$2);

  @override
  bool tileValid(Uint8List data) => rust.terrainTileValid(data: data);

  @override
  List<TileIdDto> tilesForArea((double, double) c, double radiusM) =>
      rust.terrainTilesForArea(lat: c.$1, lon: c.$2, radiusM: radiusM);

  @override
  Future<List<TileIdDto>> tilesForExposure(
    (double, double) o,
    List<GeoPointDto> route,
  ) => rust.terrainTilesForExposure(lat: o.$1, lon: o.$2, route: route);

  @override
  Future<List<rust.ExposureSampleDto>> routeExposure(
    String path,
    (double, double) o,
    List<GeoPointDto> route, {
    required double observerHeightM,
    required double targetHeightM,
  }) => rust.terrainRouteExposure(
    path: path,
    lat: o.$1,
    lon: o.$2,
    route: route,
    observerHeightM: observerHeightM,
    targetHeightM: targetHeightM,
  );

  @override
  Future<rust.ViewshedDto> viewshed(
    String path,
    (double, double) c,
    double radiusM, {
    required double observerHeightM,
    required double targetHeightM,
  }) => rust.terrainViewshed(
    path: path,
    lat: c.$1,
    lon: c.$2,
    radiusM: radiusM,
    observerHeightM: observerHeightM,
    targetHeightM: targetHeightM,
  );

  @override
  Future<rust.LineOfSightDto> lineOfSight(
    String path,
    (double, double) a,
    (double, double) b, {
    required double observerHeightM,
    required double targetHeightM,
  }) => rust.terrainLineOfSight(
    path: path,
    lat1: a.$1,
    lon1: a.$2,
    lat2: b.$1,
    lon2: b.$2,
    observerHeightM: observerHeightM,
    targetHeightM: targetHeightM,
  );

  @override
  List<TileIdDto> tilesForPoints(List<GeoPointDto> points) =>
      rust.terrainTilesForPoints(points: points);

  @override
  Future<List<double?>> elevations(String path, List<GeoPointDto> points) =>
      rust.terrainElevations(path: path, points: points);

  @override
  List<TileIdDto> tilesForHlz((double, double) c, double radiusM) =>
      rust.terrainTilesForHlz(lat: c.$1, lon: c.$2, radiusM: radiusM);

  @override
  Future<rust.HlzDto> hlz(String path, (double, double) c, double radiusM) =>
      rust.terrainHlz(path: path, lat: c.$1, lon: c.$2, radiusM: radiusM);
}

/// 下載一張圖磚；失敗時丟出例外。
typedef TileFetcher = Future<Uint8List> Function(Uri url);

Future<Uint8List> _httpFetch(Uri url) async {
  final r = await http
      .get(url, headers: {'User-Agent': nextakUserAgent})
      .timeout(const Duration(seconds: 20));
  if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode}');
  return r.bodyBytes;
}

/// 通視分析（ROADMAP 1.24）：補下載缺少的高程圖磚到本機快取，再由 Rust 計算。
/// 下載過的區域之後可離線分析。
class TerrainService {
  TerrainService({
    required this.rootDir,
    this.backend = const RustTerrainBackend(),
    this.maps = const RustMapDataBridge(),
    TileFetcher? fetch,
  }) : _fetch = fetch ?? _httpFetch;

  final Directory rootDir;
  final TerrainBackend backend;
  final MapDataBridge maps;
  final TileFetcher _fetch;
  Future<void>? _created;

  String get path => '${rootDir.path}/terrain.mbtiles';

  Future<void> _ensureFile() => _created ??=
      () async {
        await rootDir.create(recursive: true);
        await maps.mbtilesCreate(
          path,
          const TilePackageInfoDto(
            name: 'NexTAK terrain cache',
            format: TileFormat.png,
            minZoom: 12,
            maxZoom: 12,
          ),
        );
      }().catchError((Object e) {
        _created = null;
        throw e;
      });

  /// 確保 `tiles` 都在本機快取；需要下載時先呼叫 `confirmDownload(張數)`：
  /// 下載會讓圖源伺服器知道這附近的區域，使用者拒絕時丟出 `TERRAIN_CANCELLED`。
  Future<void> _ensureTiles(
    List<TileIdDto> tiles, {
    void Function(int done, int total)? onDownload,
    Future<bool> Function(int count)? confirmDownload,
  }) async {
    await _ensureFile();
    final missing = await maps.mbtilesMissingTiles(path, tiles);
    if (missing.isEmpty) return;
    if (missing.length > maxTerrainDownload) {
      // 高緯度圖磚較小，50 公里內也可能超過上限。
      throw const TerrainException('TERRAIN_TOO_MANY_TILES');
    }
    if (confirmDownload != null && !await confirmDownload(missing.length)) {
      throw const TerrainException('TERRAIN_CANCELLED');
    }
    onDownload?.call(0, missing.length);
    final got = <TileDataDto>[];
    var done = 0;
    // 最多 4 條平行下載；中途失敗時已下載的仍存起來，下次不必重下。
    try {
      for (var i = 0; i < missing.length; i += 4) {
        final batch = missing.skip(i).take(4);
        await Future.wait(
          batch.map((id) async {
            final url = Uri.parse(
              terrainTileUrl
                  .replaceFirst('{z}', '${id.z}')
                  .replaceFirst('{x}', '${id.x}')
                  .replaceFirst('{y}', '${id.y}'),
            );
            final Uint8List data;
            try {
              data = await _fetch(url);
            } catch (e) {
              throw TerrainException('TERRAIN_DOWNLOAD', '$e');
            }
            if (!backend.tileValid(data)) {
              throw const TerrainException('TERRAIN_INVALID');
            }
            got.add(TileDataDto(id: id, data: data));
            onDownload?.call(++done, missing.length);
          }),
        );
      }
    } finally {
      if (got.isNotEmpty) await maps.mbtilesPutTiles(path, got);
    }
  }

  /// 通視：`a` 觀測點、`b` 目標點。`onDownload(已下載, 需要)` 回報下載進度。
  Future<rust.LineOfSightDto> analyze(
    (double, double) a,
    (double, double) b, {
    double observerHeightM = 2,
    double targetHeightM = 2,
    void Function(int done, int total)? onDownload,
    Future<bool> Function(int count)? confirmDownload,
  }) async {
    await _ensureTiles(
      backend.tilesForLine(a, b),
      onDownload: onDownload,
      confirmDownload: confirmDownload,
    );
    return backend.lineOfSight(
      path,
      a,
      b,
      observerHeightM: observerHeightM,
      targetHeightM: targetHeightM,
    );
  }

  /// 各點的地面高程（ROADMAP 1.28，公尺）；缺資料的點為 null。
  Future<List<double?>> elevations(
    List<(double, double)> points, {
    void Function(int done, int total)? onDownload,
    Future<bool> Function(int count)? confirmDownload,
  }) async {
    final pts = [
      for (final (lat, lon) in points) GeoPointDto(lat: lat, lon: lon),
    ];
    await _ensureTiles(
      backend.tilesForPoints(pts),
      onDownload: onDownload,
      confirmDownload: confirmDownload,
    );
    return backend.elevations(path, pts);
  }

  /// 直升機降落區坡度檢查（ROADMAP 1.29）：圓心 `center`、半徑 `radiusM`。
  Future<rust.HlzDto> hlz(
    (double, double) center,
    double radiusM, {
    void Function(int done, int total)? onDownload,
    Future<bool> Function(int count)? confirmDownload,
  }) async {
    await _ensureTiles(
      backend.tilesForHlz(center, radiusM),
      onDownload: onDownload,
      confirmDownload: confirmDownload,
    );
    return backend.hlz(path, center, radiusM);
  }

  /// 只用本機快取查高程，不下載（例如自己的位置，避免為此讓伺服器知道所在區域）；
  /// 沒有資料或座標不支援時為 null。
  Future<double?> cachedElevation((double, double) p) async {
    try {
      await _ensureFile();
      final r = await backend.elevations(path, [
        GeoPointDto(lat: p.$1, lon: p.$2),
      ]);
      return r.first;
    } catch (_) {
      return null;
    }
  }

  /// 路線暴露檢查（ROADMAP 1.26）：路線上哪些點會被 `observer` 看到。
  Future<List<rust.ExposureSampleDto>> routeExposure(
    (double, double) observer,
    List<GeoPointDto> route, {
    double observerHeightM = 2,
    double targetHeightM = 2,
    void Function(int done, int total)? onDownload,
    Future<bool> Function(int count)? confirmDownload,
  }) async {
    await _ensureTiles(
      await backend.tilesForExposure(observer, route),
      onDownload: onDownload,
      confirmDownload: confirmDownload,
    );
    return backend.routeExposure(
      path,
      observer,
      route,
      observerHeightM: observerHeightM,
      targetHeightM: targetHeightM,
    );
  }

  /// 可視範圍（ROADMAP 1.25）：從 `center` 看半徑 `radiusM` 內哪裡看得到。
  Future<rust.ViewshedDto> viewshed(
    (double, double) center,
    double radiusM, {
    double observerHeightM = 2,
    double targetHeightM = 2,
    void Function(int done, int total)? onDownload,
    Future<bool> Function(int count)? confirmDownload,
  }) async {
    await _ensureTiles(
      backend.tilesForArea(center, radiusM),
      onDownload: onDownload,
      confirmDownload: confirmDownload,
    );
    return backend.viewshed(
      path,
      center,
      radiusM,
      observerHeightM: observerHeightM,
      targetHeightM: targetHeightM,
    );
  }
}
