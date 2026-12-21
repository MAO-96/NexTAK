import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/status/quick_status.dart';
import 'package:nextak/status/quick_status_sheet.dart';

import '../rollcall/roll_call_test.dart' show FakeChat;

void main() {
  test('文字格式與解析：只認「STATUS 關鍵字」', () {
    expect(quickStatusText(QuickStatus.needSupport), 'STATUS NEED SUPPORT');
    expect(parseQuickStatus('status moving'), QuickStatus.moving);
    expect(parseQuickStatus('STATUS: RTB!'), QuickStatus.rtb);
    expect(parseQuickStatus('MOVING'), isNull);
    expect(parseQuickStatus('status moving north now'), isNull);
    expect(parseQuickStatus('[rc:abc] OK'), isNull);
  });

  test('每人最新狀態：只看所有聊天室、太舊的不算', () {
    final chat = FakeChat();
    const hour = 3600 * 1000;
    final now = 10 * hour;
    chat.receive('B', 'BRAVO', 'STATUS MOVING', at: now - 3 * hour);
    chat.receive('C', 'CHARLIE', 'STATUS HOLDING', at: now - hour);
    chat.receive('C', 'CHARLIE', 'STATUS CONTACT', at: now - 1000);
    chat.receive('D', 'DELTA', 'hello', at: now - 1000);
    final s = latestStatuses(chat.messages, nowMs: now);
    expect(s.keys.toSet(), {'C'});
    expect(s['C']!.status, QuickStatus.contact);
  });

  testWidgets('一鍵送出狀態並關閉面板', (tester) async {
    final chat = FakeChat();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => QuickStatusSheet.show(context, chat),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('qs-holding')));
    await tester.pumpAndSettle();
    expect(chat.messages.last.text, 'STATUS HOLDING');
    expect(find.byKey(const Key('qs-holding')), findsNothing);
    expect(find.text('Sent: Holding'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });
}
