import 'dart:math';

import 'package:flutter/foundation.dart';

import '../src/rust/api/tak.dart' show ChatDto;

export '../src/rust/api/tak.dart' show ChatDto;

/// 私訊或公開聊天室的識別：null 表示 All Chat Rooms。
typedef ConversationId = String?;

/// 自己送出的私訊目前收到的回條（ROADMAP 1.23）。已讀包含已送達。
enum ReceiptState { delivered, read }

/// 回條的 CoT 類型 → 狀態；不認得時為 null。
ReceiptState? receiptStateOfCotType(String? cotType) => switch (cotType) {
  'b-t-f-d' => ReceiptState.delivered,
  'b-t-f-r' => ReceiptState.read,
  _ => null,
};

/// 聊天來源（TAK Server、Meshtastic，或兩者合併）。聊天頁只依賴這個介面。
abstract class ChatHub implements Listenable {
  /// 自己的 uid；尚未設定時為 null。
  String? get uid;

  /// 可以送出聊天。
  bool get active;
  List<ChatDto> get messages;
  List<ChatDto> conversation(ConversationId c);

  /// 可私訊的對象與有私訊往來的對象：uid → 呼號。
  Map<String, String> get directPeers;
  int unread(ConversationId c);
  int get unreadTotal;

  /// 把對話標為已讀，並對其中收到的私訊回已讀回條。
  void markRead(ConversationId c);

  /// 自己送出的私訊收到的回條；沒有或不是自己的私訊時為 null。
  ReceiptState? receiptOf(String messageId);

  /// 送出聊天；回傳 false 表示沒有可用的連線。`messageId` 由呼叫端指定時，
  /// 經多個來源送出的同一則訊息只顯示一次。
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  });
}

/// 新的訊息 id（UUID v4）。
String newMessageId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// 聊天紀錄：去重、對話分組、未讀數。由 TAK 與 Mesh 控制器共用。
mixin ChatLog on ChangeNotifier {
  final List<ChatDto> _messages = [];
  final Set<String> _messageIds = {};
  final Map<ConversationId, int> _unread = {};
  final Map<String, ReceiptState> _receipts = {};
  final Set<String> _readAcked = {};

  String? get uid;

  /// 經這個來源對收到的私訊 `original` 回送達（`read` 為 false）或已讀回條。
  /// 回傳 false 表示沒送出也沒排隊（例如尚未連線），之後會再試已讀回條。
  bool sendReceipt(ChatDto original, {required bool read});

  /// 收到新的（不是自己送出、不是重複的）訊息時呼叫，例如背景系統通知（ROADMAP 1.17）。
  void Function(ChatDto m)? onIncomingMessage;

  /// 地圖上可私訊的單位：uid → 呼號。
  Map<String, String> get contactPeers;

  List<ChatDto> get messages => List.unmodifiable(_messages);
  int get unreadTotal => _unread.values.fold(0, (a, b) => a + b);
  int unread(ConversationId c) => _unread[c] ?? 0;

  /// 這則訊息屬於哪個對話（從自己的角度）。
  ConversationId conversationOf(ChatDto m) {
    if (m.toUid == null) return null;
    return m.senderUid == uid ? m.toUid : m.senderUid;
  }

  List<ChatDto> conversation(ConversationId c) =>
      _messages.where((m) => conversationOf(m) == c).toList(growable: false);

  Map<String, String> get directPeers {
    final peers = Map<String, String>.of(contactPeers);
    for (final m in _messages) {
      final c = conversationOf(m);
      if (c == null) continue;
      peers[c] ??= m.senderUid == uid ? (m.toCallsign ?? c) : m.senderCallsign;
    }
    return peers;
  }

  /// 這則訊息是別人私訊給自己的。
  bool _isDirectToMe(ChatDto m) =>
      m.toUid != null && uid != null && m.toUid == uid && m.senderUid != uid;

  void markRead(ConversationId c) {
    if (c != null) {
      for (final m in _messages) {
        if (m.senderUid == c &&
            _isDirectToMe(m) &&
            !_readAcked.contains(m.messageId) &&
            sendReceipt(m, read: true)) {
          _readAcked.add(m.messageId);
        }
      }
    }
    if (_unread.remove(c) != null) notifyListeners();
  }

  ReceiptState? receiptOf(String messageId) => _receipts[messageId];

  /// 收到對方的回條。只記錄自己送出的私訊；已讀不會被之後的送達蓋掉。
  /// `from` 為回條發送者的 uid 或呼號：有帶時必須是原訊息的收件人
  /// （或沿用原訊息欄位而帶自己的 uid），否則不接受。
  /// 有變更時回傳 true（不會呼叫 notifyListeners）。
  bool applyReceipt(String messageId, ReceiptState state, {String? from}) {
    if (!_messageIds.contains(messageId)) return false;
    final m = _messages.firstWhere((x) => x.messageId == messageId);
    if (m.senderUid != uid || m.toUid == null) return false;
    if (from != null &&
        from.isNotEmpty &&
        from != m.toUid &&
        from != m.toCallsign &&
        from != uid) {
      return false;
    }
    final old = _receipts[messageId];
    if (old == ReceiptState.read || old == state) return false;
    _receipts[messageId] = state;
    return true;
  }

  /// 清除所有聊天紀錄（換到房間的另一個陣營、離開房間）。不會呼叫 notifyListeners。
  void clearMessages() {
    _messages.clear();
    _messageIds.clear();
    _unread.clear();
    _receipts.clear();
    _readAcked.clear();
  }

  /// 加入一則訊息；已存在（同 id）時回傳 false。不會呼叫 notifyListeners。
  /// 收到別人私訊給自己的新訊息時回送達回條。
  bool addMessage(ChatDto m, {required bool incoming}) {
    if (!_messageIds.add(m.messageId)) return false;
    _messages.add(m);
    _messages.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    if (incoming) {
      final c = conversationOf(m);
      _unread[c] = (_unread[c] ?? 0) + 1;
      if (_isDirectToMe(m)) sendReceipt(m, read: false);
      onIncomingMessage?.call(m);
    }
    return true;
  }
}

/// 合併多個聊天來源：訊息依 id 去重，送出時經所有可用的來源送出同一則訊息。
class CombinedChat extends ChangeNotifier implements ChatHub {
  CombinedChat(this.hubs) {
    for (final h in hubs) {
      h.addListener(notifyListeners);
    }
  }

  final List<ChatHub> hubs;

  @override
  void dispose() {
    for (final h in hubs) {
      h.removeListener(notifyListeners);
    }
    super.dispose();
  }

  @override
  String? get uid {
    for (final h in hubs) {
      if (h.uid != null) return h.uid;
    }
    return null;
  }

  @override
  bool get active => hubs.any((h) => h.active);

  @override
  List<ChatDto> get messages {
    final seen = <String>{};
    final all = [
      for (final h in hubs)
        for (final m in h.messages)
          if (seen.add(m.messageId)) m,
    ]..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return all;
  }

  ConversationId _conversationOf(ChatDto m) {
    if (m.toUid == null) return null;
    return m.senderUid == uid ? m.toUid : m.senderUid;
  }

  @override
  List<ChatDto> conversation(ConversationId c) =>
      messages.where((m) => _conversationOf(m) == c).toList(growable: false);

  @override
  Map<String, String> get directPeers => {
    for (final h in hubs) ...h.directPeers,
  };

  @override
  int unread(ConversationId c) => hubs.fold(0, (a, h) => a + h.unread(c));

  @override
  int get unreadTotal => hubs.fold(0, (a, h) => a + h.unreadTotal);

  @override
  void markRead(ConversationId c) {
    for (final h in hubs) {
      h.markRead(c);
    }
  }

  @override
  ReceiptState? receiptOf(String messageId) {
    ReceiptState? best;
    for (final h in hubs) {
      final r = h.receiptOf(messageId);
      if (r == ReceiptState.read) return r;
      best ??= r;
    }
    return best;
  }

  @override
  bool sendChat(
    String text, {
    String? toUid,
    String? toCallsign,
    String? messageId,
  }) {
    final id = messageId ?? newMessageId();
    var ok = false;
    for (final h in hubs.where((h) => h.active)) {
      ok =
          h.sendChat(
            text,
            toUid: toUid,
            toCallsign: toCallsign,
            messageId: id,
          ) ||
          ok;
    }
    return ok;
  }
}
