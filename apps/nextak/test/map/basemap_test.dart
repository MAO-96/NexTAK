import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/map/basemap.dart';
import 'package:nextak/map/geo.dart';
import 'package:nextak/map/offline/raster_downloader.dart';

void main() {
  const raster = Basemap(
    id: 'src-1',
    name: 'Topo',
    kind: BasemapKind.rasterTiles,
    tileUrls: ['https://a.example/{z}/{x}/{y}.png'],
    tms: true,
    maxZoom: 17,
    backgroundColor: '#000000',
  );

  test('點陣圖源產生 MapLibre 樣式 JSON', () {
    final style = jsonDecode(raster.styleString()) as Map;
    final src = style['sources']['basemap'] as Map;
    expect(src['type'], 'raster');
    expect(src['tiles'], ['https://a.example/{z}/{x}/{y}.png']);
    expect(src['scheme'], 'tms');
    expect(src['maxzoom'], 17);
    expect(style['layers'][0]['paint']['background-color'], '#000000');
  });

  test('MBTiles、PMTiles 使用 MapLibre 原生協定', () {
    const m = Basemap(
      id: 'm',
      name: 'M',
      kind: BasemapKind.mbtiles,
      filePath: '/data/maps/a.mbtiles',
    );
    expect(m.styleString(), contains('"url":"mbtiles:///data/maps/a.mbtiles"'));
    const p = Basemap(
      id: 'p',
      name: 'P',
      kind: BasemapKind.pmtiles,
      filePath: '/data/maps/a.pmtiles',
    );
    expect(
      p.styleString(),
      contains('"url":"pmtiles://file:///data/maps/a.pmtiles"'),
    );
    expect(Basemap.openFreeMap.styleString(), startsWith('https://'));
  });

  test('離線政策：OpenFreeMap 有上限、OSM 官方與 Google 禁止', () {
    expect(Basemap.openFreeMap.offlinePolicy, OfflinePolicy.openFreeMapLimited);
    expect(
      Basemap.openFreeMapDark.offlinePolicy,
      OfflinePolicy.openFreeMapLimited,
    );
    expect(raster.offlinePolicy, OfflinePolicy.allowed);
    for (final url in [
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      'https://b.tile.openstreetmap.org/{z}/{x}/{y}.png',
      'https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}',
    ]) {
      expect(
        Basemap(
          id: 'x',
          name: 'x',
          kind: BasemapKind.rasterTiles,
          tileUrls: [url],
        ).offlinePolicy,
        OfflinePolicy.forbidden,
        reason: url,
      );
    }
  });

  test('JSON 往返保留下載進度', () {
    final b = raster.copyWith(
      download: const RasterDownload(
        sourceId: 'src-1',
        bounds: GeoBounds(west: 120, south: 23, east: 121, north: 24),
        minZoom: 0,
        maxZoom: 12,
        totalTiles: 100,
        doneTiles: 40,
        state: DownloadState.paused,
      ),
    );
    final back = Basemap.fromJson(
      jsonDecode(jsonEncode(b.toJson())) as Map<String, dynamic>,
    );
    expect(back.tileUrls, b.tileUrls);
    expect(back.tms, isTrue);
    expect(back.download!.doneTiles, 40);
    expect(back.download!.bounds, b.download!.bounds);
  });

  group('圖磚計算', () {
    const taipei = GeoBounds(
      west: 121.45,
      south: 24.95,
      east: 121.65,
      north: 25.15,
    );

    test('z0 全球一張；範圍越大張數越多', () {
      expect(TileMath.count(taipei, 0, 0), 1);
      expect(TileMath.count(taipei, 14, 14), greaterThan(50));
      expect(
        TileMath.count(taipei, 0, 14),
        TileMath.tiles(taipei, 0, 14).length,
      );
    });

    test('跨換日線', () {
      const b = GeoBounds(west: 179, south: -1, east: -179, north: 1);
      expect(TileMath.count(b, 1, 1), 4);
    });

    test('單張圖磚網址：TMS、QuadKey、WMS BBOX、伺服器輪替', () {
      expect(quadKey(3, 3, 5), '213');
      expect(tileUrl(raster, 1, 0, 0), 'https://a.example/1/0/1.png');
      const q = Basemap(
        id: 'q',
        name: 'q',
        kind: BasemapKind.rasterTiles,
        tileUrls: ['https://a/{quadkey}', 'https://b/{quadkey}'],
      );
      expect(tileUrl(q, 3, 3, 5), 'https://a/213');
      expect(tileUrl(q, 3, 3, 4), 'https://b/211');
      final bbox = bbox3857(0, 0, 0).split(',').map(double.parse).toList();
      expect(bbox[0], closeTo(-20037508.34, 0.01));
      expect(bbox[3], closeTo(20037508.34, 0.01));
    });
  });
}
