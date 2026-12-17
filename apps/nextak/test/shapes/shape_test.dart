import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/shapes/shape_controller.dart';
import 'package:nextak/shapes/shape_page.dart';

/// 不需原生函式庫的幾何（只檢查點數與半徑）。
class FakeGeometry implements ShapeGeometry {
  const FakeGeometry();

  @override
  List<(double, double)> outline(MapShapeDto shape, {int segments = 48}) => [
    for (final p in shape.points) (p.lat, p.lon),
  ];

  @override
  List<(double, double)> rectangle((double, double) a, (double, double) b) => [
    a,
    (a.$1, b.$2),
    b,
    (b.$1, a.$2),
  ];

  @override
  double distanceM((double, double) a, (double, double) b) =>
      (a.$1 - b.$1).abs() * 111000;

  @override
  bool isValid(MapShapeDto s) => switch (s.kind) {
    ShapeKindDto.polyline => s.points.length >= 2,
    ShapeKindDto.polygon => s.points.length >= 3,
    ShapeKindDto.rectangle => s.points.length == 4,
    ShapeKindDto.circle => s.points.length == 1 && s.radiusM > 0,
  };
}

class FakeLink extends ChangeNotifier implements ShapeLink {
  bool up = true;
  final shared = <MapShapeDto>[];
  final removedSent = <(String, String)>[];
  final _shapes = StreamController<MapShapeDto>.broadcast();
  final _removed = StreamController<String>.broadcast();

  void receive(MapShapeDto s) => _shapes.add(s);
  void delete(String uid) => _removed.add(uid);

  void setUp(bool v) {
    up = v;
    notifyListeners();
  }

  @override
  bool get active => up;

  @override
  Listenable get changes => this;

  @override
  Stream<MapShapeDto> get shapes => _shapes.stream;

  @override
  Stream<String> get removed => _removed.stream;

  @override
  void share(MapShapeDto shape) => shared.add(shape);

  @override
  void remove(String uid, String cotType) => removedSent.add((uid, cotType));
}

MapShapeDto teammateShape({int ts = 1000, int stale = 999999999999}) =>
    MapShapeDto(
      uid: 'ATAK-SHAPE-1',
      name: 'OBJ',
      kind: ShapeKindDto.polygon,
      points: const [
        GeoPointDto(lat: 1, lon: 1),
        GeoPointDto(lat: 1, lon: 2),
        GeoPointDto(lat: 2, lon: 2),
      ],
      radiusM: 0,
      strokeArgb: 0xFFF44336,
      strokeWeight: 3,
      fillArgb: 0x40F44336,
      remarks: '',
      creatorUid: 'ANDROID-2',
      creatorCallsign: 'BRAVO',
      timestampMs: ts,
      staleMs: stale,
    );

void main() {
  var now = DateTime.utc(2026, 12, 17, 12);
  ShapeController make(FakeLink link, {Directory? dir}) => ShapeController(
    rootDir: dir,
    identity: () async => (uid: 'NEXTAK-ME', callsign: 'ALPHA'),
    links: [link],
    geometry: const FakeGeometry(),
    clock: () => now,
    random: Random(1),
  );

  test('新增、修改、刪除自己的圖形並分享', () async {
    final link = FakeLink();
    final c = make(link);
    await c.init();
    final s = await c.add(
      kind: ShapeKindDto.polygon,
      points: const [(1.0, 1.0), (1.0, 2.0), (2.0, 2.0)],
      name: 'AO',
      fill: true,
    );
    expect(s, isNotNull);
    expect(s!.creatorCallsign, 'ALPHA');
    expect(s.fillArgb, shapeFillOf(0xFFFFEB3B));
    expect(link.shared.single.uid, s.uid);

    // 折線不填色；點數不足時不建立。
    final line = await c.add(
      kind: ShapeKindDto.polyline,
      points: const [(1.0, 1.0), (1.0, 2.0)],
      name: 'L',
      fill: true,
    );
    expect(line!.fillArgb, isNull);
    expect(
      await c.add(
        kind: ShapeKindDto.circle,
        points: const [(1.0, 1.0)],
        name: 'C',
      ),
      isNull,
    );

    await c.update(s.uid, strokeArgb: 0xFF2196F3, fill: false, name: 'AO 2');
    final u = c.byUid(s.uid)!;
    expect(u.name, 'AO 2');
    expect(u.fillArgb, isNull);
    expect(u.strokeArgb, 0xFF2196F3);
    expect(link.shared.last.name, 'AO 2');

    await c.delete(s.uid);
    expect(c.byUid(s.uid), isNull);
    expect(link.removedSent.single, (s.uid, 'u-d-f'));
  });

  test('收到隊友圖形：顯示、較舊的不覆蓋、刪除事件移除、自己的不重複', () async {
    final link = FakeLink();
    final c = make(link);
    await c.init();
    link.receive(teammateShape(ts: 2000));
    await Future<void>.delayed(Duration.zero);
    expect(c.received.single.creatorCallsign, 'BRAVO');
    link.receive(teammateShape(ts: 1000));
    await Future<void>.delayed(Duration.zero);
    expect(c.received.single.timestampMs, 2000);
    c.showReceived = false;
    expect(c.visible, isEmpty);
    c.showReceived = true;

    final own = await c.add(
      kind: ShapeKindDto.polyline,
      points: const [(1.0, 1.0), (1.0, 2.0)],
      name: 'L',
    );
    link.receive(own!);
    await Future<void>.delayed(Duration.zero);
    expect(c.received, hasLength(1));

    link.delete('ATAK-SHAPE-1');
    await Future<void>.delayed(Duration.zero);
    expect(c.received, isEmpty);

    // 過期後移除。
    link.receive(
      teammateShape(stale: now.millisecondsSinceEpoch - 10 * 60 * 1000),
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.received, hasLength(1));
    c.prune();
    expect(c.received, isEmpty);
    c.dispose();
  });

  test('重新連上時以新時間補送；存檔後重開仍在', () async {
    final dir = await Directory.systemTemp.createTemp('shapes');
    addTearDown(() => dir.delete(recursive: true));
    final link = FakeLink()..up = false;
    final c = make(link, dir: dir);
    await c.init();
    final s = await c.add(
      kind: ShapeKindDto.circle,
      points: const [(23.0, 121.0)],
      radiusM: 250,
      name: 'C',
    );
    expect(link.shared, isEmpty);
    now = now.add(const Duration(hours: 1));
    link.setUp(true);
    expect(link.shared.single.uid, s!.uid);
    expect(link.shared.single.timestampMs, now.millisecondsSinceEpoch);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final again = make(FakeLink(), dir: dir);
    await again.init();
    final back = again.own.single;
    expect(back.kind, ShapeKindDto.circle);
    expect(back.radiusM, 250);
    expect(back.points.single.lat, 23.0);
    expect(back.timestampMs, now.millisecondsSinceEpoch);
  });

  test('離線時刪除：連上後補送刪除，重開 App 仍記得；快過期時自動重送', () async {
    final dir = await Directory.systemTemp.createTemp('shapes');
    addTearDown(() => dir.delete(recursive: true));
    final link = FakeLink();
    final c = make(link, dir: dir);
    await c.init();
    final s = await c.add(
      kind: ShapeKindDto.polyline,
      points: const [(1.0, 1.0), (1.0, 2.0)],
      name: 'L',
    );
    link.setUp(false);
    await c.delete(s!.uid);
    expect(link.removedSent, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final link2 = FakeLink()..up = false;
    final again = make(link2, dir: dir);
    await again.init();
    expect(again.own, isEmpty);
    link2.setUp(true);
    expect(link2.removedSent.single, (s.uid, 'u-d-f'));
    // 刪掉的圖形繞回來時不當成隊友的。
    link2.receive(s);
    await Future<void>.delayed(Duration.zero);
    expect(again.received, isEmpty);

    final kept = await again.add(
      kind: ShapeKindDto.polyline,
      points: const [(1.0, 1.0), (1.0, 2.0)],
      name: 'K',
    );
    link2.shared.clear();
    now = now.add(const Duration(days: 6, hours: 1));
    await again.refreshAging();
    expect(link2.shared.single.uid, kept!.uid);
    expect(link2.shared.single.timestampMs, now.millisecondsSinceEpoch);
  });

  test('匯入資料包的圖形只存本機：不分享、修改不送、刪除不要求隊友移除', () async {
    final link = FakeLink();
    final c = make(link);
    await c.init();
    expect(await c.importShapes([teammateShape(ts: 2000)]), 1);
    expect(await c.importShapes([teammateShape(ts: 1000)]), 0);
    expect(c.isOwn('ATAK-SHAPE-1'), isTrue);
    expect(link.shared, isEmpty);
    await c.update('ATAK-SHAPE-1', name: 'OBJ 2');
    expect(c.byUid('ATAK-SHAPE-1')!.name, 'OBJ 2');
    expect(link.shared, isEmpty);
    link.setUp(false);
    link.setUp(true);
    expect(link.shared, isEmpty);
    await c.delete('ATAK-SHAPE-1');
    expect(c.own, isEmpty);
    expect(link.removedSent, isEmpty);

    // 匯入的副本之後跟著建立者的即時更新與刪除。
    await c.importShapes([teammateShape(ts: 2000)]);
    link.receive(teammateShape(ts: 3000));
    await Future<void>.delayed(Duration.zero);
    expect(c.isOwn('ATAK-SHAPE-1'), isFalse);
    expect(c.received.single.timestampMs, 3000);
    await c.importShapes([teammateShape(ts: 2500)]);
    expect(c.isOwn('ATAK-SHAPE-1'), isFalse);
    link.delete('ATAK-SHAPE-1');
    await Future<void>.delayed(Duration.zero);
    expect(c.visible, isEmpty);
    await c.importShapes([teammateShape(ts: 4000)]);
    link.delete('ATAK-SHAPE-1');
    await Future<void>.delayed(Duration.zero);
    expect(c.own, isEmpty);
  });

  test('JSON 損壞或欄位錯誤時略過', () {
    expect(shapeFromJson({'uid': 'x', 'kind': 'nope', 'points': []}), isNull);
    expect(
      shapeFromJson({
        'uid': 'x',
        'kind': 'polyline',
        'points': [
          [1, 'a'],
        ],
      }),
      isNull,
    );
    final ok = shapeFromJson(shapeToJson(teammateShape()))!;
    expect(ok.fillArgb, 0x40F44336);
    expect(argbHex(0xFFF44336), '#F44336');
  });

  testWidgets('圖形清單：顯示自己與隊友的，可隱藏與移除', (tester) async {
    final link = FakeLink();
    final c = make(link);
    await tester.runAsync(() async {
      await c.init();
      await c.add(
        kind: ShapeKindDto.rectangle,
        points: const [(1.0, 1.0), (1.0, 2.0), (2.0, 2.0), (2.0, 1.0)],
        name: 'Box',
      );
      link.receive(teammateShape());
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ShapesPage(controller: c),
      ),
    );
    expect(find.text('Box'), findsOneWidget);
    expect(find.text('OBJ'), findsOneWidget);
    expect(find.textContaining('BRAVO'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shape-menu-ATAK-SHAPE-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from my map'));
    await tester.pumpAndSettle();
    expect(find.text('OBJ'), findsNothing);
    expect(link.removedSent, isEmpty);
    c.dispose();
  });

  testWidgets('編輯對話框：選顏色與填色', (tester) async {
    ShapeEdit? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await ShapeEditDialog.show(
                context,
                title: 'New drawing',
                kind: ShapeKindDto.polygon,
                name: 'Polygon 1',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shape-color-fff44336')));
    await tester.tap(find.byKey(const Key('shape-fill')));
    await tester.enterText(find.byKey(const Key('shape-name')), 'OBJ A');
    await tester.tap(find.byKey(const Key('shape-save')));
    await tester.pumpAndSettle();
    expect(result?.name, 'OBJ A');
    expect(result?.strokeArgb, 0xFFF44336);
    expect(result?.fill, isTrue);
  });
}
