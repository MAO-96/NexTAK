import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/chat/chat_hub.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/rollcall/roll_call.dart';
import 'package:nextak/rollcall/roll_call_page.dart';

class FakeChat extends ChangeNotifier implements ChatHub {
  final List<ChatDto> _messages = [];
  bool online = true;
  int _seq = 0;

  @override
  String? get uid => 'ME';

  @override
  bool get active => online;

  @override
  List<ChatDto> get messages => List.unmodifiable(_messages);

  @override
  List<ChatDto> conversation(ConversationId c) => messages;

  @override
  Map<String, String> get directPeers => {'B': 'BRAVO', 'C': 'CHARLIE'};

  @override
  int unread(ConversationId c) => 0;

  @override
  int get unreadTotal => 0;

  @override
  void markRead(ConversationId c) {}

  @override
  ReceiptState? receiptOf(String messageId) => null;

  void receive(String from, String callsign, String text, {int? at}) {
    _messages.add(
      ChatDto(
        messageId: 'm${_seq++}',
        senderUid: from,
        senderCallsign: callsign,
        text: text,
        timestampMs: at ?? _seq * 1000,
      ),
    );
    notifyListeners();
  }

  @override
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  }) {
    if (!online) return false;
    receive('ME', 'ALPHA', text);
    return true;
  }
}

void main() {
  test('文字格式與解析', () {
    expect(rollCallRequestText('abc123'), startsWith('ROLL CALL [rc:abc123]'));
    expect(
      rollCallReplyText('abc123', RollCallStatus.hurt),
      '[rc:abc123] HURT',
    );
    expect(
      parseRollCallStatus('[rc:abc123] need support'),
      RollCallStatus.needSupport,
    );
    expect(parseRollCallStatus('ok'), RollCallStatus.ok);
    expect(parseRollCallStatus('hello'), isNull);
    expect(parseRollCallStatus('ok guys, holding position'), isNull);
    expect(parseRollCallStatus('OK!'), RollCallStatus.ok);
    expect(newRollCallId(Random(1)), hasLength(6));
  });

  test('整理最近一次點名：有標記的回覆、ATAK 手打 OK、舊點名的回覆不算', () {
    final chat = FakeChat();
    chat.receive('B', 'BRAVO', rollCallRequestText('old111'), at: 1000);
    chat.receive('C', 'CHARLIE', '[rc:old111] HURT', at: 2000);
    final id = startRollCall(chat, random: Random(2))!;
    final start = chat.messages.last.timestampMs;
    chat.receive('B', 'BRAVO', '[rc:$id] OK', at: start + 1000);
    chat.receive('C', 'CHARLIE', '[rc:old111] HURT', at: start + 2000);
    chat.receive('D', 'DELTA', 'ok', at: start + 3000);
    chat.receive(
      'E',
      'ECHO',
      'ok',
      at: start + rollCallUntaggedWindow.inMilliseconds + 1,
    );
    // 有標記的回覆不受時鐘影響；之後的一般聊天不覆蓋。
    chat.receive('F', 'FOXTROT', '[rc:$id] HURT', at: start - 20000);
    chat.receive('F', 'FOXTROT', 'ok', at: start + 4000);
    // 發起者自己說 ok 不算。
    chat.receive('ME', 'ALPHA', 'ok', at: start + 5000);
    final rc = currentRollCall(chat.messages)!;
    expect(rc.id, id);
    expect(rc.replies['F']!.status, RollCallStatus.hurt);
    expect(rc.isMine('ME'), isTrue);
    expect(rc.replies.keys.toSet(), {'B', 'D', 'F'});
    expect(rc.replies['B']!.status, RollCallStatus.ok);
  });

  testWidgets('點名頁：回覆隊友的點名、名單顯示狀態', (tester) async {
    final chat = FakeChat();
    chat.receive('B', 'BRAVO', rollCallRequestText('zzz999'));
    chat.receive('C', 'CHARLIE', '[rc:zzz999] NEED SUPPORT');
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: RollCallPage(chat: chat),
      ),
    );
    expect(find.text('1 of 2 replied'), findsOneWidget);
    expect(find.text('Need support'), findsWidgets);
    await tester.tap(find.byKey(const Key('roll-call-reply-ok')));
    await tester.pump();
    expect(chat.messages.last.text, '[rc:zzz999] OK');
    chat.online = false;
    chat.notifyListeners();
    await tester.pump();
    expect(find.text('Connect to a TAK Server or radio first'), findsOneWidget);
  });
}
