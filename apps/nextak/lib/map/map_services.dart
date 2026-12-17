import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../settings/wipe.dart';

import 'basemap_store.dart';
import 'map_data_bridge.dart';
import 'nextak_map.dart' show mapSupported;
import 'offline/offline_controller.dart';
import 'offline/raster_downloader.dart';
import 'offline/vector_offline.dart';

/// 地圖相關服務的組裝（底圖清單＋離線下載）。測試可直接用建構子注入假實作。
class MapServices {
  MapServices({required this.store, required this.offline});

  final BasemapStore store;
  final OfflineController offline;

  static Future<MapServices> create({
    MapDataBridge mapData = const RustMapDataBridge(),
  }) async {
    final support = await getApplicationSupportDirectory();
    final store = BasemapStore(
      rootDir: Directory('${support.path}/${AppDataDirs.maps}'),
      mapData: mapData,
    );
    await store.load();
    final offline = OfflineController(
      store: store,
      raster: RasterDownloader(store: store, mapData: mapData),
      vector: mapSupported ? MapLibreOfflineEngine() : null,
    );
    // 離線區域清單讀取失敗不影響 App 啟動。
    try {
      await offline.init();
    } on Exception {
      // 忽略
    }
    return MapServices(store: store, offline: offline);
  }
}
