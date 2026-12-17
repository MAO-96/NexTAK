import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/core/cot_errors.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/l10n/locale.dart';
import 'package:nextak/main.dart';
import 'package:nextak/settings/credits_page.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

void main() {
  group('LocaleController', () {
    test('預設跟隨系統，固定語言後存檔並可重新載入', () async {
      final dir = Directory.systemTemp.createTempSync('nextak-locale');
      final c = LocaleController(
        rootDir: dir,
        deviceLocales: () => const [Locale('zh', 'TW')],
      );
      await c.init();
      expect(c.language, AppLanguage.system);
      expect(c.fixedLocale, isNull);
      expect(c.effectiveLocale.scriptCode, 'Hant');

      await c.setLanguage(AppLanguage.english);
      expect(c.effectiveLocale.languageCode, 'en');
      expect(c.strings().cotTest, 'CoT test');

      final again = LocaleController(rootDir: dir);
      await again.init();
      expect(again.language, AppLanguage.english);
    });

    test('設定檔損壞時回到跟隨系統', () async {
      final dir = Directory.systemTemp.createTempSync('nextak-locale');
      File('${dir.path}/settings.json').writeAsStringSync('{not json');
      final c = LocaleController(rootDir: dir);
      await c.init();
      expect(c.language, AppLanguage.system);
    });
  });

  test('CoT 錯誤碼轉成在地化訊息', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final zh = lookupAppLocalizations(supportedAppLocales[1]);
    expect(
      cotErrorCode(Exception('COT_MISSING_POINT: missing <point> element')),
      'COT_MISSING_POINT',
    );
    expect(cotErrorCode(Exception('something else')), isNull);
    expect(cotErrorMessage(en, 'COT_XML'), en.errCotXml);
    expect(cotErrorMessage(zh, 'COT_XML'), zh.errCotXml);
    expect(cotErrorMessage(en, 'COT_NEW'), contains('COT_NEW'));
  });

  testWidgets('設定頁切換語言後整個 App 立即改變', (tester) async {
    final locale = LocaleController(deviceLocales: () => const [Locale('en')]);
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), locale: locale),
    );
    expect(find.text('More'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('language-traditionalChinese')));
    await tester.pumpAndSettle();
    expect(locale.language, AppLanguage.traditionalChinese);
    expect(find.text('語言'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    final zh = lookupAppLocalizations(supportedAppLocales[1]);
    expect(find.text(zh.navMore), findsOneWidget);
  });

  testWidgets('開源與資料來源集中一頁：內建來源與匯入圖源標示（去重）', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CreditsPage(
          importedAttributions: ['© Example Topo', ' © Example Topo ', ''],
        ),
      ),
    );
    expect(find.text('OpenStreetMap'), findsOneWidget);
    expect(find.text('Terrain Tiles on AWS'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('open-licenses')),
      200,
    );
    expect(find.text('© Example Topo'), findsOneWidget);
    expect(find.byKey(const Key('open-licenses')), findsOneWidget);
  });
}
