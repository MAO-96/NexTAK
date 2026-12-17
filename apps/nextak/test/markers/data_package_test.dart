import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/markers/data_package_page.dart';
import 'package:nextak/markers/marker_controller.dart';
import 'package:nextak/nav/route_bridge.dart'
    show GeoPointDto, SharedRouteDto, TravelModeDto;
import 'package:nextak/routes/route_plan_controller.dart';
import 'package:nextak/shapes/shape_controller.dart';

import '../shapes/shape_test.dart' show FakeGeometry, teammateShape;
import 'marker_controller_test.dart' show FakeSharer;

MapMarkerDto marker(String uid, {String creator = '', int ts = 1000}) =>
    MapMarkerDto(
      uid: uid,
      name: 'M $uid',
      affiliation: MarkerAffiliationDto.hostile,
      lat: 25,
      lon: 121.5,
      remarks: '',
      creatorUid: creator,
      creatorCallsign: creator.isEmpty ? '' : 'BRAVO',
      timestampMs: ts,
      staleMs: ts + 1000,
    );

class FakeBridge implements DataPackageBridge {
  DataPackageDto? toRead;
  final built = <List<MapMarkerDto>>[];
  final builtShapes = <List<MapShapeDto>>[];
  final builtRoutes = <List<SharedRouteDto>>[];
  final builtAttachments = <List<AttachmentFileDto>>[];
  String? attachmentDir;

  @override
  Future<void> build(
    String path,
    String packageUid,
    String name,
    List<MapMarkerDto> markers,
    List<MapShapeDto> shapes,
    List<SharedRouteDto> routes,
    List<AttachmentFileDto> attachments,
  ) async {
    builtShapes.add(shapes);
    builtRoutes.add(routes);
    built.add(markers);
    builtAttachments.add(attachments);
    await File(path).writeAsBytes([0x50, 0x4b]);
  }

  @override
  Future<DataPackageDto> read(
    String path,
    int markerLifetimeMs,
    String attachmentDir,
  ) async {
    this.attachmentDir = attachmentDir;
    return toRead!;
  }
}

class FakeFiles implements DataPackageFiles {
  String? picked = '/fake/in.zip';
  final saved = <String>[];

  @override
  Future<String?> pick() async => picked;

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    saved.add(fileName);
    return true;
  }
}

void main() {
  const me = (uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA');

  test('匯入：較新的覆蓋、較舊的略過，且不自動分享', () async {
    final sharer = FakeSharer()..up = true;
    final c = MarkerController(identity: () async => me, sharers: [sharer]);
    await c.init();
    expect(await c.importMarkers([marker('A', ts: 2000)]), 1);
    expect(await c.importMarkers([marker('A', ts: 1000)]), 0);
    expect(await c.importMarkers([marker('A', ts: 3000), marker('B')]), 2);
    expect(c.markers.length, 2);
    expect(sharer.shared, isEmpty);
  });

  test('只有自己建立的標記會補送、修改分享、刪除時要求隊友移除', () async {
    final sharer = FakeSharer();
    final c = MarkerController(identity: () async => me, sharers: [sharer]);
    await c.init();
    await c.importMarkers([
      marker('MINE', creator: me.uid),
      marker('OLD'),
      marker('THEIRS', creator: 'NEXTAK-00000000000000FF'),
    ]);
    sharer.setUp(true);
    await Future<void>.delayed(Duration.zero);
    expect(sharer.shared.map((m) => m.uid), ['MINE']);
    expect(c.byUid('OLD')?.creatorUid, MarkerController.importedCreator);

    // 別人的標記修改只在本機，不分享也不要求移除。
    await c.update('THEIRS', affiliation: MarkerAffiliationDto.friendly);
    await c.update('OLD', name: 'renamed');
    expect(sharer.shared, hasLength(1));
    await c.delete('THEIRS');
    await c.delete('OLD');
    expect(sharer.removed, isEmpty);
    await c.delete('MINE');
    expect(sharer.removed.single.$1, 'MINE');
  });

  test('照片：存到標記資料夾、重開仍在、刪除標記一併刪除、匯入時帶入', () async {
    final root = Directory.systemTemp.createTempSync('nextak-photo');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = File('${root.path}/IMG_1.JPG')..writeAsBytesSync([1, 2, 3]);
    final c = MarkerController(rootDir: root, identity: () async => me);
    await c.init();
    final m = await c.add(
      name: 'P',
      affiliation: MarkerAffiliationDto.unknown,
      lat: 25,
      lon: 121,
    );
    await c.setPhoto(m.uid, src.path);
    final stored = c.photoPath(m.uid)!;
    expect(stored, startsWith('${root.path}/photos/'));
    expect(stored, endsWith('.jpg'));
    expect(File(stored).readAsBytesSync(), [1, 2, 3]);

    // 匯入的標記 uid 含斜線也能存。
    final png = File('${root.path}/x.png')..writeAsBytesSync([9]);
    await c.importMarkers([marker('a/b:c')], photos: {'a/b:c': png.path});
    expect(File(c.photoPath('a/b:c')!).readAsBytesSync(), [9]);

    // 重開：照片仍對得上；孤兒照片被清掉。
    File('${root.path}/photos/orphan.jpg').writeAsBytesSync([0]);
    final again = MarkerController(rootDir: root, identity: () async => me);
    await again.init();
    expect(again.photoPath(m.uid), stored);
    expect(again.photoPath('a/b:c'), isNotNull);
    expect(File('${root.path}/photos/orphan.jpg').existsSync(), isFalse);

    // 更換、移除、刪除標記。
    await again.setPhoto(m.uid, png.path);
    expect(File(stored).existsSync(), isFalse);
    expect(again.photoPath(m.uid), endsWith('.png'));
    await again.removePhoto('a/b:c');
    expect(again.photoPath('a/b:c'), isNull);
    final last = again.photoPath(m.uid)!;
    await again.delete(m.uid);
    expect(File(last).existsSync(), isFalse);
    expect(again.photoPath(m.uid), isNull);

    // markers.json 損壞時不清掉照片。
    final keepPhoto = again.photoPath('a/b:c');
    expect(keepPhoto, isNull);
    await again.importMarkers([marker('Z')], photos: {'Z': png.path});
    final z = again.photoPath('Z')!;
    File('${root.path}/markers.json').writeAsStringSync('{broken');
    final broken = MarkerController(rootDir: root, identity: () async => me);
    await broken.init();
    expect(broken.markers, isEmpty);
    expect(File(z).existsSync(), isTrue);
  });

  Future<void> pump(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: page,
      ),
    );
    await tester.pump();
  }

  testWidgets('匯入資料包：確認後加入標記', (tester) async {
    final c = MarkerController(identity: () async => me);
    await c.init();
    final bridge = FakeBridge()
      ..toRead = DataPackageDto(
        uid: 'P1',
        name: 'Ops',
        markers: [marker('X'), marker('Y')],
        shapes: const [],
        routes: const [],
        attachments: const [],
        skipped: 1,
      );
    await pump(
      tester,
      DataPackagePage(
        markers: c,
        workDir: Directory('/nonexistent'),
        bridge: bridge,
        files: FakeFiles(),
      ),
    );
    expect(
      find.text('No markers or drawings yet. Long-press the map to add one.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('datapackage-import')));
    await tester.pumpAndSettle();
    expect(find.text('Ops'), findsOneWidget);
    expect(find.textContaining('Import 2 items'), findsOneWidget);
    await tester.tap(find.byKey(const Key('datapackage-import-confirm')));
    await tester.pumpAndSettle();
    expect(c.markers.length, 2);
    expect(find.text('Imported 2 items'), findsOneWidget);
  });

  testWidgets('沒有勾選標記時不能匯出', (tester) async {
    final c = MarkerController(identity: () async => me);
    await c.init();
    await c.importMarkers([marker('A')]);
    await pump(
      tester,
      DataPackagePage(
        markers: c,
        workDir: Directory('/nonexistent'),
        bridge: FakeBridge(),
        files: FakeFiles(),
      ),
    );
    FilledButton button() => tester.widget<FilledButton>(
      find.byKey(const Key('datapackage-export')),
    );
    expect(button().onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('datapackage-marker-A')));
    await tester.pump();
    expect(button().onPressed, isNull);
  });

  testWidgets('匯出所選標記，並清掉暫存檔', (tester) async {
    final c = MarkerController(identity: () async => me);
    await c.init();
    await c.importMarkers(
      [marker('A'), marker('B')],
      photos: {'A': '/fake/a.jpg', 'B': '/fake/b.jpg'},
    );
    final bridge = FakeBridge();
    final files = FakeFiles();
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('nextak-dp'),
    ))!;
    addTearDown(() => dir.deleteSync(recursive: true));
    await pump(
      tester,
      DataPackagePage(markers: c, workDir: dir, bridge: bridge, files: files),
    );
    await tester.tap(find.byKey(const Key('datapackage-marker-B')));
    await tester.enterText(find.byKey(const Key('datapackage-name')), 'Op 1');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('datapackage-export')));
      for (var i = 0; i < 50 && files.saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(bridge.built.single.map((m) => m.uid), ['A']);
    expect(bridge.builtAttachments.single.single.path, '/fake/a.jpg');
    expect(files.saved.single, 'Op_1.zip');
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('繪圖也能匯出與匯入', (tester) async {
    final c = MarkerController(identity: () async => me);
    final shapes = ShapeController(
      identity: () async => me,
      geometry: const FakeGeometry(),
    );
    await tester.runAsync(() async {
      await c.init();
      await shapes.init();
      await shapes.add(
        kind: ShapeKindDto.polyline,
        points: const [(1.0, 1.0), (1.0, 2.0)],
        name: 'Route A',
      );
    });
    final bridge = FakeBridge()
      ..toRead = DataPackageDto(
        uid: 'P2',
        name: 'Plan',
        markers: const [],
        shapes: [teammateShape()],
        routes: const [],
        attachments: const [],
        skipped: 0,
      );
    final files = FakeFiles();
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('nextak-dp'),
    ))!;
    addTearDown(() => dir.deleteSync(recursive: true));
    await pump(
      tester,
      DataPackagePage(
        markers: c,
        shapes: shapes,
        workDir: dir,
        bridge: bridge,
        files: files,
      ),
    );
    expect(find.text('Route A'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('datapackage-export')));
      for (var i = 0; i < 50 && files.saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(bridge.built.single, isEmpty);
    expect(bridge.builtShapes.single.single.name, 'Route A');

    await tester.tap(find.byKey(const Key('datapackage-import')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Import 1 items'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('datapackage-import-confirm')));
      for (var i = 0; i < 50 && shapes.own.length < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(shapes.byUid('ATAK-SHAPE-1')?.name, 'OBJ');
    shapes.dispose();
  });

  testWidgets('路線也能匯出與匯入', (tester) async {
    final c = MarkerController(identity: () async => me);
    final plans = RoutePlanController(identity: () async => me);
    await tester.runAsync(() async {
      await c.init();
      await plans.add(
        name: 'Patrol',
        mode: TravelModeDto.walk,
        points: const [
          GeoPointDto(lat: 25, lon: 121),
          GeoPointDto(lat: 25.01, lon: 121.01),
        ],
      );
    });
    final bridge = FakeBridge()
      ..toRead = DataPackageDto(
        uid: 'P3',
        name: 'Routes',
        markers: const [],
        shapes: const [],
        routes: const [
          SharedRouteDto(
            uid: 'ATAK-ROUTE-1',
            name: 'Route 1',
            ownerUid: 'ANDROID-1',
            ownerCallsign: 'BRAVO',
            mode: TravelModeDto.drive,
            points: [
              GeoPointDto(lat: 24, lon: 120),
              GeoPointDto(lat: 24.1, lon: 120.1),
              GeoPointDto(lat: 24.2, lon: 120.1),
            ],
            timestampMs: 5,
            staleMs: 10,
          ),
        ],
        attachments: const [],
        skipped: 0,
      );
    final files = FakeFiles();
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('nextak-dp'),
    ))!;
    addTearDown(() => dir.deleteSync(recursive: true));
    await pump(
      tester,
      DataPackagePage(
        markers: c,
        routes: plans,
        workDir: dir,
        bridge: bridge,
        files: files,
      ),
    );
    expect(find.text('Patrol'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('datapackage-export')));
      for (var i = 0; i < 50 && files.saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(bridge.builtRoutes.single.single.name, 'Patrol');
    expect(bridge.builtRoutes.single.single.points, hasLength(2));

    await tester.tap(find.byKey(const Key('datapackage-import')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Import 1 items'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('datapackage-import-confirm')));
      for (var i = 0; i < 50 && plans.routes.length < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    final r = plans.byUid('ATAK-ROUTE-1')!;
    expect(r.imported, isTrue);
    expect(r.mode, TravelModeDto.drive);
    expect(r.ownerCallsign, 'BRAVO');
    plans.dispose();
  });
}
