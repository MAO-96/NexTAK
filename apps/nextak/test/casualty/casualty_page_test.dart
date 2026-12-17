import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/casualty/casualty_controller.dart';
import 'package:nextak/casualty/casualty_page.dart';
import 'package:nextak/l10n/app_localizations.dart';

import 'fakes.dart';

void main() {
  Future<(CasualtyController, FakeHub)> pump(WidgetTester tester) async {
    final tak = FakeHub();
    final c = CasualtyController(bridge: FakeCasualtyBridge(), tak: tak);
    await c.init();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: CasualtyPage(
          controller: c,
          position: (25.0, 121.5),
          myMgrs: '51R UH 1234 5678',
        ),
      ),
    );
    return (c, tak);
  }

  testWidgets('新增傷患：點選等級、搬運、傷勢、止血帶後送出', (tester) async {
    final (c, tak) = await pump(tester);
    await tester.tap(find.byKey(const Key('casualty-add')));
    await tester.pumpAndSettle();

    // 沒選等級不能送。
    await tester.tap(find.byKey(const Key('mist-send')));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose the evacuation category and litter/ambulatory first.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('mist-precedence-urgent')));
    await tester.tap(find.byKey(const Key('mist-transport-litter')));
    await tester.tap(find.byKey(const Key('mist-mech-BLAST')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('mist-add-injury')));
    await tester.tap(find.byKey(const Key('mist-add-injury')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('injury-region-THIGH')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('injury-kind-BLEED')));
    await tester.pump();
    // 大腿要選左右才可存。
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('injury-ok'))).onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('injury-side-left')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('injury-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Left Thigh：Bleeding'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('mist-remarks')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mist-treat-TQ')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tq-side-left')));
    await tester.tap(find.byKey(const Key('tq-region-THIGH')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tq-ok')));
    await tester.pumpAndSettle();

    final m = c.casualties.single.mist;
    expect(m.precedence, PrecedenceDto.urgent);
    expect(m.mechanisms, ['BLAST']);
    expect(m.injuries.single.site.side, SideDto.left);
    expect(m.treatments.single.code, 'TQ');
    expect(m.treatments.single.time, isNotNull);

    await tester.tap(find.byKey(const Key('mist-send')));
    await tester.pumpAndSettle();
    expect(tak.sent.single, startsWith('MIST 1/1'));
    expect(c.casualties.single.sentMs, isNotNull);
  });

  testWidgets('9-Line：人數自動計算，先送 1–5 行；收到的回報可開啟', (tester) async {
    final (c, tak) = await pump(tester);
    final a = await c.add();
    await c.save(
      a.id,
      const MistDto(
        seq: 0,
        total: 0,
        precedence: PrecedenceDto.priority,
        transport: TransportDto.ambulatory,
        mechanisms: [],
        injuries: [],
        vitals: VitalsDto(),
        treatments: [],
        remarks: '',
        update: false,
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('casualty-nineline')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('nineline-location')))
          .controller!
          .text,
      '51R UH 1234 5678',
    );
    expect(find.text('C Priority × 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nineline-equip-B')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('nineline-send-first')));
    await tester.pumpAndSettle();
    expect(tak.sent.single, startsWith('9L MEDEVAC'));
    expect(c.request?.equipment, 'B');

    // 收到別人的 MIST。
    await tester.pageBack();
    await tester.pumpAndSettle();
    final other = c.bridge.mistText(
      const MistDto(
        seq: 1,
        total: 1,
        precedence: PrecedenceDto.urgent,
        transport: TransportDto.litter,
        mechanisms: ['GSW'],
        injuries: [],
        vitals: VitalsDto(avpu: AvpuDto.voice),
        treatments: [],
        remarks: 'ok',
        update: false,
      ),
    );
    tak.receive(other);
    await tester.pump();
    await tester.tap(find.byKey(const Key('casualty-tab-received')));
    await tester.pumpAndSettle();
    expect(find.textContaining('From BRAVO'), findsOneWidget);
    await tester.tap(find.textContaining('From BRAVO'));
    await tester.pumpAndSettle();
    expect(find.text('Gunshot'), findsOneWidget);
    expect(find.textContaining('Voice'), findsOneWidget);
    expect(find.byKey(const Key('received-raw')), findsOneWidget);
  });
}
