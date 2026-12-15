import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../geo.dart';
import 'raster_downloader.dart' show nextakUserAgent;

/// MapLibre 離線區域（樣式網址底圖，例如 OpenFreeMap 向量圖）的狀態。
class VectorRegion {
  const VectorRegion({
    required this.id,
    required this.name,
    required this.basemapId,
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
    this.completed = 0,
    this.required = 0,
    this.bytes = 0,
    this.complete = false,
    this.paused = false,
    this.error,
  });

  final int id;
  final String name;
  final String basemapId;
  final GeoBounds bounds;
  final int minZoom;
  final int maxZoom;
  final int completed;
  final int required;
  final int bytes;
  final bool complete;
  final bool paused;

  /// 錯誤碼（MapLibre 的 `TILE_COUNT_LIMIT_EXCEEDED` 等，或 NexTAK 的 `MAP_OFFLINE_SIZE_EXCEEDED`）。
  final String? error;

  VectorRegion copyWith({
    int? completed,
    int? required,
    int? bytes,
    bool? complete,
    bool? paused,
    String? error,
  }) => VectorRegion(
    id: id,
    name: name,
    basemapId: basemapId,
    bounds: bounds,
    minZoom: minZoom,
    maxZoom: maxZoom,
    completed: completed ?? this.completed,
    required: required ?? this.required,
    bytes: bytes ?? this.bytes,
    complete: complete ?? this.complete,
    paused: paused ?? this.paused,
    error: error ?? this.error,
  );
}

/// MapLibre 原生離線區域的包裝，介面不外露 MapLibre 型別（測試可替換）。
abstract class VectorOfflineEngine {
  Future<void> init();
  Future<List<VectorRegion>> list();
  Future<VectorRegion> download({
    required String styleUrl,
    required String basemapId,
    required String name,
    required GeoBounds bounds,
    required int minZoom,
    required int maxZoom,
    required void Function(VectorRegion) onUpdate,
  });
  Future<void> pause(int id);
  Future<void> resume(int id);
  Future<void> delete(int id);
}

class MapLibreOfflineEngine implements VectorOfflineEngine {
  @override
  Future<void> init() async {
    // OpenFreeMap 條款：最多 4 條平行連線、User-Agent 可辨識 App。
    await ml.setOfflineMaxConcurrentRequests(
      maxRequests: 4,
      maxRequestsPerHost: 4,
    );
    await ml.setHttpHeaders({'User-Agent': nextakUserAgent});
  }

  VectorRegion _from(ml.OfflineRegion r, [ml.OfflineRegionStatus? s]) {
    final d = r.definition;
    return VectorRegion(
      id: r.id,
      name: r.metadata['name'] as String? ?? '#${r.id}',
      basemapId: r.metadata['basemapId'] as String? ?? '',
      bounds: GeoBounds(
        west: d.bounds.southwest.longitude,
        south: d.bounds.southwest.latitude,
        east: d.bounds.northeast.longitude,
        north: d.bounds.northeast.latitude,
      ),
      minZoom: d.minZoom.round(),
      maxZoom: d.maxZoom.round(),
      completed: s?.completedResourceCount ?? 0,
      required: s?.requiredResourceCount ?? 0,
      bytes: s?.completedResourceSize ?? 0,
      complete: s?.isComplete ?? false,
      // 重開 App 後未完成的區域不會自動下載，視為暫停，由使用者按「繼續」。
      paused: !(s?.isComplete ?? false),
    );
  }

  @override
  Future<List<VectorRegion>> list() async {
    final regions = await ml.getListOfRegions();
    final out = <VectorRegion>[];
    for (final r in regions) {
      out.add(_from(r, await ml.getOfflineRegionStatus(r.id)));
    }
    return out;
  }

  @override
  Future<VectorRegion> download({
    required String styleUrl,
    required String basemapId,
    required String name,
    required GeoBounds bounds,
    required int minZoom,
    required int maxZoom,
    required void Function(VectorRegion) onUpdate,
  }) async {
    // 事件可能在 downloadOfflineRegion 回傳前就到，先用暫時 id 累積狀態。
    var region = VectorRegion(
      id: -1,
      name: name,
      basemapId: basemapId,
      bounds: bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
    );
    final r = await ml.downloadOfflineRegion(
      ml.OfflineRegionDefinition(
        bounds: ml.LatLngBounds(
          southwest: ml.LatLng(bounds.south, bounds.west),
          northeast: ml.LatLng(bounds.north, bounds.east),
        ),
        mapStyleUrl: styleUrl,
        minZoom: minZoom.toDouble(),
        maxZoom: maxZoom.toDouble(),
        // 不下載中日韓字形：MapLibre 預設用系統字型畫中文，離線也能顯示；
        // 下載字形會多出數十 MB，超過 OpenFreeMap 單次 50 MB 上限。
        includeIdeographs: false,
      ),
      metadata: {'name': name, 'basemapId': basemapId},
      onEvent: (e) {
        if (e is ml.InProgress) {
          region = region.copyWith(
            completed: e.completedResourceCount,
            required: e.requiredResourceCount,
            bytes: e.completedResourceSize,
          );
        } else if (e is ml.Success) {
          region = region.copyWith(complete: true);
        } else if (e is ml.Error) {
          region = region.copyWith(error: e.cause.code);
        }
        if (region.id >= 0) onUpdate(region);
      },
    );
    region = VectorRegion(
      id: r.id,
      name: name,
      basemapId: basemapId,
      bounds: bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
      completed: region.completed,
      required: region.required,
      bytes: region.bytes,
      complete: region.complete,
      error: region.error,
    );
    onUpdate(region);
    return region;
  }

  @override
  Future<void> pause(int id) => ml.pauseOfflineRegionDownload(id);

  @override
  Future<void> resume(int id) => ml.resumeOfflineRegionDownload(id);

  @override
  Future<void> delete(int id) => ml.deleteOfflineRegion(id);
}
