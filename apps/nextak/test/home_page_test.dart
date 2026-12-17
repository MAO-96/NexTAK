import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/core/core_bridge.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/l10n/locale.dart';
import 'package:nextak/main.dart';
import 'package:nextak/map/basemap.dart';
import 'package:nextak/map/basemap_store.dart';
import 'package:nextak/map/geo.dart';
import 'package:nextak/map/map_services.dart';
import 'package:nextak/map/offline/download_sheet.dart';
import 'package:nextak/map/offline/offline_controller.dart';
import 'package:nextak/map/offline/raster_downloader.dart';

import 'map/fake_map_data.dart';

/// 不載入原生函式庫的假核心，只驗證 UI 流程。
class FakeCore implements CoreBridge {
  PositionDto? last;

  @override
  String coreVersion() => 'nextak-core fake';

  @override
  String encodePositionCot(PositionDto position) {
    last = position;
    return '<event uid="${position.uid}"/>';
  }

  @override
  PositionDto decodePositionCot(String xml) => last!;
}

MapServices fakeMaps() {
  final data = FakeMapData();
  final store = BasemapStore(
    rootDir: Directory.systemTemp.createTempSync('nextak-ui'),
    mapData: data,
  );
  return MapServices(
    store: store,
    offline: OfflineController(
      store: store,
      raster: RasterDownloader(store: store, mapData: data),
      vector: null,
    ),
  );
}

void main() {
  testWidgets('主畫面是整面地圖加底部操作列，CoT 測試在設定的開發者工具', (tester) async {
    await tester.pumpWidget(NexTakApp(core: FakeCore(), maps: fakeMaps()));

    // 測試環境（桌面主機）不支援 MapLibre，應顯示替代畫面而非當機。
    expect(find.byKey(const Key('map-unsupported')), findsOneWidget);
    // 主畫面沒有標題列，也沒有開發測試按鈕。
    expect(find.byType(AppBar), findsNothing);
    expect(find.byKey(const Key('cot-test')), findsNothing);
    expect(find.byKey(const Key('open-more')), findsOneWidget);
    expect(find.byKey(const Key('locate-me')), findsOneWidget);
    expect(find.byKey(const Key('toggle-3d')), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    // 設定頁變長（開源與資料來源），開發者工具在下面，先捲過去。
    await tester.ensureVisible(find.byKey(const Key('open-devtools')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-devtools')));
    await tester.pumpAndSettle();
    expect(find.text('nextak-core fake'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cot-test')));
    await tester.pumpAndSettle();

    final result = tester.widget<SelectableText>(
      find.byKey(const Key('cot-result')),
    );
    // 測試環境預設語言為英文。
    expect(result.data, contains('CoT round trip succeeded'));
    expect(result.data, contains('NEXTAK-PHASE0-DEMO'));
  });

  testWidgets('底圖清單與離線地圖頁可開啟', (tester) async {
    await tester.pumpWidget(NexTakApp(core: FakeCore(), maps: fakeMaps()));

    await tester.tap(find.byKey(const Key('open-basemaps')));
    await tester.pumpAndSettle();
    expect(find.text('OpenFreeMap Liberty'), findsOneWidget);
    expect(find.byKey(const Key('import-map')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-offline')));
    await tester.pumpAndSettle();
    expect(find.text('No offline maps yet.'), findsOneWidget);
  });

  testWidgets('下載畫面依畫質顯示估計並擋下超量', (tester) async {
    final maps = fakeMaps();
    const src = Basemap(
      id: 'src',
      name: 'Topo',
      kind: BasemapKind.rasterTiles,
      tileUrls: ['https://t.example/{z}/{x}/{y}.png'],
      maxZoom: 20,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: supportedAppLocales,
        locale: supportedAppLocales[1],
        home: Scaffold(
          body: DownloadSheet(
            controller: maps.offline,
            basemap: src,
            bounds: const GeoBounds(
              west: 120,
              south: 22,
              east: 122,
              north: 25.3,
            ),
          ),
        ),
      ),
    );
    final estimate = find.byKey(const Key('download-estimate'));
    expect(tester.widget<Text>(estimate).data, startsWith('約 '));
    expect(find.byKey(const Key('download-problem')), findsNothing);

    await tester.tap(find.byKey(const Key('quality-20')));
    await tester.pump();
    expect(find.byKey(const Key('download-problem')), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('開始下載'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  test('語言：繁中系統用繁中，其他用英文', () {
    expect(resolveAppLocale(const [Locale('zh', 'TW')]).scriptCode, 'Hant');
    expect(
      resolveAppLocale(const [
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ]).scriptCode,
      'Hant',
    );
    expect(resolveAppLocale(const [Locale('zh', 'CN')]).languageCode, 'en');
    expect(resolveAppLocale(const [Locale('ja')]).languageCode, 'en');
  });
}
