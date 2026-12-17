import 'dart:math';

import 'package:flutter/foundation.dart';

import '../src/rust/api/tak.dart' show ChatDto;

export '../src/rust/api/tak.dart' show ChatDto;

/// 私訊或公開聊天室的識別：null 表示 All Chat Rooms。
typedef ConversationId = String?;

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
  void markRead(ConversationId c);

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

  String? get uid;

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

  void markRead(ConversationId c) {
    if (_unread.remove(c) != null) notifyListeners();
  }

  /// 加入一則訊息；已存在（同 id）時回傳 false。不會呼叫 notifyListeners。
  bool addMessage(ChatDto m, {required bool incoming}) {
    if (!_messageIds.add(m.messageId)) return false;
    _messages.add(m);
    _messages.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    if (incoming) {
      final c = conversationOf(m);
      _unread[c] = (_unread[c] ?? 0) + 1;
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
