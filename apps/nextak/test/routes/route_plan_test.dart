import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/nav/nav_controller.dart' show RouteSharer;
import 'package:nextak/nav/route_bridge.dart';
import 'package:nextak/routes/route_plan_controller.dart';
import 'package:nextak/routes/routes_page.dart';

class FakeRouteSharer implements RouteSharer {
  FakeRouteSharer({this.canShare = true, this.maxPoints = 100});

  @override
  bool canShare;

  @override
  final int maxPoints;

  @override
  Duration get updateInterval => const Duration(seconds: 10);

  final shared = <SharedRouteDto>[];
  final removed = <String>[];

  @override
  void share(SharedRouteDto route) => shared.add(route);

  @override
  void remove(String uid) => removed.add(uid);
}

const _pts = [
  GeoPointDto(lat: 25, lon: 121),
  GeoPointDto(lat: 25.001, lon: 121),
  GeoPointDto(lat: 25.002, lon: 121),
  GeoPointDto(lat: 25.003, lon: 121),
];

void main() {
  late Directory dir;
  final now = DateTime.utc(2026, 12, 17, 12);

  setUp(() => dir = Directory.systemTemp.createTempSync('nextak-routes'));
  tearDown(() => dir.deleteSync(recursive: true));

  RoutePlanController make(List<RouteSharer> sharers, {Listenable? links}) =>
      RoutePlanController(
        rootDir: dir,
        identity: () async => (uid: 'ME', callsign: 'ALPHA'),
        sharers: sharers,
        links: links,
        clock: () => now,
      );

  test('新增、存檔、重開後還在', () async {
    final c = make(const []);
    final r = await c.add(name: 'A', mode: TravelModeDto.walk, points: _pts);
    expect(r.ownerCallsign, 'ALPHA');
    expect(c.byLineId('plan:${r.uid}'), isNotNull);
    expect(c.byLineId('ring:${r.uid}'), isNull);
    await c.update(r.uid, name: 'B', mode: TravelModeDto.drive);
    final again = make(const []);
    await again.init();
    expect(again.routes.single.name, 'B');
    expect(again.routes.single.mode, TravelModeDto.drive);
    expect(again.routes.single.points, hasLength(4));
  });

  test('分享：只送已連線的通道，依點數上限抽樣；刪除時撤回', () async {
    final tak = FakeRouteSharer();
    final mesh = FakeRouteSharer(maxPoints: 2);
    final off = FakeRouteSharer(canShare: false);
    final c = make([tak, mesh, off]);
    final r = await c.add(name: 'A', mode: TravelModeDto.walk, points: _pts);
    expect(await c.share(r.uid), 2);
    expect(tak.shared.single.points, hasLength(4));
    expect(mesh.shared.single.points, [_pts.first, _pts.last]);
    expect(off.shared, isEmpty);
    expect(
      tak.shared.single.staleMs - tak.shared.single.timestampMs,
      RoutePlanController.sharedLifetime.inMilliseconds,
    );
    expect(c.byUid(r.uid)!.shared, isTrue);
    await c.remove(r.uid);
    expect(tak.removed, [r.uid]);
    expect(off.removed, isEmpty);
    expect(c.routes, isEmpty);
  });

  test('離線時刪除的已分享路線，重開後連上再補送撤回', () async {
    final tak = FakeRouteSharer();
    final links = ChangeNotifier();
    final c = make([tak], links: links);
    final r = await c.add(name: 'A', mode: TravelModeDto.walk, points: _pts);
    await c.share(r.uid);
    tak.canShare = false;
    await c.remove(r.uid);
    expect(tak.removed, isEmpty);
    c.dispose();
    final again = make([tak], links: links);
    await again.init();
    tak.canShare = true;
    links.notifyListeners();
    expect(tak.removed, [r.uid]);
    links.notifyListeners();
    expect(tak.removed, [r.uid]);
  });

  test('分享匯入的路線時另存成自己的，不動原建立者的 uid', () async {
    final tak = FakeRouteSharer();
    final c = make([tak]);
    await c.importRoutes([
      const SharedRouteDto(
        uid: 'ATAK-1',
        name: 'R',
        ownerUid: 'B',
        ownerCallsign: 'BRAVO',
        mode: TravelModeDto.walk,
        points: _pts,
        timestampMs: 1,
        staleMs: 1,
      ),
    ]);
    expect(await c.share('ATAK-1'), 1);
    expect(tak.shared.single.uid, isNot('ATAK-1'));
    expect(tak.shared.single.ownerUid, 'ME');
    final mine = c.routes.single;
    expect(mine.imported, isFalse);
    await c.remove(mine.uid);
    expect(tak.removed, [mine.uid]);
  });

  test('超過點數上限時保留起點與終點', () async {
    final c = make(const []);
    final many = [
      for (var k = 0; k < 1200; k++) GeoPointDto(lat: 25 + k * 1e-4, lon: 121),
    ];
    final r = await c.add(name: 'L', mode: TravelModeDto.drive, points: many);
    expect(r.points.length, RoutePlanController.maxPoints);
    expect(r.points.first, many.first);
    expect(r.points.last, many.last);
  });

  test('匯入：同 uid 只有較新的才取代', () async {
    final c = make(const []);
    SharedRouteDto s(int ts, String name) => SharedRouteDto(
      uid: 'ATAK-1',
      name: name,
      ownerUid: 'X',
      ownerCallsign: 'BRAVO',
      mode: TravelModeDto.walk,
      points: _pts,
      timestampMs: ts,
      staleMs: ts,
    );
    expect(await c.importRoutes([s(10, 'v1')]), 1);
    expect(await c.importRoutes([s(5, 'old')]), 0);
    expect(await c.importRoutes([s(20, 'v2')]), 1);
    expect(c.routes.single.name, 'v2');
    expect(c.routes.single.imported, isTrue);
    expect(
      await c.importRoutes([
        const SharedRouteDto(
          uid: 'bad',
          name: '',
          ownerUid: '',
          ownerCallsign: '',
          mode: TravelModeDto.walk,
          points: [GeoPointDto(lat: 1, lon: 1)],
          timestampMs: 0,
          staleMs: 0,
        ),
      ]),
      0,
    );
  });

  test('路線長度', () {
    expect(plannedRouteLengthM(_pts), closeTo(333.6, 1));
  });

  test('跟隨路線：兩次定位確認、可跳一個、到終點自動停止', () async {
    final c = make(const []);
    // 每點相隔約 111 公尺。
    final pts = [
      for (var k = 0; k < 5; k++) GeoPointDto(lat: 25 + k * 0.001, lon: 121),
    ];
    final r = await c.add(name: 'A', mode: TravelModeDto.walk, points: pts);
    c.follow(r.uid);
    expect(c.onPosition(25, 121), isNull);
    // 第一次進入範圍只記下，第二個不同位置才算。
    expect(c.onPosition(25.001, 121), isNull);
    expect(c.onPosition(25.001, 121), isNull);
    final cp1 = c.onPosition(25.0011, 121)!;
    expect((cp1.index, cp1.end), (1, false));
    // 跳過第 2 個，直接到第 3 個。
    c.onPosition(25.003, 121);
    final cp3 = c.onPosition(25.0031, 121)!;
    expect(cp3.index, 3);
    c.onPosition(25.004, 121);
    final end = c.onPosition(25.0041, 121)!;
    expect((end.index, end.end), (4, true));
    expect(c.followingUid, isNull);
  });

  test('繞圈路線：在起點開始跟隨不會直接回報終點', () async {
    final c = make(const []);
    const loop = [
      GeoPointDto(lat: 25, lon: 121),
      GeoPointDto(lat: 25.002, lon: 121),
      GeoPointDto(lat: 25.0001, lon: 121),
    ];
    final r = await c.add(name: 'L', mode: TravelModeDto.walk, points: loop);
    c.follow(r.uid);
    c.onPosition(25, 121);
    expect(c.onPosition(25.00005, 121), isNull);
    expect(c.followingUid, r.uid);
  });

  test('太密的路線點合併成檢查點', () {
    final dense = [
      for (var k = 0; k <= 100; k++)
        GeoPointDto(lat: 25 + k * 0.0001, lon: 121),
    ];
    final cps = RoutePlanController.checkpointsOf(dense);
    expect(cps.length, lessThan(15));
    expect(cps.last, 100);
  });

  test('跟隨時提供下一個檢查點位置；可關閉回報', () async {
    final c = make(const []);
    final far = [
      const GeoPointDto(lat: 25, lon: 121),
      const GeoPointDto(lat: 25.002, lon: 121),
      const GeoPointDto(lat: 25.004, lon: 121),
    ];
    final r = await c.add(name: 'R', mode: TravelModeDto.walk, points: far);
    expect(c.nextTarget, isNull);
    c.follow(r.uid, report: false);
    expect(c.reportCheckpoints, isFalse);
    expect(c.checkpointCount, 2);
    expect(c.nextTarget, (25.002, 121.0));
    c.onPosition(25.002, 121);
    c.onPosition(25.00201, 121);
    expect(c.nextTarget, (25.004, 121.0));
    c.follow(r.uid);
    expect(c.reportCheckpoints, isTrue);
    c.follow(null);
    expect(c.nextTarget, isNull);
  });
}
