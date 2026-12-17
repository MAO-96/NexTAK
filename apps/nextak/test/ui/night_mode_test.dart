import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/ui/display_settings.dart';
import 'package:nextak/ui/night_mode.dart';

void main() {
  test('夜間模式存檔後重開還在', () async {
    final dir = Directory.systemTemp.createTempSync('nextak-night');
    addTearDown(() => dir.deleteSync(recursive: true));
    final s = DisplaySettings(rootDir: dir);
    await s.init();
    expect(s.nightMode, isFalse);
    await s.setNightMode(true);
    final again = DisplaySettings(rootDir: dir);
    await again.init();
    expect(again.nightMode, isTrue);
  });

  test('紅光濾鏡：白色變紅、綠藍為 0、透明度不變', () {
    double row(int r, List<double> rgba) =>
        kNightRedMatrix[r * 5] * rgba[0] +
        kNightRedMatrix[r * 5 + 1] * rgba[1] +
        kNightRedMatrix[r * 5 + 2] * rgba[2] +
        kNightRedMatrix[r * 5 + 3] * rgba[3] +
        kNightRedMatrix[r * 5 + 4];
    const white = [255.0, 255.0, 255.0, 128.0];
    expect(row(0, white), greaterThan(200));
    expect(row(1, white), 0);
    expect(row(2, white), 0);
    expect(row(3, white), 128);
  });

  testWidgets('開啟時套用紅色濾鏡；地圖暗紅層不攔截點擊', (tester) async {
    var taps = 0;
    Widget app(bool on) => MaterialApp(
      home: NightModeFilter(
        enabled: on,
        child: Scaffold(
          body: Stack(
            children: [
              Center(
                child: TextButton(
                  onPressed: () => taps++,
                  child: const Text('Go'),
                ),
              ),
              if (on) const Positioned.fill(child: NightMapOverlay()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(false));
    expect(find.byType(ColorFiltered), findsNothing);
    await tester.pumpWidget(app(true));
    expect(find.byType(ColorFiltered), findsOneWidget);
    expect(find.byKey(const Key('night-mode-overlay')), findsOneWidget);
    await tester.tap(find.text('Go'));
    expect(taps, 1);
  });

  test('紅色元素在濾鏡後比一般灰色文字亮', () {
    double red(List<double> c) =>
        kNightRedMatrix[0] * c[0] +
        kNightRedMatrix[1] * c[1] +
        kNightRedMatrix[2] * c[2];
    expect(red([239, 83, 80]), greaterThan(red([138, 147, 142])));
  });
}
