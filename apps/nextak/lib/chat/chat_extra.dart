import 'dart:convert';

import '../src/rust/api/tak.dart' show ChatDto;

/// 群組對話識別的前綴；其餘為對方 uid。
const groupPrefix = 'group:';

/// 這則訊息屬於哪個對話（從 [uid] 的角度）：null 為公開聊天室。
String? conversationFor(ChatDto m, String? uid) {
  if (m.groupId case final g?) return '$groupPrefix$g';
  if (m.toUid == null) return null;
  return m.senderUid == uid ? m.toUid : m.senderUid;
}

/// 引用的訊息。
class ChatQuote {
  const ChatQuote({required this.id, required this.name, required this.text});

  final String id;
  final String name;
  final String text;
}

/// 附件種類。
enum ChatMediaKind { photo, voice }

/// 房間伺服器上的加密附件；[key] 只存在訊息裡，伺服器拿不到。
class ChatMedia {
  const ChatMedia({
    required this.kind,
    required this.id,
    required this.key,
    this.duration = Duration.zero,
  });

  final ChatMediaKind kind;
  final String id;
  final String key;

  /// 語音長度。
  final Duration duration;
}

/// 訊息的延伸內容（[ChatDto.ext]）。內容來自其他人，格式不符的部分一律忽略。
class ChatExtra {
  const ChatExtra({this.quote, this.media, this.marker});

  final ChatQuote? quote;
  final ChatMedia? media;

  /// 本機產生的「新標記」提示的座標（緯度、經度）；不會送出，也不接受別人送來的。
  final (double, double)? marker;

  static const _maxQuote = 200;
  static final _id = RegExp(r'^[A-Za-z0-9_-]{22}$');
  static final _key = RegExp(r'^[A-Za-z0-9_-]{43}$');

  static ChatExtra parse(String? json) {
    if (json == null) return const ChatExtra();
    final Map<String, dynamic> j;
    try {
      if (jsonDecode(json) case final Map<String, dynamic> m) {
        j = m;
      } else {
        return const ChatExtra();
      }
    } on FormatException {
      return const ChatExtra();
    }
    ChatMedia? media(String field, ChatMediaKind kind) => switch (j[field]) {
      {'id': final String id, 'key': final String key}
          when _id.hasMatch(id) && _key.hasMatch(key) =>
        ChatMedia(
          kind: kind,
          id: id,
          key: key,
          duration: Duration(
            milliseconds: switch (j[field]) {
              {'ms': final int ms} => ms.clamp(0, 600000),
              _ => 0,
            },
          ),
        ),
      _ => null,
    };
    return ChatExtra(
      quote: switch (j['re']) {
        {
          'id': final String id,
          'name': final String name,
          'text': final String text,
        } =>
          ChatQuote(id: id, name: name, text: text),
        _ => null,
      },
      media:
          media('photo', ChatMediaKind.photo) ??
          media('voice', ChatMediaKind.voice),
      marker: switch (j['marker']) {
        [final num lat, final num lon] => (lat.toDouble(), lon.toDouble()),
        _ => null,
      },
    );
  }

  /// 沒有任何內容時為 null。
  String? encode() {
    final j = <String, Object?>{
      if (quote case final q?)
        're': {
          'id': q.id,
          'name': q.name,
          'text': q.text.length > _maxQuote
              ? q.text.substring(0, _maxQuote)
              : q.text,
        },
      if (media case final m?)
        m.kind.name: {
          'id': m.id,
          'key': m.key,
          if (m.kind == ChatMediaKind.voice) 'ms': m.duration.inMilliseconds,
        },
      if (marker case (final lat, final lon)) 'marker': [lat, lon],
    };
    return j.isEmpty ? null : jsonEncode(j);
  }
}

Map<String, Object?> chatToJson(ChatDto m) => {
  'id': m.messageId,
  'from': m.senderUid,
  'name': m.senderCallsign,
  'to': ?m.toUid,
  'toName': ?m.toCallsign,
  'group': ?m.groupId,
  'groupName': ?m.groupName,
  'groupMembers': ?m.groupMembers,
  'text': m.text,
  'at': m.timestampMs,
  'ext': ?m.ext,
};

ChatDto? chatFromJson(Object? j) => switch (j) {
  {
    'id': final String id,
    'from': final String from,
    'name': final String name,
    'text': final String text,
    'at': final int at,
  } =>
    ChatDto(
      messageId: id,
      senderUid: from,
      senderCallsign: name,
      toUid: j['to'] as String?,
      toCallsign: j['toName'] as String?,
      groupId: j['group'] as String?,
      groupName: j['groupName'] as String?,
      groupMembers: (j['groupMembers'] as List?)?.cast<String>(),
      text: text,
      timestampMs: at,
      ext: j['ext'] as String?,
    ),
  _ => null,
};
