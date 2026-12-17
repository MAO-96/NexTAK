import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/map_data_bridge.dart';
import 'package:nextak/src/rust/api/route.dart' show GeoPointDto;
import 'package:nextak/terrain/hlz_sheet.dart';
import 'package:nextak/terrain/line_of_sight_page.dart';
import 'package:nextak/terrain/terrain_dialogs.dart';
import 'package:nextak/terrain/terrain_service.dart';

import '../map/fake_map_data.dart';

class FakeBackend implements TerrainBackend {
  List<TileIdDto> tiles = const [
    TileIdDto(z: 12, x: 3428, y: 1753),
    TileIdDto(z: 12, x: 3429, y: 1753),
  ];
  LineOfSightDto result = const LineOfSightDto(
    visible: false,
    distanceM: 5000,
    observerGroundM: 100,
    targetGroundM: 120,
    blockedLat: 25,
    blockedLon: 121.52,
    blockedDistanceM: 2300,
    minClearanceM: -40,
    profile: [
      TerrainProfilePointDto(distanceM: 0, groundM: 100, sightM: 102),
      TerrainProfilePointDto(distanceM: 2300, groundM: 160, sightM: 112),
      TerrainProfilePointDto(distanceM: 5000, groundM: 120, sightM: 122),
    ],
  );
  final calls = <(double, double)>[];

  @override
  List<TileIdDto> tilesForLine((double, double) a, (double, double) b) => tiles;

  @override
  bool tileValid(Uint8List data) => data.isNotEmpty && data[0] == 0x89;

  final areaCalls = <(double, double, double)>[];

  @override
  Future<List<TileIdDto>> tilesForExposure(
    (double, double) o,
    List<GeoPointDto> route,
  ) async => tiles;

  @override
  Future<List<ExposureSampleDto>> routeExposure(
    String path,
    (double, double) o,
    List<GeoPointDto> route, {
    required double observerHeightM,
    required double targetHeightM,
  }) async => [
    for (var i = 0; i < 6; i++)
      ExposureSampleDto(
        lat: 25,
        lon: 121.5 + i * 0.001,
        distanceM: i * 100.0,
        visible: i >= 2 && i <= 3,
        outOfRange: false,
      ),
  ];

  double hlzSlope = 4.2;
  final hlzRadii = <double>[];

  @override
  List<TileIdDto> tilesForHlz((double, double) c, double radiusM) => tiles;

  @override
  Future<HlzDto> hlz(String path, (double, double) c, double radiusM) async {
    hlzRadii.add(radiusM);
    return HlzDto(
      centerGroundM: 312,
      maxSlopeDeg: hlzSlope,
      meanSlopeDeg: 2.1,
      reliefM: 3.4,
      samples: 9,
      spacingM: 34,
    );
  }

  @override
  List<TileIdDto> tilesForPoints(List<GeoPointDto> points) => tiles;

  @override
  Future<List<double?>> elevations(
    String path,
    List<GeoPointDto> points,
  ) async => [for (final p in points) p.lat > 80 ? null : p.lat * 10];

  @override
  List<TileIdDto> tilesForArea((double, double) c, double radiusM) => tiles;

  @override
  Future<ViewshedDto> viewshed(
    String path,
    (double, double) c,
    double radiusM, {
    required double observerHeightM,
    required double targetHeightM,
  }) async {
    areaCalls.add((radiusM, observerHeightM, targetHeightM));
    return ViewshedDto(
      png: Uint8List(0),
      north: 25.01,
      south: 24.99,
      east: 121.51,
      west: 121.49,
      visibleFraction: 0.42,
    );
  }

  @override
  Future<LineOfSightDto> lineOfSight(
    String path,
    (double, double) a,
    (double, double) b, {
    required double observerHeightM,
    required double targetHeightM,
  }) async {
    calls.add((observerHeightM, targetHeightM));
    return result;
  }
}

final png = Uint8List.fromList([0x89, 0x50]);

void main() {
  late Directory dir;
  late FakeBackend backend;
  late FakeMapData maps;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('nextak-terrain');
    backend = FakeBackend();
    maps = FakeMapData();
  });

  test('缺少的高程圖磚下載後存起來；第二次不再下載', () async {
    final urls = <Uri>[];
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async {
        urls.add(u);
        return png;
      },
    );
    final progress = <(int, int)>[];
    final r = await s.analyze(
      (25, 121.5),
      (25, 121.55),
      observerHeightM: 5,
      onDownload: (d, n) => progress.add((d, n)),
    );
    expect(r.visible, isFalse);
    expect(urls.map((u) => u.path), [
      '/elevation-tiles-prod/terrarium/12/3428/1753.png',
      '/elevation-tiles-prod/terrarium/12/3429/1753.png',
    ]);
    expect(progress.last, (2, 2));
    expect(backend.calls.single, (5.0, 2.0));
    expect(maps.mbtiles[s.path], hasLength(2));

    await s.analyze((25, 121.5), (25, 121.55));
    expect(urls, hasLength(2), reason: '已有快取，可離線');
  });

  test('下載失敗：回報 TERRAIN_DOWNLOAD，已下載的仍保留；錯誤內容不存', () async {
    var n = 0;
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async {
        if (n++ == 1) throw const SocketException('offline');
        return png;
      },
    );
    await expectLater(
      s.analyze((25, 121.5), (25, 121.55)),
      throwsA(predicate((e) => terrainErrorCode(e!) == 'TERRAIN_DOWNLOAD')),
    );
    expect(maps.mbtiles[s.path], hasLength(1));

    final bad = TerrainService(
      rootDir: Directory('${dir.path}/b'),
      backend: backend,
      maps: maps,
      fetch: (u) async => Uint8List.fromList('<html>'.codeUnits),
    );
    await expectLater(
      bad.analyze((25, 121.5), (25, 121.55)),
      throwsA(predicate((e) => terrainErrorCode(e!) == 'TERRAIN_INVALID')),
    );
    expect(maps.mbtiles[bad.path], isEmpty);
    expect(
      terrainErrorCode(Exception('TERRAIN_TOO_FAR: x')),
      'TERRAIN_TOO_FAR',
    );
  });

  test('單點高程：下載後回傳各點高程', () async {
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async => png,
    );
    var asked = 0;
    final e = await s.elevations(
      [(25, 121.5), (30, 121.5)],
      confirmDownload: (n) async {
        asked = n;
        return true;
      },
    );
    expect(e, [250, 300]);
    expect(asked, 2);
    // 只查快取：不下載，失敗時為 null。
    expect(await s.cachedElevation((25, 121)), 250);
    expect(await s.cachedElevation((85, 121)), isNull);
  });

  test('使用者不同意下載：不送出任何請求', () async {
    var fetched = 0;
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async {
        fetched++;
        return png;
      },
    );
    await expectLater(
      s.analyze((25, 121.5), (25, 121.55), confirmDownload: (n) async => false),
      throwsA(predicate((e) => terrainErrorCode(e!) == 'TERRAIN_CANCELLED')),
    );
    expect(fetched, 0);
  });

  test('可視範圍：先問過再下載，帶入半徑與高度', () async {
    final asked = <int>[];
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async => png,
    );
    final v = await s.viewshed(
      (25, 121.5),
      2000,
      observerHeightM: 10,
      confirmDownload: (n) async {
        asked.add(n);
        return true;
      },
    );
    expect(asked, [2]);
    expect(v.visibleFraction, 0.42);
    expect(backend.areaCalls.single, (2000.0, 10.0, 2.0));
    await s.viewshed(
      (25, 121.5),
      2000,
      confirmDownload: (n) async {
        asked.add(n);
        return true;
      },
    );
    expect(asked, [2], reason: '已快取不再詢問');
  });

  test('路線暴露：切出被看到的路段並計算長度', () async {
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async => png,
    );
    final r = await s.routeExposure(
      (25, 121.4),
      const [
        GeoPointDto(lat: 25, lon: 121.5),
        GeoPointDto(lat: 25, lon: 121.505),
      ],
    );
    final lines = exposedStretches(r);
    expect(lines, hasLength(1));
    // 從前後看不到的點中間開始與結束。
    expect(lines.single.first.$2, closeTo(121.5015, 1e-9));
    expect(lines.single.last.$2, closeTo(121.5035, 1e-9));
    expect(lines.single, hasLength(4));
    final (seen, total) = exposedLength(r);
    expect(seen, 200);
    expect(total, 500);
    // 只有單一點看得到也畫得出線段；全都看不到時沒有線段。
    ExposureSampleDto p(int i, bool v) => ExposureSampleDto(
      lat: 0,
      lon: i.toDouble(),
      distanceM: i * 10.0,
      visible: v,
      outOfRange: false,
    );
    expect(
      exposedStretches([p(0, false), p(1, true), p(2, false)]),
      hasLength(1),
    );
    expect(exposedStretches([p(0, false), p(1, false)]), isEmpty);
    expect(exposedStretches([p(0, true), p(1, true)]).single, hasLength(2));
  });

  testWidgets('可視範圍設定：選半徑與高度', (tester) async {
    ViewshedParams? got;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await showViewshedDialog(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('viewshed-radius-5000')));
    await tester.enterText(
      find.byKey(const Key('viewshed-observer-height')),
      '15',
    );
    await tester.tap(find.byKey(const Key('viewshed-ok')));
    await tester.pumpAndSettle();
    expect(got, (radiusM: 5000.0, observerHeightM: 15.0, targetHeightM: 2.0));
  });

  testWidgets('通視頁：顯示遮蔽距離與剖面；重算時帶入高度', (tester) async {
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async => png,
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: LineOfSightPage(
            service: s,
            from: (25, 121.5),
            to: (25, 121.55),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Download elevation data?'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('los-download-ok')));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('Blocked by terrain at 2.30 km from you.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('los-profile')), findsOneWidget);
    expect(
      find.text('Height difference: end is +20 m from the start over 5.00 km.'),
      findsOneWidget,
    );

    backend.result = const LineOfSightDto(
      visible: true,
      distanceM: 5000,
      observerGroundM: 100,
      targetGroundM: 120,
      minClearanceM: 3,
      profile: [],
    );
    await tester.enterText(find.byKey(const Key('los-observer-height')), '30');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('los-run')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(backend.calls.last, (30.0, 2.0));
    expect(
      find.text('Visible: nothing blocks the line of sight.'),
      findsOneWidget,
    );
  });

  test('降落區判定門檻', () {
    expect(hlzVerdict(3), HlzVerdict.suitable);
    expect(hlzVerdict(7), HlzVerdict.suitable);
    expect(hlzVerdict(7.1), HlzVerdict.caution);
    expect(hlzVerdict(15), HlzVerdict.caution);
    expect(hlzVerdict(15.1), HlzVerdict.unsuitable);
  });

  testWidgets('降落區檢查：顯示判定，換直徑重算，可標記', (tester) async {
    final s = TerrainService(
      rootDir: dir,
      backend: backend,
      maps: maps,
      fetch: (u) async => png,
    );
    final marked = <(double, String)>[];
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: HlzSheet(
              service: s,
              center: (25, 121.5),
              onMark: (d, r) => marked.add((d, hlzRemarks(d, r))),
            ),
          ),
        ),
      );
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Download elevation data?'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('los-download-ok')));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Suitable: slope 7° or less'), findsOneWidget);
    expect(
      find.text(
        'Max slope 4.2°, average 2.1°. Height range 3 m. Elevation 312 m.',
      ),
      findsOneWidget,
    );
    expect(backend.hlzRadii, [25]);

    backend.hlzSlope = 18;
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('hlz-diameter-100')));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('Unsuitable: slope over 15°'), findsOneWidget);
    expect(backend.hlzRadii, [25, 50]);

    await tester.tap(find.byKey(const Key('hlz-mark')));
    await tester.pump();
    expect(marked.single.$1, 100);
    expect(marked.single.$2, contains('max slope 18.0 deg'));
  });
}
