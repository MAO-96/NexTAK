import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/main.dart';
import 'package:nextak/map/coords.dart';
import 'package:nextak/search/search.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

class _Coords implements CoordBridge {
  @override
  String? format(double lat, double lon, CoordFormatDto f) => '$lat,$lon';

  @override
  (double, double)? parse(String text) {
    final p = text.split(',');
    if (p.length != 2) return null;
    final lat = double.tryParse(p[0]);
    final lon = double.tryParse(p[1]);
    return lat == null || lon == null ? null : (lat, lon);
  }
}

const _items = [
  SearchItem(SearchKind.contact, 'u1', 'ALPHA-1', 25.05, 121.5),
  SearchItem(SearchKind.marker, 'm1', 'OP North', 25.10, 121.5),
  SearchItem(SearchKind.marker, 'm2', 'Water point', 25.01, 121.5),
  SearchItem(
    SearchKind.route,
    'r1',
    'Patrol loop',
    25.0,
    121.6,
    detail: 'ALPHA-1',
  ),
];

void main() {
  test('開頭符合排前面，再依距離；也比對補充文字', () {
    final hits = searchItems('al', _items, from: (25.0, 121.5));
    expect(hits.map((h) => h.id), ['u1', 'r1']);
    final p = searchItems('n', _items, from: (25.0, 121.5));
    // 「Water point」「OP North」都只是包含 n → 同級依距離。
    expect(p.map((h) => h.id), ['m2', 'm1']);
  });

  test('同種類同 id 只列一次', () {
    final hits = searchItems('', [
      ..._items,
      const SearchItem(SearchKind.route, 'r1', 'Patrol loop (copy)', 0, 0),
    ]);
    expect(hits.where((h) => h.id == 'r1'), hasLength(1));
    expect(hits.firstWhere((h) => h.id == 'r1').title, 'Patrol loop');
  });

  test('空字串列出全部，由近到遠', () {
    final hits = searchItems('', _items, from: (25.0, 121.5));
    expect(hits.first.id, 'm2');
    expect(hits, hasLength(4));
  });

  test('可解析的座標排第一筆', () {
    final hits = searchItems('25.2,121.3', _items, coords: _Coords());
    expect(hits.first.kind, SearchKind.coordinate);
    expect(hits.first.lat, 25.2);
  });

  testWidgets('搜尋頁：輸入後點結果回傳', (tester) async {
    SearchHit? got;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              got = await Navigator.of(context).push<SearchHit>(
                MaterialPageRoute(
                  builder: (_) => SearchPage(
                    items: _items,
                    coords: _Coords(),
                    from: (25.0, 121.5),
                  ),
                ),
              );
            },
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-hit-marker-m2')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('search-input')), 'north');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-hit-marker-m2')), findsNothing);
    await tester.tap(find.byKey(const Key('search-hit-marker-m1')));
    await tester.pumpAndSettle();
    expect(got?.id, 'm1');

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-input')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-empty')), findsOneWidget);
  });

  testWidgets('「更多」裡的搜尋開啟搜尋頁', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(NexTakApp(core: FakeCore(), maps: fakeMaps()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-input')), findsOneWidget);
  });
}
