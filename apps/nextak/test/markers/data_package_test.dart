import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/markers/data_package_page.dart';
import 'package:nextak/markers/marker_controller.dart';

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

  @override
  Future<void> build(
    String path,
    String packageUid,
    String name,
    List<MapMarkerDto> markers,
  ) async {
    built.add(markers);
    await File(path).writeAsBytes([0x50, 0x4b]);
  }

  @override
  Future<DataPackageDto> read(String path, int markerLifetimeMs) async =>
      toRead!;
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
      find.text('No markers yet. Long-press the map to add one.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('datapackage-import')));
    await tester.pumpAndSettle();
    expect(find.text('Ops'), findsOneWidget);
    expect(find.textContaining('Import 2 markers'), findsOneWidget);
    await tester.tap(find.byKey(const Key('datapackage-import-confirm')));
    await tester.pumpAndSettle();
    expect(c.markers.length, 2);
    expect(find.text('Imported 2 markers'), findsOneWidget);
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
    await c.importMarkers([marker('A'), marker('B')]);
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
    expect(files.saved.single, 'Op_1.zip');
    expect(dir.listSync(), isEmpty);
  });
}
