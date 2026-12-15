import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../basemap.dart';
import '../basemap_store.dart';
import '../geo.dart';
import '../map_data_bridge.dart';

/// 離線下載送出的 User-Agent（OpenFreeMap 等圖源要求可辨識的 App 名稱）。
const nextakUserAgent = 'NexTAK/0.1 (+https://github.com/MAO-96/NexTAK)';

/// 把點陣圖源（ATAK 地圖來源 XML）的指定範圍下載成 MBTiles。
///
/// - 同時最多 [concurrency] 條連線。
/// - 每批先查 MBTiles 已有哪些圖磚，只抓缺的，所以暫停、App 被關掉後都能續傳。
/// - 404／204 視為「該處沒有圖磚」，不算失敗；其他錯誤重試 2 次後記為失敗，續傳時會再試。
class RasterDownloader {
  RasterDownloader({
    required this.store,
    required this.mapData,
    http.Client? client,
    this.concurrency = 4,
    this.batchSize = 64,
  }) : _client = client ?? http.Client();

  final BasemapStore store;
  final MapDataBridge mapData;
  final http.Client _client;
  final int concurrency;
  final int batchSize;

  final Set<String> _running = {};
  final Set<String> _cancelled = {};

  bool isRunning(String basemapId) => _running.contains(basemapId);

  /// 暫停（目前這批完成後停止）。
  void pause(String basemapId) => _cancelled.add(basemapId);

  /// 開始或續傳。完成時回傳最後的底圖狀態。
  Future<Basemap?> run(String basemapId) async {
    if (_running.contains(basemapId)) return null;
    var target = store.byId(basemapId);
    final dl = target?.download;
    if (target == null || dl == null) return null;
    final source = store.byId(dl.sourceId);
    if (source == null || source.kind != BasemapKind.rasterTiles) {
      await store.put(
        target.copyWith(download: dl.copyWith(state: DownloadState.failed)),
      );
      return store.byId(basemapId);
    }

    _running.add(basemapId);
    _cancelled.remove(basemapId);
    var done = 0;
    var bytes = 0;
    var failed = 0;
    try {
      await mapData.mbtilesCreate(
        target.filePath!,
        TilePackageInfoDto(
          name: target.name,
          format: TileFormat.png,
          minZoom: dl.minZoom,
          maxZoom: dl.maxZoom,
          bounds: BoundsDto(
            west: dl.bounds.west,
            south: dl.bounds.south,
            east: dl.bounds.east,
            north: dl.bounds.north,
          ),
          attribution: source.attribution,
        ),
      );
      target = target.copyWith(
        download: dl.copyWith(state: DownloadState.downloading),
      );
      await store.put(target);

      final batch = <TileXyz>[];
      Future<void> flush() async {
        final ids = batch
            .map((t) => TileIdDto(z: t.z, x: t.x, y: t.y))
            .toList();
        batch.clear();
        final missing = await mapData.mbtilesMissingTiles(
          target!.filePath!,
          ids,
        );
        done += ids.length - missing.length;
        final results = <TileDataDto>[];
        var i = 0;
        Future<void> worker() async {
          while (i < missing.length) {
            final t = missing[i++];
            final data = await _fetch(source, t);
            if (data == null) {
              failed++;
            } else {
              done++;
              if (data.isNotEmpty) {
                bytes += data.length;
                results.add(TileDataDto(id: t, data: data));
              }
            }
          }
        }

        await Future.wait(
          List.generate(math.min(concurrency, missing.length), (_) => worker()),
        );
        if (results.isNotEmpty) {
          await mapData.mbtilesPutTiles(target!.filePath!, results);
        }
        target = target!.copyWith(
          download: target!.download!.copyWith(
            doneTiles: done,
            bytes: bytes + (dl.bytes),
            failedTiles: failed,
          ),
        );
        await store.put(target!);
      }

      for (final t in TileMath.tiles(dl.bounds, dl.minZoom, dl.maxZoom)) {
        if (_cancelled.contains(basemapId)) break;
        batch.add(t);
        if (batch.length >= batchSize) await flush();
      }
      if (batch.isNotEmpty && !_cancelled.contains(basemapId)) await flush();

      final paused = _cancelled.contains(basemapId);
      target = target!.copyWith(
        download: target!.download!.copyWith(
          state: paused ? DownloadState.paused : DownloadState.complete,
        ),
      );
      await store.put(target!);
    } catch (_) {
      final cur = store.byId(basemapId);
      if (cur?.download != null) {
        await store.put(
          cur!.copyWith(
            download: cur.download!.copyWith(state: DownloadState.failed),
          ),
        );
      }
    } finally {
      _running.remove(basemapId);
      _cancelled.remove(basemapId);
    }
    return store.byId(basemapId);
  }

  /// 下載一張圖磚。沒有圖磚（404、204）回傳空陣列；失敗回傳 null。
  Future<Uint8List?> _fetch(Basemap source, TileIdDto t) async {
    final url = tileUrl(source, t.z, t.x, t.y);
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final r = await _client
            .get(Uri.parse(url), headers: {'User-Agent': nextakUserAgent})
            .timeout(const Duration(seconds: 30));
        if (r.statusCode == 200) return r.bodyBytes;
        if (r.statusCode == 404 || r.statusCode == 204) return Uint8List(0);
        if (r.statusCode >= 400 && r.statusCode < 500 && r.statusCode != 429) {
          return null;
        }
      } on Exception {
        // 網路錯誤：重試。
      }
      await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
    }
    return null;
  }
}

/// 依 MapLibre 樣板寫法產生單張圖磚網址（`{z} {x} {y} {quadkey} {bbox-epsg-3857}`）。
String tileUrl(Basemap source, int z, int x, int y) {
  final urls = source.tileUrls;
  final template = urls[(x + y) % urls.length];
  final ty = source.tms ? (1 << z) - 1 - y : y;
  var u = template
      .replaceAll('{z}', '$z')
      .replaceAll('{x}', '$x')
      .replaceAll('{y}', '$ty');
  if (u.contains('{quadkey}')) u = u.replaceAll('{quadkey}', quadKey(z, x, y));
  if (u.contains('{bbox-epsg-3857}')) {
    u = u.replaceAll('{bbox-epsg-3857}', bbox3857(z, x, y));
  }
  return u;
}

String quadKey(int z, int x, int y) {
  final b = StringBuffer();
  for (var i = z; i > 0; i--) {
    final mask = 1 << (i - 1);
    var d = 0;
    if (x & mask != 0) d += 1;
    if (y & mask != 0) d += 2;
    b.write(d);
  }
  return b.toString();
}

String bbox3857(int z, int x, int y) {
  const origin = 20037508.342789244;
  final size = 2 * origin / (1 << z);
  final minX = -origin + x * size;
  final maxY = origin - y * size;
  return '$minX,${maxY - size},${minX + size},$maxY';
}
