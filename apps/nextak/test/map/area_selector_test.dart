import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/map/geo.dart';
import 'package:nextak/map/offline/area_selector.dart';

void main() {
  const view = GeoBounds(west: 120, south: 22, east: 122, north: 26);

  test('整個畫面就是原本的範圍', () {
    final b = boundsFromFraction(view, const Rect.fromLTRB(0, 0, 1, 1));
    expect(b.west, closeTo(120, 1e-9));
    expect(b.east, closeTo(122, 1e-9));
    expect(b.north, closeTo(26, 1e-9));
    expect(b.south, closeTo(22, 1e-9));
  });

  test('經度線性；緯度依麥卡托（畫面中線略偏北於緯度中點）', () {
    final b = boundsFromFraction(view, const Rect.fromLTRB(0.5, 0, 1, 0.5));
    expect(b.west, closeTo(121, 1e-9));
    expect(b.south, greaterThan(24));
    expect(b.south, lessThan(24.1));
  });

  test('跨換日線', () {
    const v = GeoBounds(west: 179, south: -1, east: -179, north: 1);
    final b = boundsFromFraction(v, const Rect.fromLTRB(0.75, 0, 1, 1));
    expect(b.west, closeTo(-179.5, 1e-9));
    expect(b.east, closeTo(-179, 1e-9));
  });

  testWidgets('拖曳角落改變框；下一步回傳框；取消', (tester) async {
    Rect? got;
    var cancelled = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AreaSelector(
            onCancel: () => cancelled = true,
            onNext: (f) => got = f,
          ),
        ),
      ),
    );
    await tester.drag(
      find.byKey(const Key('area-corner-0')),
      const Offset(-1000, -1000),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('area-next')));
    expect(got!.left, 0);
    expect(got!.top, 0);
    expect(got!.right, closeTo(0.88, 1e-9));
    await tester.drag(
      find.byKey(const Key('area-corner-2')),
      const Offset(-2000, -2000),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('area-next')));
    expect(got!.width, closeTo(0.08, 1e-9));
    await tester.tap(find.byKey(const Key('area-cancel')));
    expect(cancelled, isTrue);
  });
}
