import 'dart:math';

import '../chat/chat_hub.dart';

/// 點名與狀態回報（ROADMAP 1.20）：經「所有聊天室」送出可讀的文字，ATAK 使用者也看得到、
/// 也能直接回「OK」。NexTAK 從聊天紀錄整理出目前的點名與每個人的回覆。
///
/// 發起：`ROLL CALL [rc:7f3a] Reply OK / NEED SUPPORT / HURT`
/// 回覆：`[rc:7f3a] OK`（或 NEED SUPPORT、HURT）
enum RollCallStatus { ok, needSupport, hurt }

const _requestPrefix = 'ROLL CALL';
final _tag = RegExp(r'\[rc:([0-9a-z]{4,12})\]');

/// 回覆文字對應的狀態（不分大小寫）。整則訊息去掉標記與標點後必須正好是關鍵字，
/// 一般聊天（例如「ok guys, holding」）不算回覆。
RollCallStatus? parseRollCallStatus(String text) {
  final t = text
      .replaceAll(_tag, '')
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return switch (t) {
    'OK' || 'OKAY' => RollCallStatus.ok,
    'NEED SUPPORT' || 'SUPPORT' => RollCallStatus.needSupport,
    'HURT' || 'INJURED' => RollCallStatus.hurt,
    _ => null,
  };
}

/// 時鐘誤差容許：對方裝置時間比發起者慢一點時，無標記的回覆仍算數。
const rollCallClockSkew = Duration(minutes: 2);

String rollCallStatusText(RollCallStatus s) => switch (s) {
  RollCallStatus.ok => 'OK',
  RollCallStatus.needSupport => 'NEED SUPPORT',
  RollCallStatus.hurt => 'HURT',
};

String newRollCallId([Random? r]) {
  final rnd = r ?? Random.secure();
  return List.generate(
    6,
    (_) => '0123456789abcdefghijklmnopqrstuvwxyz'[rnd.nextInt(36)],
  ).join();
}

String rollCallRequestText(String id) =>
    '$_requestPrefix [rc:$id] Reply OK / NEED SUPPORT / HURT';

String rollCallReplyText(String id, RollCallStatus s) =>
    '[rc:$id] ${rollCallStatusText(s)}';

/// 一個人的回覆。
class RollCallReply {
  const RollCallReply({
    required this.uid,
    required this.callsign,
    required this.status,
    required this.timestampMs,
  });

  final String uid;
  final String callsign;
  final RollCallStatus status;
  final int timestampMs;
}

/// 目前（最近一次）的點名。
class RollCall {
  const RollCall({
    required this.id,
    required this.callerUid,
    required this.callerCallsign,
    required this.timestampMs,
    required this.replies,
  });

  final String id;
  final String callerUid;
  final String callerCallsign;
  final int timestampMs;

  /// uid → 最新的回覆。
  final Map<String, RollCallReply> replies;

  bool isMine(String? selfUid) => selfUid != null && callerUid == selfUid;
}

/// 沒有標記的回覆（例如 ATAK 使用者手打「OK」）在點名後這段時間內才算數。
const rollCallUntaggedWindow = Duration(minutes: 30);

/// 從聊天紀錄（依時間排序）找出最近一次點名與回覆。只看「所有聊天室」的訊息。
RollCall? currentRollCall(List<ChatDto> messages) {
  ChatDto? req;
  String? id;
  for (final m in messages.reversed) {
    if (m.toUid != null) continue;
    final text = m.text.trimLeft();
    if (!text.toUpperCase().startsWith(_requestPrefix)) continue;
    final tag = _tag.firstMatch(text);
    if (tag == null) continue;
    req = m;
    id = tag.group(1);
    break;
  }
  if (req == null || id == null) return null;
  final replies = <String, RollCallReply>{};
  final tagged = <String>{};
  final start = req.timestampMs;
  for (final m in messages) {
    if (m.toUid != null || m.messageId == req.messageId) continue;
    // 發起者自己的訊息不算回覆。
    if (m.senderUid == req.senderUid) continue;
    final tag = _tag.firstMatch(m.text)?.group(1);
    if (tag != null && tag != id) continue;
    if (tag == null) {
      // 無標記的回覆只在點名後的時間窗內算數，且不覆蓋有標記的回覆。
      final dt = m.timestampMs - start;
      if (dt < -rollCallClockSkew.inMilliseconds ||
          dt > rollCallUntaggedWindow.inMilliseconds ||
          tagged.contains(m.senderUid)) {
        continue;
      }
    }
    // 有標記的回覆不看時間（對方時鐘可能比發起者慢）。
    final s = parseRollCallStatus(m.text);
    if (s == null) continue;
    if (tag != null) tagged.add(m.senderUid);
    replies[m.senderUid] = RollCallReply(
      uid: m.senderUid,
      callsign: m.senderCallsign,
      status: s,
      timestampMs: m.timestampMs,
    );
  }
  return RollCall(
    id: id,
    callerUid: req.senderUid,
    callerCallsign: req.senderCallsign,
    timestampMs: start,
    replies: replies,
  );
}

/// 發起點名；回傳點名 id（沒有連線時為 null）。
String? startRollCall(ChatHub chat, {Random? random}) {
  final id = newRollCallId(random);
  return chat.sendChat(rollCallRequestText(id)) ? id : null;
}

/// 回覆點名；回傳是否送出。
bool replyRollCall(ChatHub chat, String id, RollCallStatus s) =>
    chat.sendChat(rollCallReplyText(id, s));
