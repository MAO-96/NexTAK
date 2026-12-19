import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/main.dart';
import 'package:nextak/map/map_follow.dart';
import 'package:nextak/map/scale_bar.dart';
import 'package:nextak/nav/heading.dart';
import 'package:nextak/tak/location_source.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;
import '../tak/fake_tak.dart' show FakeLocation;

class _Heading implements HeadingSource {
  _Heading(this.available);

  @override
  final bool available;
  final controller = StreamController<double>.broadcast();

  @override
  Stream<double> headings({double? lat, double? lon}) => controller.stream;
}

void main() {
  _atakLayoutTests();
  test('定位鈕順序：自由 → 跟隨 → 朝向 → 跟隨；沒有指南針時停在跟隨', () {
    expect(
      nextFollowMode(FollowMode.free, hasHeading: true),
      FollowMode.follow,
    );
    expect(
      nextFollowMode(FollowMode.follow, hasHeading: true),
      FollowMode.heading,
    );
    expect(
      nextFollowMode(FollowMode.heading, hasHeading: true),
      FollowMode.follow,
    );
    expect(
      nextFollowMode(FollowMode.follow, hasHeading: false),
      FollowMode.follow,
    );
  });

  test('方位夾角跨過 0°', () {
    expect(angleDiff(359, 1), closeTo(2, 1e-9));
    expect(angleDiff(10, 350), closeTo(20, 1e-9));
    expect(angleDiff(90, 270), closeTo(180, 1e-9));
  });

  test('比例尺取 1、2、5 × 10ⁿ，長度不超過上限', () {
    for (final z in [3.0, 8.5, 12.0, 15.3, 18.0]) {
      final (m, px) = scaleBarFor(25, z);
      expect(px, lessThanOrEqualTo(96));
      expect(px, greaterThan(96 / 5 - 1e-9));
      final lead = m / _pow10(m);
      expect([1.0, 2.0, 5.0], contains(closeTo(lead, 1e-6)));
    }
    // 赤道 zoom 0：一個像素約 78 km。
    expect(metersPerPixel(0, 0), closeTo(78271.5, 1));
    expect(formatScale(500), '500 m');
    expect(formatScale(2000), '2 km');
  });

  testWidgets('定位鈕切換跟隨與朝向；朝向時出現指北針，按下回到跟隨', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final loc = FakeLocation();
    final heading = _Heading(true);
    await tester.pumpWidget(
      NexTakApp(
        core: FakeCore(),
        maps: fakeMaps(),
        location: loc,
        heading: heading,
      ),
    );
    await tester.pumpAndSettle();
    loc.fixesController.add(const LocationFix(lat: 25.03, lon: 121.56));
    await tester.pumpAndSettle();

    Finder label(String s) => find.descendant(
      of: find.byKey(const Key('locate-me')),
      matching: find.text(s),
    );
    expect(label('Me'), findsOneWidget);
    // 指北針永遠在左上（ATAK 位置）。
    expect(find.byKey(const Key('north-up')), findsOneWidget);

    await tester.tap(find.byKey(const Key('locate-me')));
    await tester.pumpAndSettle();
    expect(label('Follow'), findsOneWidget);

    await tester.tap(find.byKey(const Key('locate-me')));
    await tester.pumpAndSettle();
    expect(label('Heading'), findsOneWidget);
    expect(heading.controller.hasListener, isTrue);
    heading.controller.add(90);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('self-heading')), findsOneWidget);

    await tester.tap(find.byKey(const Key('north-up')));
    await tester.pumpAndSettle();
    expect(label('Follow'), findsOneWidget);
    expect(heading.controller.hasListener, isFalse);
  });

  testWidgets('方向感測器串流直接結束：退回跟隨並提示', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final loc = FakeLocation();
    final heading = _Heading(true);
    await tester.pumpWidget(
      NexTakApp(
        core: FakeCore(),
        maps: fakeMaps(),
        location: loc,
        heading: heading,
      ),
    );
    await tester.pumpAndSettle();
    loc.fixesController.add(const LocationFix(lat: 25.03, lon: 121.56));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('locate-me')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('locate-me')));
    await tester.pumpAndSettle();
    await heading.controller.close();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('locate-me')),
        matching: find.text('Follow'),
      ),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('沒有指南針的平台不進朝向模式', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final loc = FakeLocation();
    await tester.pumpWidget(
      NexTakApp(
        core: FakeCore(),
        maps: fakeMaps(),
        location: loc,
        heading: _Heading(false),
      ),
    );
    await tester.pumpAndSettle();
    loc.fixesController.add(const LocationFix(lat: 25.03, lon: 121.56));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('locate-me')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('locate-me')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('locate-me')),
        matching: find.text('Follow'),
      ),
      findsOneWidget,
    );
  });
}

void _atakLayoutTests() {
  testWidgets('ATAK 式版面：左上指北針、左側定位與縮放、底部自身資訊列', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final loc = FakeLocation();
    await tester.pumpWidget(
      NexTakApp(
        core: FakeCore(),
        maps: fakeMaps(),
        location: loc,
        heading: _Heading(false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('top-toolbar')), findsOneWidget);
    expect(find.byKey(const Key('zoom-in')), findsOneWidget);
    expect(find.byKey(const Key('zoom-out')), findsOneWidget);
    final compass = tester.getCenter(find.byKey(const Key('north-up')));
    final locate = tester.getCenter(find.byKey(const Key('locate-me')));
    expect(compass.dx, lessThan(100));
    expect(locate.dx, lessThan(100));
    expect(find.text('NO GPS'), findsOneWidget);

    loc.fixesController.add(
      const LocationFix(
        lat: 25.03,
        lon: 121.56,
        altitudeM: 12,
        accuracyM: 5,
        speedMps: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NO GPS'), findsNothing);
    expect(find.text('25.03000, 121.56000'), findsOneWidget);
    expect(find.text('12 m'), findsOneWidget);
    expect(find.text('7 km/h'), findsOneWidget);
    expect(find.text('±5 m'), findsOneWidget);
  });
}

double _pow10(double m) {
  var p = 1.0;
  while (p * 10 <= m) {
    p *= 10;
  }
  while (p > m) {
    p /= 10;
  }
  return p;
}
