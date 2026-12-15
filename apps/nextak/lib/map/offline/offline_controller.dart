import 'dart:async';

import 'package:flutter/foundation.dart';

import '../basemap.dart';
import '../basemap_store.dart';
import '../geo.dart';
import 'raster_downloader.dart';
import 'vector_offline.dart';

/// 離線地圖的總管：MapLibre 離線區域（樣式網址底圖）＋ NexTAK 點陣下載（ATAK 圖源）。
class OfflineController extends ChangeNotifier {
  OfflineController({
    required this.store,
    required this.raster,
    required this.vector,
  }) {
    store.addListener(notifyListeners);
  }

  final BasemapStore store;
  final RasterDownloader raster;

  /// 平台不支援 MapLibre（Windows，WIN-04）時為 null。
  final VectorOfflineEngine? vector;

  static const openFreeMapMaxTiles = 3000;
  static const openFreeMapMaxBytes = 50 * 1024 * 1024;

  /// 單次點陣下載上限，避免誤選全國最高畫質一次抓數百萬張。
  static const rasterMaxTiles = 100000;

  List<VectorRegion> _regions = [];
  List<VectorRegion> get vectorRegions => List.unmodifiable(_regions);

  List<Basemap> get rasterDownloads =>
      store.items.where((b) => b.download != null).toList();

  Future<void> init() async {
    final v = vector;
    if (v == null) return;
    await v.init();
    _regions = await v.list();
    notifyListeners();
  }

  /// 單次下載的圖磚上限；不能下載時回傳 0。
  static int maxTiles(Basemap b) => switch (b.offlinePolicy) {
    OfflinePolicy.openFreeMapLimited => openFreeMapMaxTiles,
    OfflinePolicy.allowed => rasterMaxTiles,
    OfflinePolicy.forbidden || OfflinePolicy.localFile => 0,
  };

  /// 檢查能否下載；可以時回傳 null，否則回傳錯誤碼。
  String? validate(Basemap b, GeoBounds bounds, int minZoom, int maxZoom) {
    switch (b.offlinePolicy) {
      case OfflinePolicy.forbidden:
        return 'MAP_OFFLINE_FORBIDDEN';
      case OfflinePolicy.localFile:
        return 'MAP_OFFLINE_LOCAL_FILE';
      case OfflinePolicy.openFreeMapLimited:
      case OfflinePolicy.allowed:
        break;
    }
    if (b.kind == BasemapKind.styleUrl && vector == null) {
      return 'MAP_OFFLINE_UNAVAILABLE';
    }
    if (minZoom > maxZoom) return 'MAP_OFFLINE_INVALID_ZOOM';
    if (TileMath.count(bounds, minZoom, maxZoom) > maxTiles(b)) {
      return 'MAP_OFFLINE_TOO_MANY_TILES';
    }
    return null;
  }

  Future<void> start({
    required Basemap basemap,
    required String name,
    required GeoBounds bounds,
    required int minZoom,
    required int maxZoom,
  }) async {
    final code = validate(basemap, bounds, minZoom, maxZoom);
    if (code != null) throw StateError(code);
    if (basemap.kind == BasemapKind.styleUrl) {
      final region = await vector!.download(
        styleUrl: basemap.styleUrl!,
        basemapId: basemap.id,
        name: name,
        bounds: bounds,
        minZoom: minZoom,
        maxZoom: maxZoom,
        onUpdate: (r) => _onVectorUpdate(basemap, r),
      );
      _upsert(region);
    } else {
      final b = await store.createDownload(
        source: basemap,
        name: name,
        bounds: bounds,
        minZoom: minZoom,
        maxZoom: maxZoom,
        totalTiles: TileMath.count(bounds, minZoom, maxZoom),
      );
      // 不等待完成：進度經由 store 通知 UI。
      unawaited(raster.run(b.id));
    }
  }

  void _onVectorUpdate(Basemap basemap, VectorRegion r) {
    var region = r;
    if (basemap.offlinePolicy == OfflinePolicy.openFreeMapLimited &&
        !r.complete &&
        r.bytes > openFreeMapMaxBytes) {
      // OpenFreeMap 單次上限 50 MB：超過就停下，請使用者縮小範圍。
      unawaited(vector!.pause(r.id));
      region = r.copyWith(paused: true, error: 'MAP_OFFLINE_SIZE_EXCEEDED');
    }
    _upsert(region);
  }

  void _upsert(VectorRegion r) {
    final i = _regions.indexWhere((e) => e.id == r.id);
    if (i >= 0) {
      _regions[i] = r;
    } else {
      _regions = [..._regions, r];
    }
    notifyListeners();
  }

  Future<void> pauseVector(VectorRegion r) async {
    await vector?.pause(r.id);
    _upsert(r.copyWith(paused: true));
  }

  Future<void> resumeVector(VectorRegion r) async {
    if (r.error == 'MAP_OFFLINE_SIZE_EXCEEDED') return;
    await vector?.resume(r.id);
    _upsert(r.copyWith(paused: false));
    // 續傳沒有事件回報，改為輪詢一次清單更新進度。
    final v = vector;
    if (v != null) {
      _regions = await v.list();
      notifyListeners();
    }
  }

  Future<void> refreshVector() async {
    final v = vector;
    if (v == null) return;
    _regions = await v.list();
    notifyListeners();
  }

  Future<void> deleteVector(VectorRegion r) async {
    await vector?.delete(r.id);
    _regions = _regions.where((e) => e.id != r.id).toList();
    notifyListeners();
  }

  void pauseRaster(Basemap b) => raster.pause(b.id);

  Future<void> resumeRaster(Basemap b) async {
    await raster.run(b.id);
  }

  Future<void> deleteRaster(Basemap b) async {
    raster.pause(b.id);
    await store.remove(b.id);
  }

  @override
  void dispose() {
    store.removeListener(notifyListeners);
    super.dispose();
  }
}
