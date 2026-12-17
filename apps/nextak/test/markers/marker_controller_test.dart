import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/markers/marker_controller.dart';
import 'package:nextak/markers/marker_editor.dart';

class FakeSharer extends ChangeNotifier implements MarkerSharer {
  bool up = false;
  final shared = <MapMarkerDto>[];
  final removed = <(String, String)>[];

  @override
  bool get canShare => up;

  @override
  Listenable get changes => this;

  void setUp(bool v) {
    up = v;
    notifyListeners();
  }

  @override
  void share(MapMarkerDto marker) => shared.add(marker);

  @override
  void remove(String uid, String cotType) => removed.add((uid, cotType));
}

void main() {
  late Directory dir;
  late FakeSharer sharer;
  var now = DateTime.utc(2026, 12, 17, 6);

  MarkerController make() => MarkerController(
    rootDir: dir,
    identity: () async => (uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA'),
    sharers: [sharer],
    clock: () => now,
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('nextak-markers');
    sharer = FakeSharer();
  });

  test('新增、修改、刪除會存檔並分享給連線中的管道', () async {
    final c = make();
    await c.init();
    sharer.up = true;
    final m = await c.add(
      name: 'OP1',
      affiliation: MarkerAffiliationDto.hostile,
      lat: 25,
      lon: 121.5,
      remarks: '2 vehicles',
    );
    expect(m.uid, matches(RegExp(r'^NEXTAK-MRK-[0-9A-F]{16}$')));
    expect(m.creatorCallsign, 'ALPHA');
    expect(m.staleMs - m.timestampMs, MarkerController.lifetime.inMilliseconds);
    expect(sharer.shared.single.name, 'OP1');

    // 改屬性：先請對方刪掉舊類型，再送新的。
    await c.update(m.uid, affiliation: MarkerAffiliationDto.friendly);
    expect(sharer.removed.single, (m.uid, 'a-h-G'));
    expect(sharer.shared.last.affiliation, MarkerAffiliationDto.friendly);

    final reloaded = make();
    await reloaded.init();
    expect(reloaded.markers.single.affiliation, MarkerAffiliationDto.friendly);
    expect(reloaded.markers.single.remarks, '2 vehicles');

    await c.delete(m.uid);
    expect(sharer.removed.last, (m.uid, 'a-f-G'));
    final empty = make();
    await empty.init();
    expect(empty.markers, isEmpty);
  });

  test('離線時只存檔；連上後以新的時間補送全部標記', () async {
    final c = make();
    await c.init();
    await c.add(
      name: 'A',
      affiliation: MarkerAffiliationDto.unknown,
      lat: 1,
      lon: 2,
    );
    expect(sharer.shared, isEmpty);
    now = now.add(const Duration(hours: 1));
    sharer.setUp(true);
    await Future<void>.delayed(Duration.zero);
    expect(sharer.shared.single.name, 'A');
    expect(sharer.shared.single.timestampMs, now.millisecondsSinceEpoch);
    // 已連線時狀態變化不重送。
    sharer.setUp(true);
    await Future<void>.delayed(Duration.zero);
    expect(sharer.shared, hasLength(1));
  });

  test('設定檔損壞時從空白開始', () async {
    File('${dir.path}/markers.json').writeAsStringSync('[{bad');
    final c = make();
    await c.init();
    expect(c.markers, isEmpty);
  });

  test('地圖顏色依敵我屬性', () {
    expect(markerColorHex('a-h-G'), '#F44336');
    expect(markerColorHex('a-f-G-U-C'), '#2196F3');
    expect(markerColorHex('b-m-p-s-m'), '#FF9800');
  });

  testWidgets('編輯對話框：改名稱、屬性與備註', (tester) async {
    MarkerEdit? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showMarkerEditor(
              context,
              title: 'New',
              name: 'M.1',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('marker-name')), 'Bridge');
    await tester.tap(find.byKey(const Key('marker-aff-neutral')));
    await tester.enterText(find.byKey(const Key('marker-remarks')), 'intact');
    await tester.tap(find.byKey(const Key('marker-save')));
    await tester.pumpAndSettle();
    expect(result?.name, 'Bridge');
    expect(result?.affiliation, MarkerAffiliationDto.neutral);
    expect(result?.remarks, 'intact');
  });
}
