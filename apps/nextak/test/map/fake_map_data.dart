import 'dart:io';
import 'dart:typed_data';

import 'package:nextak/map/map_data_bridge.dart';

/// 不載入原生函式庫的假圖資核心：MBTiles 存在記憶體，其他回傳預設值。
class FakeMapData implements MapDataBridge {
  final Map<String, Map<(int, int, int), Uint8List>> mbtiles = {};
  TilePackageInfoDto info = const TilePackageInfoDto(
    name: 'Fake',
    format: TileFormat.png,
    minZoom: 0,
    maxZoom: 12,
  );
  List<ExtractedMapFileDto> extracted = [];

  @override
  TileSourceDto parseAtakMapSource(String xml) {
    if (!xml.contains('customMapSource')) {
      throw Exception('MAPDATA_NOT_MAP_SOURCE: not a map source');
    }
    return const TileSourceDto(
      name: 'ATAK Topo',
      tileUrls: ['https://tiles.example.org/{z}/{x}/{y}.png'],
      tms: false,
      minZoom: 0,
      maxZoom: 16,
      format: TileFormat.png,
      isWms: false,
    );
  }

  @override
  Future<TilePackageInfoDto> readMbtilesInfo(String path) async => info;

  @override
  Future<TilePackageInfoDto> readPmtilesInfo(String path) async => info;

  @override
  Future<void> mbtilesCreate(String path, TilePackageInfoDto info) async {
    mbtiles.putIfAbsent(path, () => {});
    await File(path).writeAsString('fake');
  }

  @override
  Future<void> mbtilesPutTiles(String path, List<TileDataDto> tiles) async {
    for (final t in tiles) {
      mbtiles[path]![(t.id.z, t.id.x, t.id.y)] = t.data;
    }
  }

  @override
  Future<List<TileIdDto>> mbtilesMissingTiles(
    String path,
    List<TileIdDto> tiles,
  ) async => tiles
      .where((t) => !(mbtiles[path]?.containsKey((t.z, t.x, t.y)) ?? false))
      .toList();

  @override
  Future<List<ExtractedMapFileDto>> extractMapPackage(
    String zipPath,
    String destDir,
  ) async => extracted;
}
