/// Phase 0 地圖設定。
///
/// 預設底圖暫用 OpenFreeMap 的公開向量圖磚（OSM 資料，免金鑰），僅供線上瀏覽。
/// 依 ADR-003，可離線的底圖須改用自架 PMTiles（Phase 0.5），不得對公共圖源批次下載。
class MapConfig {
  static const String defaultStyleUrl =
      'https://tiles.openfreemap.org/styles/liberty';

  /// 初始畫面：台灣中部。
  static const double initialLat = 23.7;
  static const double initialLon = 120.96;
  static const double initialZoom = 6.5;
}
