import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/geo.dart';
import 'package:nextak/nav/nav_errors.dart';
import 'package:nextak/nav/nav_text.dart';
import 'package:nextak/nav/route_bridge.dart';
import 'package:nextak/nav/routing_data.dart';
import 'package:nextak/tak/tak_bridge.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/tak/tak_settings.dart';

import '../tak/fake_tak.dart';
import 'fake_route.dart';

const taipei = GeoBounds(west: 121.4, south: 25.0, east: 121.6, north: 25.1);

void main() {
  group('離線道路資料下載', () {
    late FakeRouteBridge bridge;
    late Directory dir;
    final requested = <String>[];

    RoutingDataController make({int pbfStatus = 200}) => RoutingDataController(
      rootDir: dir,
      bridge: bridge,
      clock: () => DateTime.utc(2026, 12, 15, 12),
      client: MockClient.streaming((req, _) async {
        requested.add(req.url.toString());
        expect(req.headers['User-Agent'], startsWith('NexTAK/'));
        if (req.url.path.endsWith('index-v1.json')) {
          return http.StreamedResponse(Stream.value('{}'.codeUnits), 200);
        }
        final body = List.filled(2 * 1024 * 1024, 7);
        return http.StreamedResponse(
          Stream.fromIterable([
            body.sublist(0, 1 << 20),
            body.sublist(1 << 20),
          ]),
          pbfStatus,
          contentLength: body.length,
        );
      }),
    );

    setUp(() {
      bridge = FakeRouteBridge()
        ..regions = const [
          RouteRegionDto(
            id: 'asia/taiwan',
            name: 'Taiwan',
            pbfUrl: 'https://download.example.com/taiwan.osm.pbf',
          ),
        ];
      dir = Directory.systemTemp.createTempSync('nextak-routing-dl');
      requested.clear();
    });

    test('找區域、下載、建圖、存清單，刪除暫存 PBF', () async {
      final d = make();
      final phases = <RoutingJobPhase>{};
      d.addListener(() {
        final j = d.job;
        if (j != null) phases.add(j.phase);
      });
      final done = d.download('Taipei', taipei);
      // 等到開始匯入，再送出進度與完成事件。
      while (bridge.importEvents == null) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(File('${dir.path}/tmp/asia_taiwan.osm.pbf').lengthSync(), 2 << 20);
      bridge.importEvents!
        ..add(const RouteImportEventDto(stage: 2, fraction: 0.5, done: false))
        ..add(
          RouteImportEventDto(
            stage: 3,
            fraction: 1,
            done: true,
            info: const RouteGraphInfoDto(
              bounds: BoundsDto(west: 0, south: 0, east: 1, north: 1),
              nodes: 42,
              edges: 80,
            ),
          ),
        );
      File(bridge.lastImportOut!).writeAsBytesSync([1, 2, 3]);
      final area = await done;
      expect(area, isNotNull);
      expect(area!.nodes, 42);
      expect(area.sourceName, 'Taiwan');
      expect(area.sizeBytes, 3);
      expect(d.errorCode, isNull);
      expect(
        phases,
        containsAll([
          RoutingJobPhase.regionIndex,
          RoutingJobPhase.download,
          RoutingJobPhase.nodes,
        ]),
      );
      expect(Directory('${dir.path}/tmp').existsSync(), isFalse);
      expect(requested.first, RoutingDataController.defaultIndexUrl);
      expect(d.areaFor(25.05, 121.5, 25.06, 121.55)?.id, area.id);
      expect(d.areaFor(25.05, 121.5, 24.0, 121.55), isNull);

      // 重新載入清單。
      final again = RoutingDataController(rootDir: dir, bridge: bridge);
      await again.init();
      expect(again.areas.single.name, 'Taipei');
      // 區域索引 30 天內不重抓。
      requested.clear();
      bridge.importEvents = null;
      final d2 = make();
      final f = d2.download('Again', taipei);
      while (bridge.importEvents == null) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(requested, ['https://download.example.com/taiwan.osm.pbf']);
      d2.cancel();
      await bridge.importEvents!.close();
      expect(await f, isNull);
      expect(d2.errorCode, 'ROUTE_CANCELLED');

      await again.delete(again.areas.single);
      expect(again.areas, isEmpty);
      expect(File(again.pathOf(area)).existsSync(), isFalse);
    });

    test('範圍太大、沒有區域、下載失敗時回報錯誤碼', () async {
      final d = make(pbfStatus: 503);
      expect(
        await d.download(
          'Big',
          const GeoBounds(west: 100, south: 10, east: 110, north: 11),
        ),
        isNull,
      );
      expect(d.errorCode, 'ROUTE_AREA_TOO_LARGE');
      expect(requested, isEmpty);

      expect(await d.download('Taipei', taipei), isNull);
      expect(d.errorCode, 'ROUTE_DOWNLOAD_FAILED');

      bridge.regions = const [];
      expect(await d.download('Taipei', taipei), isNull);
      expect(d.errorCode, 'ROUTE_NO_REGION');
      expect(d.busy, isFalse);
    });
  });

  group('指示文字', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final zh = lookupAppLocalizations(const Locale('zh', 'Hant'));
    const turn = ManeuverDto(
      kind: ManeuverKindDto.turn,
      modifier: ModifierDto.left,
      road: '中山路',
      pointIndex: 1,
      distanceM: 100,
    );
    const round = ManeuverDto(
      kind: ManeuverKindDto.roundabout,
      modifier: ModifierDto.none,
      exit: 2,
      pointIndex: 1,
      distanceM: 100,
    );

    test('英文與繁中', () {
      expect(maneuverText(en, turn), 'Turn left onto 中山路');
      expect(maneuverText(zh, turn), '左轉進入中山路');
      expect(spokenInstruction(en, turn, 304), 'In 300 m, turn left onto 中山路');
      expect(spokenInstruction(zh, turn, 1520), '1.5 公里後左轉進入中山路');
      expect(maneuverText(zh, round), '在圓環從第 2 個出口離開');
      expect(distanceText(en, 42), '42 m');
      expect(durationText(zh, 3900), '1 小時 5 分');
      expect(routeErrorMessage(zh, 'ROUTE_NO_DATA'), contains('離線道路資料'));
      expect(routeErrorMessage(en, 'ROUTE_X'), 'Routing error (ROUTE_X)');
    });
  });

  test('TAK Server 收到隊友路線、刪除事件移除、過期移除', () async {
    var now = DateTime.utc(2026, 12, 15, 12);
    final bridge = FakeTakBridge();
    final c = TakController(
      bridge: bridge,
      settingsStore: TakSettingsStore(
        rootDir: Directory.systemTemp.createTempSync('nextak-tak-route'),
        secrets: MemorySecretStore(),
      ),
      location: FakeLocation(),
      clock: () => now,
    );
    await c.init();
    await c.saveSettings(
      const TakServerSettings(
        host: '127.0.0.1',
        port: 8087,
        tls: false,
        verifyHostname: false,
        callsign: 'ALPHA',
      ),
    );
    await c.connect();
    bridge.emit(ev(TakEventKind.connected));
    final ms = now.millisecondsSinceEpoch;
    SharedRouteDto route(String uid, int staleMs) => SharedRouteDto(
      uid: uid,
      name: 'BRAVO NAV',
      ownerUid: 'B',
      ownerCallsign: 'BRAVO',
      mode: TravelModeDto.walk,
      points: const [
        GeoPointDto(lat: 25, lon: 121),
        GeoPointDto(lat: 25.01, lon: 121),
      ],
      etaMs: ms + 600000,
      remainingM: 1200,
      timestampMs: ms,
      staleMs: staleMs,
    );
    bridge.emit(ev(TakEventKind.route, route: route('R1', ms + 3600000)));
    bridge.emit(ev(TakEventKind.route, route: route('R2', ms + 60000)));
    await Future<void>.delayed(Duration.zero);
    expect(c.routes.map((r) => r.uid), unorderedEquals(['R1', 'R2']));
    bridge.emit(ev(TakEventKind.unitRemoved, uid: 'R1'));
    await Future<void>.delayed(Duration.zero);
    expect(c.routes.map((r) => r.uid), ['R2']);

    // 分享通道：連線中可送，送出與撤除交給閘道。
    expect(c.routeSharer.canShare, isTrue);
    c.routeSharer.share(route('MINE', ms + 1));
    c.routeSharer.remove('MINE');
    expect(bridge.routes.single.uid, 'MINE');
    expect(bridge.deletedRoutes, ['MINE']);
    await c.disconnect();
    expect(c.routes, isEmpty);
    expect(c.routeSharer.canShare, isFalse);
  });
}
