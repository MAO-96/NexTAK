import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/coords.dart';
import 'package:nextak/ui/display_settings.dart';

class _FakeCoords implements CoordBridge {
  @override
  String? format(double lat, double lon, CoordFormatDto f) =>
      f == CoordFormatDto.twd97 ? null : '${f.name} $lat $lon';

  @override
  (double, double)? parse(String text) =>
      text.trim() == '51R UH 55170 69476' ? (25.03, 121.56) : null;
}

void main() {
  testWidgets('準星座標：列出各格式、點選改顯示格式、前往座標驗證輸入', (tester) async {
    final settings = DisplaySettings();
    (double, double)? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await CoordSheet.show(
                context,
                lat: 1,
                lon: 2,
                coords: _FakeCoords(),
                settings: settings,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('mgrs 1.0 2.0'), findsOneWidget);
    // TWD97 不適用時顯示說明、不給複製。
    expect(find.byKey(const Key('copy-twd97')), findsNothing);
    await tester.tap(find.byKey(const Key('coord-mgrs')));
    await tester.pump();
    expect(settings.coordFormat, CoordFormatDto.mgrs);

    await tester.enterText(find.byKey(const Key('goto-input')), 'nowhere');
    await tester.tap(find.byKey(const Key('goto-submit')));
    await tester.pump();
    expect(find.text('Not a recognised coordinate'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('goto-input')),
      '51R UH 55170 69476',
    );
    await tester.tap(find.byKey(const Key('goto-submit')));
    await tester.pumpAndSettle();
    expect(result, (25.03, 121.56));
  });

  test('顯示設定存檔：座標格式與保留時間一起讀回', () async {
    final dir = await Directory.systemTemp.createTemp('display');
    addTearDown(() => dir.delete(recursive: true));
    final s = DisplaySettings(rootDir: dir);
    await s.init();
    expect(s.coordFormat, DisplaySettings.defaultCoordFormat);
    await s.setCoordFormat(CoordFormatDto.twd97);
    await s.setKeepStale(const Duration(minutes: 15));
    final again = DisplaySettings(rootDir: dir);
    await again.init();
    expect(again.coordFormat, CoordFormatDto.twd97);
    expect(again.keepStale, const Duration(minutes: 15));
  });
}
