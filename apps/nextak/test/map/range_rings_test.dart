import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/measure.dart';
import 'package:nextak/map/range_ring_dialog.dart';
import 'package:nextak/map/range_rings.dart';

void main() {
  test('圓的外框每一點到中心距離等於半徑', () {
    final pts = circlePoints(23.5, 120.9, 500, segments: 36);
    expect(pts, hasLength(37));
    expect(pts.first, pts.last);
    for (final p in pts) {
      expect(distanceMeters(23.5, 120.9, p.$1, p.$2), closeTo(500, 1));
    }
    // 換日線附近經度維持在 ±180 內。
    for (final p in circlePoints(0, 179.999, 1000)) {
      expect(p.$2.abs(), lessThanOrEqualTo(180));
    }
  });

  test('範圍環：線條、跟隨自己、存檔重開', () async {
    final dir = await Directory.systemTemp.createTemp('rings');
    addTearDown(() => dir.delete(recursive: true));
    final c = RangeRingController(rootDir: dir);
    await c.init();
    final fixed = await c.add(
      center: (25.0, 121.5),
      count: 3,
      spacingM: 100,
      bearingLines: true,
    );
    expect(fixed.lines(null), hasLength(3 + 8));
    expect(fixed.outerM, 300);
    final self = await c.add(count: 2, spacingM: 1000);
    expect(self.followsSelf, isTrue);
    expect(self.lines(null), isEmpty);
    expect(self.lines((24.0, 121.0)), hasLength(2));
    expect(c.byLineId('ring:${fixed.id}:2')?.id, fixed.id);
    expect(c.byLineId('shape:x'), isNull);
    // 超出範圍的值被限制。
    final big = await c.add(center: (0, 0), count: 99, spacingM: 1e9);
    expect(big.count, RangeRingController.maxCount);
    expect(big.spacingM, RangeRingController.maxSpacingM);
    await c.remove(big.id);

    final again = RangeRingController(rootDir: dir);
    await again.init();
    expect(again.rings, hasLength(2));
    expect(again.rings.first.bearingLines, isTrue);
    expect(again.rings.last.followsSelf, isTrue);
    await again.clear();
    final empty = RangeRingController(rootDir: dir);
    await empty.init();
    expect(empty.rings, isEmpty);
  });

  testWidgets('範圍環設定對話框', (tester) async {
    RangeRingSpec? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await RangeRingDialog.show(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ring-spacing-500')));
    await tester.tap(find.byKey(const Key('ring-bearing')));
    await tester.tap(find.byKey(const Key('ring-self')));
    await tester.tap(find.byKey(const Key('ring-save')));
    await tester.pumpAndSettle();
    expect(result?.count, 3);
    expect(result?.spacingM, 500);
    expect(result?.bearingLines, isTrue);
    expect(result?.followSelf, isTrue);
  });
}
