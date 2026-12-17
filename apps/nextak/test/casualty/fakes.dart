import 'package:material_ui/material_ui.dart';
import 'package:nextak/casualty/casualty_controller.dart';
import 'package:nextak/chat/chat_hub.dart';

class FakeHub extends ChangeNotifier implements ChatHub {
  FakeHub({this.active = true, this.uid = 'ME'});

  @override
  bool active;

  @override
  final String? uid;

  final sent = <String>[];
  final List<ChatDto> _messages = [];

  void receive(String text, {String from = 'PEER', String callsign = 'BRAVO'}) {
    _messages.add(
      ChatDto(
        messageId: 'm${_messages.length}-$from-${text.hashCode}',
        senderUid: from,
        senderCallsign: callsign,
        text: text,
        timestampMs: 1767249000000 + _messages.length,
      ),
    );
    notifyListeners();
  }

  @override
  List<ChatDto> get messages => List.unmodifiable(_messages);

  @override
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  }) {
    if (!active) return false;
    sent.add(text);
    _messages.add(
      ChatDto(
        messageId: messageId ?? 'out${sent.length}',
        senderUid: uid!,
        senderCallsign: 'ME',
        text: text,
        timestampMs: 0,
      ),
    );
    return true;
  }

  @override
  List<ChatDto> conversation(ConversationId c) => messages;

  @override
  Map<String, String> get directPeers => const {};

  @override
  int unread(ConversationId c) => 0;

  @override
  int get unreadTotal => 0;

  @override
  void markRead(ConversationId c) {}

  @override
  ReceiptState? receiptOf(String messageId) => null;
}

/// 不載入 Rust 的假橋接：文字只帶序號與等級，解析用記住的內容。
class FakeCasualtyBridge implements CasualtyBridge {
  final _mists = <String, MistDto>{};
  final _nines = <String, NineLineDto>{};

  @override
  String mistText(MistDto mist) {
    final s =
        'MIST ${mist.seq}/${mist.total}${mist.update ? ' UPD' : ''} #${_mists.length}';
    _mists[s] = mist;
    return s;
  }

  @override
  List<String> mistCompact(MistDto mist) => ['${mistText(mist)}|C'];

  @override
  String nineLineText(NineLineDto n) {
    final s = '9L MEDEVAC ${n.update ? 'UPD ' : ''}#${_nines.length}';
    _nines[s] = n;
    return s;
  }

  @override
  String nineLineCompact(NineLineDto n) => '${nineLineText(n)}|C';

  @override
  String cancelText(MilTimeDto time) => '9L CANCEL ${time.minutes}';

  @override
  CasualtyReportDto? parse(String text) {
    final key = text.endsWith('|C') ? text.substring(0, text.length - 2) : text;
    if (_mists[key] case final m?) return CasualtyReportDto(mist: m);
    if (_nines[key] case final n?) return CasualtyReportDto(nineLine: n);
    return null;
  }

  @override
  MistDto mergeParts(MistDto a, MistDto b) => a;

  @override
  MilTimeDto time(int utcMs, int offsetMinutes) =>
      MilTimeDto(minutes: (utcMs ~/ 60000 + offsetMinutes) % 1440, zone: 'H');
}
