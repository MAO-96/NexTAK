import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/map/unit_symbols.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CoT 類型對應敵我框形', () {
    expect(unitFrameForCot('a-f-G'), UnitFrame.friendly);
    expect(unitFrameForCot('a-a-G-U'), UnitFrame.friendly);
    expect(unitFrameForCot('a-h-G'), UnitFrame.hostile);
    expect(unitFrameForCot('a-s-A'), UnitFrame.hostile);
    expect(unitFrameForCot('a-j-G'), UnitFrame.hostile);
    expect(unitFrameForCot('a-n-G'), UnitFrame.neutral);
    expect(unitFrameForCot('a-u-G'), UnitFrame.unknown);
    expect(unitFrameForCot('a-p-G'), UnitFrame.unknown);
    expect(unitFrameForCot('b-m-p-s-m'), isNull);
    expect(unitFrameForCot('u-d-f'), isNull);
    expect(unitFrameForCot(''), isNull);
  });

  test('過長名稱截斷', () {
    expect(unitLabelText('  敵方哨所 '), '敵方哨所');
    final long = unitLabelText('A' * 30);
    expect(long.runes.length, kUnitLabelMaxChars);
    expect(long.endsWith('…'), isTrue);
  });

  test('產生框形圖示 PNG，名稱越長圖越寬', () async {
    for (final f in UnitFrame.values) {
      final img = await renderUnitSymbol(f, '');
      final codec = await ui.instantiateImageCodec(img.png);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, img.width);
      expect(frame.image.height, img.height);
      expect(img.width, greaterThan(0));
    }
    final short = await renderUnitSymbol(UnitFrame.hostile, 'A');
    final wide = await renderUnitSymbol(UnitFrame.hostile, 'ABCDEFGHIJKLMNOP');
    expect(wide.width, greaterThan(short.width));
    // 名稱在框形下方，上方留同樣空白，框形中心仍是圖示中心。
    expect(
      short.height,
      greaterThan((await renderUnitSymbol(UnitFrame.hostile, '')).height),
    );
  });
}
