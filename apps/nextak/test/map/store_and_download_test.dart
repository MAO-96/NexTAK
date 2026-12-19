import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nextak/map/basemap.dart';
import 'package:nextak/map/basemap_store.dart';
import 'package:nextak/map/geo.dart';
import 'package:nextak/map/map_data_bridge.dart';
import 'package:nextak/map/offline/offline_controller.dart';
import 'package:nextak/map/offline/raster_downloader.dart';

import 'fake_map_data.dart';

void main() {
  late Directory dir;
  late FakeMapData data;
  late BasemapStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nextak-maps');
    data = FakeMapData();
    store = BasemapStore(rootDir: dir, mapData: data);
  });

  tearDown(() => dir.delete(recursive: true));

  Future<String> write(String name, String content) async {
    final f = File('${dir.path}/$name');
    await f.writeAsString(content);
    return f.path;
  }

  test('匯入 ATAK 地圖來源 XML 與 MBTiles，重開後仍在', () async {
    final xml = await write('topo.xml', '<customMapSource/>');
    final src = (await store.importFile(xml)).single;
    expect(src.kind, BasemapKind.rasterTiles);
    expect(src.name, 'ATAK Topo');

    final mb = await write('area.mbtiles', 'x');
    final m = (await store.importFile(mb)).single;
    expect(m.kind, BasemapKind.mbtiles);
    expect(File(m.filePath!).existsSync(), isTrue);
    expect(m.filePath, isNot(mb), reason: '應複製到 App 資料夾');

    await store.select(m.id);
    final reloaded = BasemapStore(rootDir: dir, mapData: data);
    await reloaded.load();
    expect(
      reloaded.items.map((b) => b.id),
      containsAll([src.id, m.id, Basemap.openFreeMapDark.id]),
    );
    expect(reloaded.selected.id, m.id);

    await reloaded.remove(m.id);
    expect(File(m.filePath!).existsSync(), isFalse);
    expect(reloaded.selected.id, Basemap.openFreeMapId);
  });

  test('從文字、網址匯入地圖來源；保留原文供分享', () async {
    const xml = '<customMapSource><name>Topo</name></customMapSource>';
    final a = (await store.importText('  $xml\n')).single;
    expect(a.sourceXml, xml);
    final reloaded = BasemapStore(rootDir: dir, mapData: data);
    await reloaded.load();
    expect(reloaded.items.firstWhere((b) => b.id == a.id).sourceXml, xml);

    final web = BasemapStore(
      rootDir: dir,
      mapData: data,
      httpClient: () => MockClient((r) async {
        if (r.url.path == '/share/abc') return http.Response(xml, 200);
        if (r.url.path == '/area.mbtiles') return http.Response('x', 200);
        return http.Response('no', 404);
      }),
    );
    await web.load();
    final b = (await web.importText('https://maps.example.com/share/abc'))
        .single;
    expect(b.sourceXml, xml);
    final m = (await web.importUrl(
      Uri.parse('https://maps.example.com/area.mbtiles'),
    )).single;
    expect(m.kind, BasemapKind.mbtiles);
    await expectLater(
      web.importText('https://maps.example.com/missing.xml'),
      throwsA(
        isA<MapImportException>().having(
          (e) => e.code,
          'code',
          'MAP_URL_FAILED',
        ),
      ),
    );
    await expectLater(
      web.importText('hello'),
      throwsA(
        isA<MapImportException>().having(
          (e) => e.code,
          'code',
          'MAP_UNKNOWN_FILE_TYPE',
        ),
      ),
    );
    expect(Directory('${dir.path}/import-tmp').listSync(), isEmpty);
  });

  test('向量圖資包、未知檔案、錯誤 XML 回傳錯誤碼', () async {
    data.info = const TilePackageInfoDto(
      format: TileFormat.pbf,
      minZoom: 0,
      maxZoom: 14,
    );
    final pm = await write('v.pmtiles', 'x');
    await expectLater(
      store.importFile(pm),
      throwsA(
        isA<MapImportException>().having(
          (e) => e.code,
          'code',
          'MAP_VECTOR_PACKAGE_UNSUPPORTED',
        ),
      ),
    );
    await expectLater(
      store.importFile(await write('a.kml', 'x')),
      throwsA(isA<MapImportException>()),
    );
    await expectLater(
      store.importFile(await write('b.xml', '<kml/>')),
      throwsA(
        predicate((e) => mapDataErrorCode(e!) == 'MAPDATA_NOT_MAP_SOURCE'),
      ),
    );
  });

  test('ZIP 地圖包逐一匯入取出的檔案', () async {
    final x = await write('in-zip.xml', '<customMapSource/>');
    data.extracted = [
      ExtractedMapFileDto(path: x, kind: MapFileKindDto.sourceXml),
    ];
    final added = await store.importFile(await write('pkg.zip', 'PK'));
    expect(added.single.kind, BasemapKind.rasterTiles);
  });

  group('點陣離線下載', () {
    const bounds = GeoBounds(
      west: 121.50,
      south: 25.00,
      east: 121.55,
      north: 25.05,
    );

    Future<(Basemap, RasterDownloader, List<String>)> setup({
      int Function(Uri)? status,
    }) async {
      final src = (await store.importFile(
        await write('s.xml', '<customMapSource/>'),
      )).single;
      final requests = <String>[];
      final client = MockClient((req) async {
        requests.add(req.url.toString());
        expect(req.headers['User-Agent'], nextakUserAgent);
        final code = status?.call(req.url) ?? 200;
        return http.Response.bytes(
          code == 200 ? Uint8List.fromList([1, 2, 3, 4]) : Uint8List(0),
          code,
        );
      });
      final dl = RasterDownloader(
        store: store,
        mapData: data,
        client: client,
        batchSize: 8,
      );
      final b = await store.createDownload(
        source: src,
        name: 'Area',
        bounds: bounds,
        minZoom: 10,
        maxZoom: 13,
        totalTiles: TileMath.count(bounds, 10, 13),
      );
      return (b, dl, requests);
    }

    test('下載完成寫入 MBTiles，續傳不重抓', () async {
      final (b, dl, requests) = await setup();
      final total = TileMath.count(bounds, 10, 13);
      final done = await dl.run(b.id);
      expect(done!.download!.state, DownloadState.complete);
      expect(done.download!.doneTiles, total);
      expect(data.mbtiles[b.filePath]!.length, total);
      expect(requests.length, total);

      await dl.run(b.id);
      expect(requests.length, total, reason: '已有的圖磚不應再下載');
    });

    test('404 視為無圖磚，其他錯誤計為失敗', () async {
      final (b, dl, _) = await setup(
        status: (u) => u.path.startsWith('/13/') ? 404 : 200,
      );
      final done = await dl.run(b.id);
      expect(done!.download!.state, DownloadState.complete);
      expect(done.download!.failedTiles, 0);

      final (b2, dl2, _) = await setup(
        status: (u) => u.path.startsWith('/13/') ? 403 : 200,
      );
      final done2 = await dl2.run(b2.id);
      expect(done2!.download!.failedTiles, greaterThan(0));
    });

    test('暫停後狀態為 paused', () async {
      final (b, dl, _) = await setup();
      final f = dl.run(b.id);
      dl.pause(b.id);
      final r = await f;
      expect(r!.download!.state, DownloadState.paused);
    });
  });

  test('下載檢查：OpenFreeMap 上限、禁止圖源、本機檔', () {
    final c = OfflineController(
      store: store,
      raster: RasterDownloader(store: store, mapData: data),
      vector: null,
    );
    const city = GeoBounds(west: 121.4, south: 24.9, east: 121.7, north: 25.2);
    // 沒有 MapLibre（測試主機）時不能下載向量樣式。
    expect(
      c.validate(Basemap.openFreeMap, city, 0, 12),
      'MAP_OFFLINE_UNAVAILABLE',
    );
    const osm = Basemap(
      id: 'o',
      name: 'o',
      kind: BasemapKind.rasterTiles,
      tileUrls: ['https://tile.openstreetmap.org/{z}/{x}/{y}.png'],
    );
    expect(c.validate(osm, city, 0, 12), 'MAP_OFFLINE_FORBIDDEN');
    const ok = Basemap(
      id: 'k',
      name: 'k',
      kind: BasemapKind.rasterTiles,
      tileUrls: ['https://t.example/{z}/{x}/{y}.png'],
    );
    expect(c.validate(ok, city, 0, 14), isNull);
    expect(c.validate(ok, city, 0, 22), 'MAP_OFFLINE_TOO_MANY_TILES');
    expect(c.validate(ok, city, 10, 9), 'MAP_OFFLINE_INVALID_ZOOM');
    expect(
      OfflineController.maxTiles(Basemap.openFreeMap),
      OfflineController.openFreeMapMaxTiles,
    );
  });
}
