import '../src/rust/api/map.dart' as rust;

export '../src/rust/api/map.dart'
    show
        BoundsDto,
        ExtractedMapFileDto,
        MapFileKindDto,
        TileDataDto,
        TileFormat,
        TileIdDto,
        TilePackageInfoDto,
        TileSourceDto;

/// UI 與 Rust 圖資模組（core/nextak-mapdata）之間的介面。測試時可替換為假實作。
abstract class MapDataBridge {
  rust.TileSourceDto parseAtakMapSource(String xml);
  Future<rust.TilePackageInfoDto> readMbtilesInfo(String path);
  Future<rust.TilePackageInfoDto> readPmtilesInfo(String path);
  Future<void> mbtilesCreate(String path, rust.TilePackageInfoDto info);
  Future<void> mbtilesPutTiles(String path, List<rust.TileDataDto> tiles);
  Future<List<rust.TileIdDto>> mbtilesMissingTiles(
    String path,
    List<rust.TileIdDto> tiles,
  );
  Future<List<rust.ExtractedMapFileDto>> extractMapPackage(
    String zipPath,
    String destDir,
  );
}

class RustMapDataBridge implements MapDataBridge {
  const RustMapDataBridge();

  @override
  rust.TileSourceDto parseAtakMapSource(String xml) =>
      rust.parseAtakMapSource(xml: xml);

  @override
  Future<rust.TilePackageInfoDto> readMbtilesInfo(String path) =>
      rust.readMbtilesInfo(path: path);

  @override
  Future<rust.TilePackageInfoDto> readPmtilesInfo(String path) =>
      rust.readPmtilesInfo(path: path);

  @override
  Future<void> mbtilesCreate(String path, rust.TilePackageInfoDto info) =>
      rust.mbtilesCreate(path: path, info: info);

  @override
  Future<void> mbtilesPutTiles(String path, List<rust.TileDataDto> tiles) =>
      rust.mbtilesPutTiles(path: path, tiles: tiles);

  @override
  Future<List<rust.TileIdDto>> mbtilesMissingTiles(
    String path,
    List<rust.TileIdDto> tiles,
  ) => rust.mbtilesMissingTiles(path: path, tiles: tiles);

  @override
  Future<List<rust.ExtractedMapFileDto>> extractMapPackage(
    String zipPath,
    String destDir,
  ) => rust.extractMapPackage(zipPath: zipPath, destDir: destDir);
}

/// 從核心錯誤訊息取出錯誤碼（`MAPDATA_*`）；不是核心錯誤回傳 null。
String? mapDataErrorCode(Object error) {
  final m = RegExp(r'MAP(DATA)?_[A-Z_]+').firstMatch(error.toString());
  return m?.group(0);
}
