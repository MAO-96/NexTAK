import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/geo.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nextak/nav/heading.dart';
import 'package:nextak/nav/nav_controller.dart';
import 'package:nextak/nav/nav_pointer.dart';
import 'package:nextak/nav/nav_settings.dart';
import 'package:nextak/nav/route_bridge.dart';
import 'package:nextak/nav/routing_data.dart';
import 'package:nextak/nav/routing_service.dart';
import 'package:nextak/tak/location_source.dart';

import '../tak/fake_tak.dart' show FakeLocation;
import 'fake_route.dart';

Future<void> pump() => Future<void>.delayed(Duration.zero);

/// 在暫存資料夾放一個涵蓋台北的離線區域。
Future<RoutingDataController> dataWithArea(FakeRouteBridge bridge) async {
  final dir = Directory.systemTemp.createTempSync('nextak-routing');
  File('${dir.path}/a.nxrg').writeAsBytesSync([0]);
  File('${dir.path}/areas.json').writeAsStringSync(
    jsonEncode([
      const RoutingArea(
        id: 'a',
        name: 'Taipei',
        bounds: GeoBounds(west: 120.9, south: 24.9, east: 121.1, north: 25.1),
        file: 'a.nxrg',
        createdMs: 0,
      ).toJson(),
    ]),
  );
  final d = RoutingDataController(rootDir: dir, bridge: bridge);
  await d.init();
  return d;
}

void main() {
  late FakeRouteBridge bridge;
  late FakeLocation location;
  late FakeSharer tak;
  late FakeSharer mesh;
  late FakeVoice voice;
  late NavController c;
  var now = DateTime.utc(2026, 12, 15, 12);
  final requests = <Uri>[];
  var onlineBody = '{"code":"Ok"}';

  Future<NavController> make({RoutingDataController? data}) async {
    final d = data ?? await dataWithArea(bridge);
    final ctl = NavController(
      routing: RoutingService(
        bridge: bridge,
        data: d,
        client: MockClient((r) async {
          requests.add(r.url);
          expect(r.headers['User-Agent'], startsWith('NexTAK/'));
          return http.Response(onlineBody, 200);
        }),
        clock: () => now,
      ),
      bridge: bridge,
      location: location,
      settingsStore: NavSettingsStore(
        rootDir: Directory.systemTemp.createTempSync('nextak-nav'),
      ),
      identity: () async =>
          const NavIdentity(uid: 'NEXTAK-ME', callsign: 'ALPHA'),
      strings: () => lookupAppLocalizations(const Locale('en')),
      sharers: [tak, mesh],
      voice: voice,
      clock: () => now,
    );
    await ctl.init();
    return ctl;
  }

  void fix(double lat, double lon) => location.fixesController.add(
    LocationFix(lat: lat, lon: lon, accuracyM: 5),
  );

  setUp(() async {
    bridge = FakeRouteBridge();
    location = FakeLocation();
    tak = FakeSharer();
    mesh = FakeSharer(updateInterval: const Duration(minutes: 5), maxPoints: 3);
    voice = FakeVoice();
    requests.clear();
    onlineBody = '{"code":"Ok"}';
    now = DateTime.utc(2026, 12, 15, 12);
    c = await make();
  });

  Future<void> planAndStart() async {
    final f = c.planTo(const GeoPointDto(lat: 25.004, lon: 121.0));
    await pump();
    fix(25.0, 121.0);
    await f;
    expect(c.phase, NavPhase.preview);
    await c.start();
    await pump();
  }

  test('方向箭頭：設定可存、指向下一個指示的位置', () async {
    expect(c.settings.pointer, isFalse);
    expect(
      NavSettings.fromJson(const NavSettings(pointer: true).toJson()).pointer,
      isTrue,
    );
    await planAndStart();
    final m = c.nextManeuver!;
    expect(c.pointerTarget, c.route!.points[m.pointIndex]);
    expect(pointerAngleDeg(90, null), 90);
    expect(pointerAngleDeg(10, 350), 20);
    expect(pointerAngleDeg(350, 10), 340);
  });

  testWidgets('方向箭頭依手機朝向轉動；沒有指南針時標示北方朝上', (tester) async {
    await tester.runAsync(planAndStart);
    final headings = StreamController<double>();
    Future<void> show(HeadingSource h) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NavPointer(controller: c, heading: h),
          ),
        ),
      );
      await tester.pump();
    }

    await show(_NoHeading());
    expect(find.text('North up (no compass)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(_StreamHeading(headings.stream));
    headings.add(45);
    await tester.pump();
    await tester.pump();
    expect(find.text('Next turn'), findsOneWidget);
    List<double> matrix() => tester
        .widget<Transform>(find.byKey(const Key('nav-pointer-arrow')))
        .transform
        .storage
        .toList();
    final before = matrix();
    headings.add(135);
    await tester.pump();
    await tester.pump();
    expect(matrix(), isNot(before), reason: '轉身後箭頭跟著轉');
    await headings.close();
  });

  test('離線區域涵蓋時用離線算路，預覽後開始導航並分享給隊友', () async {
    await planAndStart();
    expect(bridge.offlineCalls, hasLength(1));
    expect(requests, isEmpty);
    expect(c.phase, NavPhase.navigating);
    expect(bridge.started, hasLength(1));
    // 開始時對兩個通道都送出路線；Mesh 點數受限。
    expect(tak.shared, hasLength(1));
    expect(mesh.shared, hasLength(1));
    final r = tak.shared.single;
    expect(r.ownerUid, 'NEXTAK-ME');
    expect(r.ownerCallsign, 'ALPHA');
    expect(r.name, 'ALPHA NAV');
    expect(r.uid, startsWith('NEXTAK-ME.nav.'));
    expect(r.etaMs, isNotNull);
    expect(r.staleMs - r.timestampMs, greaterThanOrEqualTo(15 * 60 * 1000));
    expect(mesh.shared.single.points.length, lessThanOrEqualTo(3));
    // 開始時唸出第一個指示。
    expect(voice.spoken.first, contains('turn right onto East Rd'));
  });

  test('依進度提示、定期更新分享，抵達後撤除路線', () async {
    bridge.progress = (lat, _) {
      final along = (lat - 25.0) * 111200;
      return progressAt(bridge.route, along, arrived: lat >= 25.004);
    };
    await planAndStart();
    voice.spoken.clear();
    // 接近右轉（剩 51 m，進入最後一級 60 m）。
    fix(25.00154, 121.0);
    await pump();
    expect(c.progress!.nextManeuver, 1);
    expect(voice.spoken, ['Turn right onto East Rd']);
    expect(c.nextManeuver!.road, 'East Rd');
    // 30 秒後 TAK 更新，Mesh 還不到 5 分鐘。
    now = now.add(const Duration(seconds: 31));
    fix(25.002, 121.0);
    await pump();
    expect(tak.shared, hasLength(2));
    expect(mesh.shared, hasLength(1));
    // 抵達。
    fix(25.004, 121.0);
    await pump();
    expect(c.phase, NavPhase.arrived);
    expect(voice.spoken.last, 'You have arrived');
    expect(tak.removed, [tak.shared.first.uid]);
    expect(mesh.removed, [tak.shared.first.uid]);
    expect(bridge.stopped, 1);
  });

  test('設定不自動撤除時，抵達與結束都不送刪除', () async {
    await c.updateSettings(c.settings.copyWith(autoRemoveOnArrival: false));
    await planAndStart();
    await c.stop();
    expect(tak.removed, isEmpty);
    expect(c.phase, NavPhase.idle);
  });

  test('手動結束導航時撤除；不分享時不送任何東西', () async {
    await planAndStart();
    await c.stop();
    expect(tak.removed, hasLength(1));

    await c.updateSettings(c.settings.copyWith(shareWithTeam: false));
    tak.shared.clear();
    await planAndStart();
    await c.stop();
    expect(tak.shared, isEmpty);
    expect(tak.removed, hasLength(1));
  });

  test('偏離路線時重新規劃並更新分享', () async {
    bridge.progress = (lat, lon) =>
        progressAt(bridge.route, 10, offRoute: lon > 121.001);
    await planAndStart();
    expect(bridge.offlineCalls, hasLength(1));
    fix(25.0, 121.003);
    await pump();
    await pump();
    expect(bridge.offlineCalls, hasLength(2));
    expect(bridge.started, hasLength(2));
    expect(voice.spoken, contains('Rerouting'));
    expect(tak.shared, hasLength(2));
    // 重算後 Mesh 強制更新仍至少間隔 60 秒。
    expect(mesh.shared, hasLength(1));
    // 15 秒內不再重算。
    fix(25.0, 121.004);
    await pump();
    expect(bridge.offlineCalls, hasLength(2));
  });

  test('沒有離線資料時用線上服務（間隔與 User-Agent），只用離線時回報錯誤', () async {
    final empty = RoutingDataController(
      rootDir: Directory.systemTemp.createTempSync('nextak-routing-empty'),
      bridge: bridge,
    );
    c = await make(data: empty);
    final f = c.planTo(const GeoPointDto(lat: 25.004, lon: 121.0));
    await pump();
    fix(25.0, 121.0);
    await f;
    expect(c.route!.online, isTrue);
    expect(
      requests.single.toString(),
      startsWith('https://routing.openstreetmap.de/routed-car/route/v1/'),
    );
    await c.setMode(TravelModeDto.walk);
    expect(requests.last.toString(), contains('/routed-foot/'));

    await c.updateSettings(
      c.settings.copyWith(source: RoutingSource.offlineOnly),
    );
    await c.planTo(const GeoPointDto(lat: 25.004, lon: 121.0));
    expect(c.phase, NavPhase.idle);
    expect(c.errorCode, 'ROUTE_NO_DATA');

    await c.updateSettings(c.settings.copyWith(source: RoutingSource.auto));
    onlineBody = '{"code":"NoRoute"}';
    await c.planTo(const GeoPointDto(lat: 25.004, lon: 121.0));
    expect(c.errorCode, 'ROUTE_ONLINE_NO_ROUTE');
  });

  test('沒有定位權限時回報錯誤', () async {
    location.access = LocationAccess.denied;
    await c.planTo(const GeoPointDto(lat: 25.004, lon: 121.0));
    expect(c.errorCode, 'ROUTE_NO_LOCATION');
    expect(c.phase, NavPhase.idle);
  });

  test('設定存檔與讀回', () async {
    await c.updateSettings(
      c.settings.copyWith(arriveRadiusM: 100, voice: false),
    );
    final s = await c.settingsStore.load();
    expect(s.arriveRadiusM, 100);
    expect(s.voice, isFalse);
    expect(s.mode, TravelModeDto.drive);
  });
}

class _NoHeading implements HeadingSource {
  @override
  bool get available => false;

  @override
  Stream<double> headings({double? lat, double? lon}) => const Stream.empty();
}

class _StreamHeading implements HeadingSource {
  @override
  bool get available => true;

  _StreamHeading(this.s);
  final Stream<double> s;

  @override
  Stream<double> headings({double? lat, double? lon}) => s;
}
