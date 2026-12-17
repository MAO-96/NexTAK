import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/basemap.dart';
import 'package:nextak/map/geo.dart';
import 'package:nextak/map/basemap_sheet.dart';
import 'package:nextak/map/basemap_store.dart';
import 'package:nextak/main.dart';
import 'package:nextak/map/share_inbox.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

import 'fake_map_data.dart';

void main() {
  testWidgets('掃 QR 匯入地圖來源，再用 QR code 分享給隊友', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const xml = '<customMapSource><name>Topo</name></customMapSource>';
    late BasemapStore store;
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('nextak-sheet');
      store = BasemapStore(rootDir: dir, mapData: FakeMapData());
      await store.load();
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BasemapSheet(
            store: store,
            scanner: (_) async => xml,
            qrView: (d) => Text('QR:$d'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('import-map-qr')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    final b = store.items.firstWhere((b) => b.sourceXml != null);
    expect(b.name, 'ATAK Topo');

    await tester.tap(find.byKey(Key('share-${b.id}')));
    await tester.pumpAndSettle();
    expect(find.text('QR:$xml'), findsOneWidget);
  });

  testWidgets('匯入的離線地圖檔可以匯出給隊友（無人機正射圖）', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BasemapStore store;
    late File file;
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('nextak-export');
      file = File('${dir.path}/ortho.mbtiles');
      await file.writeAsBytes([1, 2, 3]);
      store = BasemapStore(rootDir: dir, mapData: FakeMapData());
      await store.load();
      await store.put(
        Basemap(
          id: 'ortho',
          name: 'Ortho: 2026/12',
          kind: BasemapKind.mbtiles,
          filePath: file.path,
        ),
      );
    });
    final saved = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BasemapSheet(
            store: store,
            saver: (name, f) async {
              saved.add('$name|${f.path}');
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('export-osm')), findsNothing);
    await tester.tap(find.byKey(const Key('export-ortho')));
    // 匯出前會真的檢查檔案存在（真實 IO），等到存檔被呼叫為止。
    for (var i = 0; i < 100 && saved.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pump();
    expect(saved, ['Ortho_ 2026_12.mbtiles|${file.path}']);
    expect(find.text('Map file saved'), findsOneWidget);
  });

  test('從圖源下載的離線區域不提供匯出', () {
    const area = Basemap(
      id: 'dl',
      name: 'Area',
      kind: BasemapKind.mbtiles,
      filePath: '/x/dl.mbtiles',
      download: RasterDownload(
        sourceId: 's',
        bounds: GeoBounds(south: 0, west: 0, north: 1, east: 1),
        minZoom: 1,
        maxZoom: 2,
        totalTiles: 5,
        state: DownloadState.complete,
      ),
    );
    expect(BasemapSheet.canExport(area), isFalse);
  });

  test('匯出檔名去掉不合法字元並補副檔名', () {
    String name(String n, BasemapKind k) =>
        exportFileName(Basemap(id: 'x', name: n, kind: k, filePath: '/x'));
    expect(name('a.pmtiles', BasemapKind.pmtiles), 'a.pmtiles');
    expect(name('  ', BasemapKind.mbtiles), 'map.mbtiles');
    expect(name('Area 51', BasemapKind.mbtiles), 'Area 51.mbtiles');
  });

  test('分享到 NexTAK 的地圖來源：文字與檔案都匯入，檔案匯入後刪除', () async {
    final dir = await Directory.systemTemp.createTemp('nextak-share');
    final store = BasemapStore(rootDir: dir, mapData: FakeMapData());
    await store.load();
    final a = await importShared(
      store,
      const SharedItem.text(
        '<customMapSource><name>A</name></customMapSource>',
      ),
    );
    expect(a.single.sourceXml, contains('<name>A</name>'));
    final f = File('${dir.path}/shared.xml');
    await f.writeAsString('<customMapSource><name>B</name></customMapSource>');
    final b = await importShared(store, SharedItem.file(f.path, 'b.xml'));
    expect(b.single.sourceXml, contains('<name>B</name>'));
    expect(f.existsSync(), isFalse);
    expect(
      SharedItem.fromMap({'path': '/x/y.zip', 'name': 'y.zip'})?.name,
      'y.zip',
    );
    expect(SharedItem.fromMap({'text': 'https://a'})?.text, 'https://a');
    expect(SharedItem.fromMap({}), isNull);
  });

  testWidgets('主畫面啟動時向收件匣取分享', (tester) async {
    final inbox = _FakeInbox(null);
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), shareInbox: inbox),
    );
    await tester.pump();
    expect(inbox.taken, isTrue);
  });
}

class _FakeInbox implements ShareInbox {
  _FakeInbox(this.first);

  SharedItem? first;
  final controller = StreamController<SharedItem>.broadcast();

  @override
  Stream<SharedItem> get items => controller.stream;

  bool taken = false;

  @override
  Future<SharedItem?> take() async {
    taken = true;
    final f = first;
    first = null;
    return f;
  }
}
