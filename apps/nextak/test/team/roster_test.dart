import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/team/roster_page.dart';
import 'package:nextak/ui/unit_age.dart';

const _now = 1800000000000;

TakUnit unit(
  String uid,
  String cs,
  double lat, {
  bool contact = true,
  int ageMin = 0,
  bool stale = false,
  String? team,
}) => TakUnit(
  uid: uid,
  callsign: cs,
  lat: lat,
  lon: 121.5,
  isContact: contact,
  cotType: contact ? 'a-f-G-U-C' : 'b-m-p-s-m',
  receivedMs: _now - ageMin * 60000,
  staleMs: stale ? _now - 1 : _now + 600000,
  team: team,
);

void main() {
  test('只列隊友，由近到遠，過期的排最後', () {
    final rows = buildRoster(
      [
        unit('a', 'FAR', 25.2),
        unit('b', 'NEAR', 25.01),
        unit('c', 'OLD', 25.0, stale: true),
        unit('m', 'MARKER', 25.0, contact: false),
      ],
      nowMs: _now,
      from: (25.0, 121.5),
    );
    expect(rows.map((r) => r.unit.uid), ['b', 'a', 'c']);
    expect(rows.last.freshness, UnitFreshness.stale);
    expect(rows.first.distanceM, closeTo(1112, 5));
  });

  test('沒有定位時依呼號排序', () {
    final rows = buildRoster([
      unit('a', 'charlie', 25),
      unit('b', 'Alpha', 26),
    ], nowMs: _now);
    expect(rows.map((r) => r.unit.callsign), ['Alpha', 'charlie']);
    expect(rows.first.distanceM, isNull);
  });

  testWidgets('名單顯示隊友並回傳點選的 uid；空名單有說明', (tester) async {
    final units = <TakUnit>[
      unit('b', 'BRAVO', 25.01, team: 'Red'),
      unit('a', 'ALPHA', 25.2),
    ];
    final notifier = ChangeNotifier();
    String? got;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              got = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => RosterPage(
                    listenable: notifier,
                    units: () => units,
                    from: () => (25.0, 121.5),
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
    expect(find.text('2 teammates'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('roster-b'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('roster-a'))).dy),
    );
    await tester.tap(find.byKey(const Key('roster-a')));
    await tester.pumpAndSettle();
    expect(got, 'a');

    units.clear();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('roster-empty')), findsOneWidget);
  });
}
