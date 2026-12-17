import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/exercise/exercise_controller.dart';
import 'package:nextak/exercise/exercise_page.dart';
import 'package:nextak/l10n/app_localizations.dart';

import 'exercise_controller_test.dart' show FakeCrypto, FakeExerciseLink;

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

Widget _qr(String data) => Text('QR:$data');

void main() {
  testWidgets('建立演練、掃描救援、自己倒地後蓋上倒地畫面', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final link = FakeExerciseLink();
    final c = ExerciseController(
      identity: () async => 'ME',
      crypto: FakeCrypto(),
      links: [link],
    );
    await c.init();
    String? nextScan;
    await tester.pumpWidget(
      _app(
        ExercisePage(
          controller: c,
          names: () => {'BOB': 'Bob'},
          scanner: (_) async => nextScan,
          qrView: _qr,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('exercise-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('exercise-name')), 'Night');
    await tester.tap(find.byKey(const Key('exercise-create-ok')));
    await tester.pumpAndSettle();
    expect(c.isReferee, isTrue);
    expect(find.text('You are the referee'), findsOneWidget);
    expect(find.textContaining('QR:nextak://exercise?'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget, reason: '裁判看得到已知隊友');

    nextScan = 'nextak-revive:${c.config!.id}:BOB:abcd';
    await tester.tap(find.byKey(const Key('exercise-scan-revive')));
    await tester.pumpAndSettle();
    expect(find.text('Revive started: 30 s'), findsOneWidget);
    expect(link.sent.last.action, ExerciseActionDto.revive);

    await tester.tap(find.byKey(const Key('exercise-mark-downed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exercise-confirm')));
    await tester.pumpAndSettle();
    expect(c.state, CasualtyStateDto.downed);

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: DownedOverlay(controller: c, qrView: _qr),
        ),
      ),
    );
    expect(find.text('You are down'), findsOneWidget);
    expect(find.textContaining('QR:nextak-revive:'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
