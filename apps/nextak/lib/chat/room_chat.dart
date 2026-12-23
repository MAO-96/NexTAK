import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../src/rust/api/tak.dart'
    show ChatDto, ChatSignalDto, RoomMemberDto, RoomStatusDto;
import 'chat_extra.dart';
import 'chat_hub.dart' show newMessageId;

/// 自訂群組。成員包括自己。
class ChatGroup {
  const ChatGroup({
    required this.id,
    required this.name,
    required this.members,
  });

  final String id;
  final String name;
  final List<String> members;
}

/// 自己送出的訊息的狀態。
enum ChatSendState { pending, sent, failed }

/// 附件的上傳與下載（由房間控制器提供）。
abstract class RoomMedia {
  /// 加密並上傳；失敗時丟出 `RoomApiException`。
  Future<ChatMedia> upload(
    ChatMediaKind kind,
    Uint8List data, {
    Duration duration = Duration.zero,
  });

  /// 解密後的本機檔案；已下載過的直接回傳。
  Future<File> fetch(ChatMedia media);
}

/// 只有房間才有的聊天功能：群組、回覆、附件、表情、置頂、發言限制與斷線補送。
///
/// 一般 TAK Server 與 Mesh 沒有對應的格式，所以不在那些連線上提供。
class RoomChat {
  RoomChat({
    required this.status,
    required this.members,
    required this.transmit,
    required this.signal,
    required this.add,
    required this.changed,
    required this.clock,
  });

  final RoomStatusDto? Function() status;

  /// 其他成員（不含自己）。
  final List<RoomMemberDto> Function() members;
  final bool Function(ChatDto) transmit;
  final bool Function(ChatSignalDto) signal;

  /// 把自己送出的訊息放進聊天紀錄。
  final void Function(ChatDto) add;
  final void Function() changed;
  final DateTime Function() clock;

  RoomMedia? media;

  /// 可用的表情；其他內容忽略。
  static const emojis = ['👍', '👌', '❤️', '😂', '❗', '❓'];
  static const _pinKey = 'chat.pin';
  static const _policyKey = 'chat.policy';

  /// 送出後多久沒有回覆就重送。
  static const resendAfter = Duration(seconds: 10);

  final Map<String, ChatGroup> _groups = {};
  final Map<String, (ChatDto, int)> _pending = {};
  final Set<String> _failed = {};
  final Set<String> _sent = {};

  /// 訊息 id →（uid → 表情）。每人每則一個。
  final Map<String, Map<String, String>> _reactions = {};
  ChatQuote? _pin;
  int _pinAt = 0;
  bool _hostOnly = false;
  int _policyAt = 0;

  Map<String, ChatGroup> get groups => Map.unmodifiable(_groups);
  ChatQuote? get pinned => _pin;

  /// 公開聊天室只有開場者與主辦方能發言。由各 App 遵守，不是伺服器強制。
  bool get hostOnly => _hostOnly;

  /// 可以置頂與限制發言。
  bool get moderator => switch (status()) {
    final s? => s.host || s.organizer,
    null => false,
  };

  bool canPost(String? conversation) =>
      status() != null && (conversation != null || !_hostOnly || moderator);

  int get _now => clock().toUtc().millisecondsSinceEpoch;

  ChatSendState? stateOf(String id) => _failed.contains(id)
      ? ChatSendState.failed
      : _pending.containsKey(id)
      ? ChatSendState.pending
      : _sent.contains(id)
      ? ChatSendState.sent
      : null;

  /// 表情 → 人數。
  Map<String, int> reactionsOf(String id) {
    final out = <String, int>{};
    for (final e in (_reactions[id] ?? const <String, String>{}).values) {
      out[e] = (out[e] ?? 0) + 1;
    }
    return out;
  }

  String? myReaction(String id) => _reactions[id]?[status()?.uid];

  /// 建立群組；[others] 為其他成員的 uid。送出第一則訊息時其他人才會看到。
  ChatGroup? createGroup(String name, Iterable<String> others) {
    final me = status()?.uid;
    final n = name.trim();
    if (me == null || n.isEmpty || others.isEmpty) return null;
    final g = ChatGroup(id: newMessageId(), name: n, members: [me, ...others]);
    _groups[g.id] = g;
    changed();
    return g;
  }

  /// 送出訊息；附件訊息的 [text] 可以是空的。
  bool send(
    String text, {
    String? conversation,
    String? toCallsign,
    String? messageId,
    ChatExtra extra = const ChatExtra(),
  }) {
    final s = status();
    final body = text.trim();
    if (s == null || !canPost(conversation)) return false;
    if (body.isEmpty && extra.media == null) return false;
    final group = _groupOf(conversation);
    if (group == null && (conversation?.startsWith(groupPrefix) ?? false)) {
      return false;
    }
    final m = ChatDto(
      messageId: messageId ?? newMessageId(),
      senderUid: s.uid,
      senderCallsign: s.callsign,
      toUid: group == null ? conversation : null,
      toCallsign: group == null ? toCallsign : null,
      groupId: group?.id,
      groupName: group?.name,
      groupMembers: group?.members,
      text: body,
      timestampMs: _now,
      ext: extra.encode(),
    );
    if (!transmit(m)) return false;
    _pending[m.messageId] = (m, _now);
    add(m);
    changed();
    return true;
  }

  ChatGroup? _groupOf(String? conversation) =>
      conversation != null && conversation.startsWith(groupPrefix)
      ? _groups[conversation.substring(groupPrefix.length)]
      : null;

  /// 重送失敗的訊息。
  void retry(ChatDto m) {
    if (!_failed.remove(m.messageId)) return;
    transmit(m);
    _pending[m.messageId] = (m, _now);
    changed();
  }

  /// 連線中定期呼叫：沒有得到回覆的訊息以相同 id 重送，伺服器會去除重複。
  void resend() {
    final now = _now;
    for (final MapEntry(key: id, value: (m, at)) in _pending.entries.toList()) {
      if (now - at < resendAfter.inMilliseconds) continue;
      transmit(m);
      _pending[id] = (m, now);
    }
  }

  void onSent(String id, {required bool ok}) {
    if (_pending.remove(id) == null) return;
    (ok ? _sent : _failed).add(id);
  }

  /// 收到訊息：記下群組，之後才能回覆。
  void onMessage(ChatDto m) {
    if ((m.groupId, m.groupMembers) case (final id?, final members?)) {
      final me = status()?.uid;
      if (me == null || !members.contains(me)) return;
      _groups.putIfAbsent(
        id,
        () => ChatGroup(id: id, name: m.groupName ?? id, members: members),
      );
    }
  }

  /// 對訊息加上表情；再按同一個取消。
  void react(ChatDto m, String emoji) {
    final me = status()?.uid;
    if (me == null || !emojis.contains(emoji)) return;
    final next = myReaction(m.messageId) == emoji ? '' : emoji;
    final conversation = conversationFor(m, me);
    final group = _groupOf(conversation);
    _signal(
      {
        'react': {'id': m.messageId, 'emoji': next},
      },
      toUid: group == null ? conversation : null,
      group: group,
    );
    _setReaction(m.messageId, me, next);
    changed();
  }

  void _setReaction(String id, String uid, String emoji) {
    final r = _reactions.putIfAbsent(id, () => {});
    if (emoji.isEmpty) {
      r.remove(uid);
    } else {
      r[uid] = emoji;
    }
  }

  /// 置頂公開聊天室的訊息；null 取消。
  void pin(ChatDto? m) {
    if (!moderator) return;
    _pin = m == null
        ? null
        : ChatQuote(id: m.messageId, name: m.senderCallsign, text: m.text);
    _pinAt = _now;
    _announcePin();
    changed();
  }

  void setHostOnly(bool on) {
    if (!moderator) return;
    _hostOnly = on;
    _policyAt = _now;
    _announcePolicy();
    changed();
  }

  void _announcePin() => _signal({
    'pin': switch (_pin) {
      final p? => {
        'id': p.id,
        'name': p.name,
        'text': p.text.length > 200 ? p.text.substring(0, 200) : p.text,
      },
      null => null,
    },
  }, key: _pinKey);

  void _announcePolicy() => _signal({'hostOnly': _hostOnly}, key: _policyKey);

  /// 重新連上或剛成為開場者時重送目前狀態：伺服器只保留 24 小時，也不沿用前任的設定。
  void announce() {
    if (!moderator) return;
    if (_pinAt > 0) _announcePin();
    if (_policyAt > 0) _announcePolicy();
  }

  void _signal(
    Map<String, Object?> body, {
    String? key,
    String? toUid,
    ChatGroup? group,
  }) {
    final me = status()?.uid;
    if (me == null) return;
    signal(
      ChatSignalDto(
        id: newMessageId(),
        senderUid: me,
        toUid: toUid,
        groupId: group?.id,
        groupMembers: group?.members,
        key: key,
        json: jsonEncode(body),
        timestampMs: _now,
      ),
    );
  }

  /// 收到表情、置頂或發言限制。[trusted] 為伺服器認定的開場者或主辦方。
  void onSignal(ChatSignalDto s, {required bool trusted}) {
    final Object? j;
    try {
      j = jsonDecode(s.json);
    } on FormatException {
      return;
    }
    if (j is! Map<String, dynamic>) return;
    switch (s.key) {
      case null:
        if (j['react'] case {'id': final String id, 'emoji': final String emoji}
            when emoji.isEmpty || emojis.contains(emoji)) {
          _setReaction(id, s.senderUid, emoji);
        }
      case _pinKey when trusted && s.timestampMs >= _pinAt:
        _pinAt = s.timestampMs;
        _pin = _quote(j['pin']);
      case _policyKey when trusted && s.timestampMs >= _policyAt:
        _policyAt = s.timestampMs;
        _hostOnly = j['hostOnly'] == true;
    }
  }

  static ChatQuote? _quote(Object? j) => switch (j) {
    {
      'id': final String id,
      'name': final String name,
      'text': final String text,
    } =>
      ChatQuote(id: id, name: name, text: text),
    _ => null,
  };

  Map<String, Object?> toJson() => {
    'groups': [
      for (final g in _groups.values)
        {'id': g.id, 'name': g.name, 'members': g.members},
    ],
    'pending': [for (final (m, _) in _pending.values) chatToJson(m)],
    'failed': [..._failed],
    'reactions': _reactions,
    if (_pin case final p?) 'pin': {'id': p.id, 'name': p.name, 'text': p.text},
    'pinAt': _pinAt,
    'hostOnly': _hostOnly,
    'policyAt': _policyAt,
  };

  /// 讀回存檔；內容由本機寫入，格式不符時丟出 [TypeError]。
  void restore(Map<String, dynamic> j) {
    for (final g in j['groups'] as List) {
      final id = g['id'] as String;
      _groups[id] = ChatGroup(
        id: id,
        name: g['name'] as String,
        members: (g['members'] as List).cast<String>(),
      );
    }
    for (final p in j['pending'] as List) {
      // 時間設為 0：連上後立刻重送。
      if (chatFromJson(p) case final m?) _pending[m.messageId] = (m, 0);
    }
    _failed.addAll((j['failed'] as List).cast<String>());
    for (final e in (j['reactions'] as Map<String, dynamic>).entries) {
      _reactions[e.key] = (e.value as Map).cast<String, String>();
    }
    _pin = _quote(j['pin']);
    _pinAt = j['pinAt'] as int;
    _hostOnly = j['hostOnly'] as bool;
    _policyAt = j['policyAt'] as int;
  }
}
