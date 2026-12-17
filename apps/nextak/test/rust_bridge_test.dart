@Tags(['rust'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/exercise/exercise_controller.dart';
import 'package:nextak/map/coords.dart';
import 'package:nextak/map/map_data_bridge.dart';
import 'package:nextak/markers/data_package_page.dart';
import 'package:nextak/mesh/mesh_bridge.dart';
import 'package:nextak/nav/route_bridge.dart';
import 'package:nextak/src/rust/api/core.dart';
import 'package:nextak/src/rust/frb_generated.dart';
import 'package:nextak/tak/tak_bridge.dart';

/// 以真正的 Rust 核心（主機版）驗證 Dart ↔ Rust 綁定。
/// 先在 core/ 執行 `cargo build --release -p nextak_ffi`，否則本測試略過。
String? _nativeLib() {
  const dir = '../../core/target/release';
  for (final name in [
    'libnextak_ffi.so',
    'libnextak_ffi.dylib',
    'nextak_ffi.dll',
  ]) {
    if (File('$dir/$name').existsSync()) return '$dir/$name';
  }
  return null;
}

void main() {
  final lib = _nativeLib();

  setUpAll(() async {
    if (lib != null) await RustLib.init();
  });

  test('座標格式：MGRS、TWD97 顯示與解析經 Rust', () {
    const c = RustCoordBridge();
    expect(
      c.format(25.033964, 121.564468, CoordFormatDto.mgrs),
      '51R UH 55170 69476',
    );
    expect(c.format(35, 139, CoordFormatDto.twd97), isNull);
    final p = c.parse('TWD97 306962 2769658')!;
    expect((p.$1 - 25.033964).abs() < 1e-4, isTrue);
    expect(c.parse('not a place'), isNull);
  });

  test('Dart → Rust → Dart CoT 往返', () {
    expect(coreVersion(), startsWith('nextak-core '));
    const p = PositionDto(
      uid: 'DART-TEST',
      callsign: 'DELTA & 1',
      lat: 22.6,
      lon: 120.3,
      haeM: 15.5,
      timestampMs: 1767225600000,
      staleMs: 1767225660000,
    );
    final xml = encodePositionCot(position: p);
    expect(xml, contains('uid="DART-TEST"'));
    expect(xml, contains('callsign="DELTA &amp; 1"'));
    expect(decodePositionCot(xml: xml), p);
    expect(() => decodePositionCot(xml: '<bad'), throwsA(anything));
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('Dart → Rust 圖資：ATAK 地圖來源與 MBTiles 寫讀', () async {
    const bridge = RustMapDataBridge();
    final src = bridge.parseAtakMapSource(
      '<customMapSource><name>T</name><maxZoom>5</maxZoom>'
      '<url>https://x.example/{\$z}/{\$x}/{\$y}.png</url></customMapSource>',
    );
    expect(src.tileUrls, ['https://x.example/{z}/{x}/{y}.png']);
    expect(
      () => bridge.parseAtakMapSource('<kml/>'),
      throwsA(
        predicate((e) => mapDataErrorCode(e!) == 'MAPDATA_NOT_MAP_SOURCE'),
      ),
    );

    final dir = await Directory.systemTemp.createTemp('nextak-mbtiles');
    final path = '${dir.path}/t.mbtiles';
    await bridge.mbtilesCreate(
      path,
      const TilePackageInfoDto(
        name: 'T',
        format: TileFormat.png,
        minZoom: 0,
        maxZoom: 1,
      ),
    );
    const id = TileIdDto(z: 1, x: 1, y: 0);
    expect(await bridge.mbtilesMissingTiles(path, [id]), [id]);
    await bridge.mbtilesPutTiles(path, [
      TileDataDto(id: id, data: Uint8List.fromList([1, 2, 3])),
    ]);
    expect(await bridge.mbtilesMissingTiles(path, [id]), isEmpty);
    final info = await bridge.readMbtilesInfo(path);
    expect(info.format, TileFormat.png);
    expect(info.name, 'T');
    await dir.delete(recursive: true);
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('TAK 閘道：錯誤碼與明文 TCP 本機伺服器收發', () async {
    const tak = RustTakBridge();
    expect(
      () => tak.inspectIdentity(Uint8List.fromList([1, 2]), 'x'),
      throwsA(
        predicate((e) => takErrorCode(e!) == 'TLS_CLIENT_CERT_UNREADABLE'),
      ),
    );
    expect(
      () => tak.readPackage('/nonexistent/pkg.zip'),
      throwsA(predicate((e) => takErrorCode(e!) == 'TAK_PACKAGE_INVALID')),
    );

    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final received = StringBuffer();
    server.listen((sock) {
      sock.listen((data) => received.write(String.fromCharCodes(data)));
      sock.write(
        '<event version="2.0" uid="ANDROID-1" type="a-f-G-U-C" how="m-g" '
        'time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" '
        'stale="2099-01-01T00:00:00Z"><point lat="25" lon="121.5" hae="0" '
        'ce="5" le="9999999"/><detail><contact callsign="BRAVO" '
        'endpoint="*:-1:stcp"/></detail></event>',
      );
    });
    final events = <TakEventDto>[];
    final sub = tak
        .connect(
          TakConnectDto(
            host: '127.0.0.1',
            port: server.port,
            tls: false,
            clientP12: Uint8List(0),
            clientPassword: '',
            ca: Uint8List(0),
            caPassword: '',
            verifyHostname: false,
            uid: 'NEXTAK-BRIDGE-TEST',
          ),
        )
        .listen(events.add);
    for (var i = 0; i < 50; i++) {
      if (events.any((e) => e.kind == TakEventKind.unit)) break;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final unit = events.firstWhere((e) => e.kind == TakEventKind.unit);
    expect(unit.position!.callsign, 'BRAVO');
    expect(unit.isContact, isTrue);

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    expect(
      tak.sendPosition(
        PositionDto(
          uid: 'NEXTAK-BRIDGE-TEST',
          callsign: 'ALPHA',
          lat: 24,
          lon: 120,
          timestampMs: now,
          staleMs: now + 60000,
        ),
        'Dark Green',
        'Medic',
      ),
      isTrue,
    );
    for (var i = 0; i < 50 && !received.toString().contains('ALPHA'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(received.toString(), contains('callsign="ALPHA"'));
    expect(
      received.toString(),
      contains('<__group name="Dark Green" role="Medic"/>'),
    );

    // 自己放的標記經 TAK Server 送出。
    expect(
      tak.sendMarker(
        MapMarkerDto(
          uid: 'NEXTAK-MRK-TEST',
          name: 'OP1',
          affiliation: MarkerAffiliationDto.hostile,
          lat: 24,
          lon: 120,
          remarks: 'bridge',
          creatorUid: 'NEXTAK-BRIDGE-TEST',
          creatorCallsign: 'ALPHA',
          timestampMs: now,
          staleMs: now + 60000,
        ),
      ),
      isTrue,
    );
    for (
      var i = 0;
      i < 50 && !received.toString().contains('NEXTAK-MRK-TEST');
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(received.toString(), contains('type="a-h-G"'));
    expect(received.toString(), contains('<remarks>bridge</remarks>'));

    await tak.disconnect();
    await sub.cancel();
    await server.close();
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('Meshtastic：頻道網址解析、握手封包、未就緒錯誤碼', () async {
    const mesh = RustMeshBridge();
    expect(mesh.supported, isTrue);
    expect(mesh.regions(), contains('TW'));
    final u = mesh.parseChannelUrl(
      'https://meshtastic.org/e/#CgMSAQESCAgBOAFAA0gB',
    );
    expect(u.region, 'US');
    expect(u.channels.single.publicKey, isTrue);
    final start = mesh.open(
      const MeshSelfDto(
        uid: 'NEXTAK-1',
        callsign: 'A',
        appVersion: 't',
        team: 'Cyan',
        role: 'Team Member',
      ),
      7,
    );
    expect(start, isNotEmpty);
    expect(mesh.radio()!.ready, isFalse);
    await expectLater(
      mesh.regionPackets('TW'),
      throwsA(predicate((e) => meshErrorCode(e!) == 'MESH_NOT_READY')),
    );
    await expectLater(
      mesh.rolePackets('TAK'),
      throwsA(predicate((e) => meshErrorCode(e!) == 'MESH_NOT_READY')),
    );
    expect(mesh.close(), isNotNull);
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('演練：裁判金鑰、簽章、驗證', () {
    const crypto = RustExerciseCrypto();
    final k = crypto.keygen();
    final e = ExerciseEventDto(
      exerciseId: 'a1b2c3d4',
      action: ExerciseActionDto.kia,
      targetUid: 'NEXTAK-1',
      actorUid: 'NEXTAK-9',
      atS: 1765900000,
    );
    final signed = crypto.sign(k.privateKey, e);
    expect(crypto.verify(k.publicKey, signed), isTrue);
    expect(crypto.verify(k.publicKey, e), isFalse);
    expect(crypto.verify(crypto.keygen().publicKey, signed), isFalse);
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('路線：匯入 PBF、離線算路、導航進度、線上回應、TAK 與 Mesh 分享', () async {
    const route = RustRouteBridge();
    final dir = Directory.systemTemp.createTempSync('nextak-route');
    final out = '${dir.path}/grid.nxrg';
    const bounds = BoundsDto(
      west: 120.999,
      south: 24.999,
      east: 121.008,
      north: 25.008,
    );
    expect(route.checkBounds(bounds), isNull);
    expect(
      route.checkBounds(
        const BoundsDto(west: 100, south: 10, east: 110, north: 11),
      ),
      'ROUTE_AREA_TOO_LARGE',
    );
    final events = await route
        .importPbf(
          '../../core/nextak-route/tests/fixtures/grid.osm.pbf',
          bounds,
          out,
        )
        .toList();
    expect(events.last.done, isTrue);
    expect(events.last.info!.nodes, 64);
    expect((await route.graphInfo(out)).edges, 2 * 2 * 8 * 7);

    final r = await route.computeOffline(
      out,
      const GeoPointDto(lat: 25.0, lon: 121.0),
      const GeoPointDto(lat: 25.004, lon: 121.003),
      TravelModeDto.drive,
    );
    expect(r.online, isFalse);
    expect(r.maneuvers.first.kind, ManeuverKindDto.depart);
    expect(r.maneuvers.last.kind, ManeuverKindDto.arrive);
    expect(r.distanceM, closeTo(4 * 111.2 + 3 * 100.8, 5));

    route.navStart(r, 30, 40);
    final p = route.navUpdate(r.points[1].lat, r.points[1].lon, 5)!;
    expect(p.offRoute, isFalse);
    expect(p.remainingM, lessThan(r.distanceM));
    expect(route.navUpdate(25.004, 121.003, 5)!.arrived, isTrue);
    route.navStop();
    expect(route.navUpdate(25.0, 121.0, 5), isNull);
    route.releaseGraph(out);

    await expectLater(
      route.computeOffline(
        out,
        const GeoPointDto(lat: 26.0, lon: 122.0),
        const GeoPointDto(lat: 25.004, lon: 121.003),
        TravelModeDto.walk,
      ),
      throwsA(predicate((e) => routeErrorCode(e!) == 'ROUTE_NO_ROAD_NEAR')),
    );
    await expectLater(
      route.parseOnline('{"code":"NoRoute"}', TravelModeDto.walk),
      throwsA(predicate((e) => routeErrorCode(e!) == 'ROUTE_ONLINE_NO_ROUTE')),
    );
    expect(
      route.onlineRequestPath(
        const GeoPointDto(lat: 25, lon: 121.5),
        const GeoPointDto(lat: 25.1, lon: 121.6),
      ),
      startsWith('route/v1/driving/121.500000,25.000000;'),
    );
    final simple = route.simplify(r.points, 3);
    expect(simple.length, lessThanOrEqualTo(3));

    // 沒有 TAK 連線時分享回傳 false；Mesh 未握手時回報錯誤碼。
    final shared = SharedRouteDto(
      uid: 'NEXTAK-1.nav.1',
      name: 'A NAV',
      ownerUid: 'NEXTAK-1',
      ownerCallsign: 'A',
      mode: TravelModeDto.drive,
      points: simple,
      timestampMs: 0,
      staleMs: 1,
    );
    const tak = RustTakBridge();
    expect(tak.sendRoute(shared), isFalse);
    expect(tak.deleteRoute(shared.uid), isFalse);
    await expectLater(
      const RustMeshBridge().routePackets(shared),
      throwsA(predicate((e) => meshErrorCode(e!) == 'MESH_NOT_READY')),
    );
    dir.deleteSync(recursive: true);
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('資料包：打包標記後讀回', () async {
    final dir = Directory.systemTemp.createTempSync('nextak-dp');
    final path = '${dir.path}/p.zip';
    const bridge = RustDataPackageBridge();
    final now = DateTime.now().millisecondsSinceEpoch;
    await bridge.build(path, 'P-1', 'Ops', [
      MapMarkerDto(
        uid: 'NEXTAK-MRK-0011223344556677',
        name: 'OP1',
        affiliation: MarkerAffiliationDto.hostile,
        lat: 25.03,
        lon: 121.56,
        remarks: 'bridge',
        creatorUid: 'NEXTAK-0000000000000001',
        creatorCallsign: 'ALPHA',
        timestampMs: now,
        staleMs: now + 60000,
      ),
    ], []);
    final p = await bridge.read(path, 3600000, '${dir.path}/att');
    expect(p.name, 'Ops');
    expect(p.markers.single.name, 'OP1');
    expect(p.markers.single.affiliation, MarkerAffiliationDto.hostile);
    expect(p.markers.single.remarks, 'bridge');
    expect(p.skipped, 0);
    await expectLater(
      bridge.read('${dir.path}/missing.zip', 1, ''),
      throwsA(anything),
    );
    dir.deleteSync(recursive: true);
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);
}
