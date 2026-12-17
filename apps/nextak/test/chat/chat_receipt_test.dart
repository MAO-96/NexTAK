import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/chat/chat_hub.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/tak/chat_page.dart';

/// 只有聊天紀錄的來源：記錄送出的回條。
class LogHub extends ChangeNotifier with ChatLog implements ChatHub {
  final receipts = <(String, bool)>[];

  @override
  String? get uid => 'ME';

  @override
  bool get active => true;

  @override
  Map<String, String> get contactPeers => const {};

  bool online = true;

  @override
  bool sendReceipt(ChatDto original, {required bool read}) {
    if (!online) return false;
    receipts.add((original.messageId, read));
    return true;
  }

  @override
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  }) {
    addMessage(
      ChatDto(
        messageId: messageId ?? newMessageId(),
        senderUid: 'ME',
        senderCallsign: 'ALPHA',
        toUid: toUid,
        toCallsign: toCallsign,
        text: text,
        timestampMs: 0,
      ),
      incoming: false,
    );
    notifyListeners();
    return true;
  }
}

ChatDto dm(String id, {String from = 'PEER', String? to = 'ME'}) => ChatDto(
  messageId: id,
  senderUid: from,
  senderCallsign: 'BRAVO',
  toUid: to,
  toCallsign: to == null ? null : 'ALPHA',
  text: id,
  timestampMs: 1,
);

void main() {
  test('合併來源：回條取最強的狀態', () {
    final a = LogHub();
    final b = LogHub();
    final all = CombinedChat([a, b]);
    all.sendChat('hi', toUid: 'PEER', toCallsign: 'BRAVO', messageId: 'x');
    expect(a.applyReceipt('x', ReceiptState.delivered), isTrue);
    expect(all.receiptOf('x'), ReceiptState.delivered);
    expect(b.applyReceipt('x', ReceiptState.read), isTrue);
    expect(all.receiptOf('x'), ReceiptState.read);
  });

  test('沒送出的已讀回條之後再試；回條必須來自收件人', () {
    final h = LogHub()..online = false;
    h.addMessage(dm('in1'), incoming: true);
    h.markRead('PEER');
    expect(h.receipts, isEmpty);
    h.online = true;
    h.markRead('PEER');
    h.markRead('PEER');
    expect(h.receipts, [('in1', true)]);

    h.sendChat('out', toUid: 'PEER', toCallsign: 'BRAVO', messageId: 'o');
    expect(h.applyReceipt('o', ReceiptState.read, from: 'EVIL'), isFalse);
    expect(h.receiptOf('o'), isNull);
    expect(h.applyReceipt('o', ReceiptState.delivered, from: 'BRAVO'), isTrue);
    expect(h.applyReceipt('o', ReceiptState.read, from: 'PEER'), isTrue);
    expect(h.receiptOf('o'), ReceiptState.read);
  });

  test('別人私訊給第三人的訊息不回條', () {
    final h = LogHub();
    h.addMessage(dm('o1', to: 'OTHER'), incoming: true);
    h.markRead('PEER');
    expect(h.receipts, isEmpty);
  });

  testWidgets('對話頁：開啟時回已讀；自己私訊顯示送達與已讀', (tester) async {
    final h = LogHub();
    h.addMessage(dm('in1'), incoming: true);
    expect(h.receipts, [('in1', false)]);
    h.sendChat('out', toUid: 'PEER', toCallsign: 'BRAVO', messageId: 'out1');

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: ConversationPage(
          controller: h,
          conversation: 'PEER',
          title: 'BRAVO',
        ),
      ),
    );
    await tester.pump();
    expect(h.receipts, [('in1', false), ('in1', true)]);
    expect(find.byKey(const Key('chat-receipt-delivered')), findsNothing);

    h.applyReceipt('out1', ReceiptState.delivered);
    h.notifyListeners();
    await tester.pump();
    expect(find.byKey(const Key('chat-receipt-delivered')), findsOneWidget);

    h.applyReceipt('out1', ReceiptState.read);
    h.notifyListeners();
    await tester.pump();
    expect(find.byKey(const Key('chat-receipt-read')), findsOneWidget);
    expect(
      tester
          .widget<Icon>(find.byKey(const Key('chat-receipt-read')))
          .semanticLabel,
      'Read',
    );

    // App 在背景時收到的新私訊不算已讀。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    h.addMessage(dm('in2'), incoming: true);
    h.notifyListeners();
    await tester.pump();
    expect(h.receipts.last, ('in2', false));
    expect(h.unread('PEER'), 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(h.receipts.last, ('in2', true));
    expect(h.unread('PEER'), 0);
  });
}
