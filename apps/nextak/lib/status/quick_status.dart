import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chat/chat_hub.dart';

/// 一鍵狀態回報（ROADMAP 1.39）：經「所有聊天室」送出可讀的英文縮寫，
/// ATAK 使用者也看得到、也能手打同樣的字回報。NexTAK 從聊天紀錄整理每個人最新的狀態，
/// 顯示在隊友名單與自己的資訊列。
///
/// 格式：`STATUS MOVING`（不分大小寫；整則訊息只有這兩段才算）。
enum QuickStatus { ok, moving, holding, needSupport, contact, rtb }

const _prefix = 'STATUS';

/// 送出的關鍵字（固定英文縮寫，與介面語言無關）。
String quickStatusCode(QuickStatus s) => switch (s) {
  QuickStatus.ok => 'OK',
  QuickStatus.moving => 'MOVING',
  QuickStatus.holding => 'HOLDING',
  QuickStatus.needSupport => 'NEED SUPPORT',
  QuickStatus.contact => 'CONTACT',
  QuickStatus.rtb => 'RTB',
};

String quickStatusText(QuickStatus s) => '$_prefix ${quickStatusCode(s)}';

/// 解析「STATUS xxx」；不是狀態回報時為 null。
QuickStatus? parseQuickStatus(String text) {
  final t = text
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (!t.startsWith('$_prefix ')) return null;
  final code = t.substring(_prefix.length + 1);
  for (final s in QuickStatus.values) {
    if (quickStatusCode(s) == code) return s;
  }
  return null;
}

/// 一個人最新的狀態。
class LatestStatus {
  const LatestStatus(this.status, this.timestampMs);

  final QuickStatus status;
  final int timestampMs;
}

/// 狀態多久以後不再顯示（太舊的狀態比沒有更誤導）。
const quickStatusMaxAge = Duration(hours: 2);

/// 從聊天紀錄整理每個人（uid）最新的狀態；只看「所有聊天室」，[nowMs] 前
/// [maxAge] 內的訊息。
Map<String, LatestStatus> latestStatuses(
  List<ChatDto> messages, {
  required int nowMs,
  Duration maxAge = quickStatusMaxAge,
}) {
  final out = <String, LatestStatus>{};
  final oldest = nowMs - maxAge.inMilliseconds;
  for (final m in messages) {
    if (m.toUid != null) continue;
    final ts = m.timestampMs.toInt();
    if (ts < oldest) continue;
    final s = parseQuickStatus(m.text);
    if (s == null) continue;
    final prev = out[m.senderUid];
    if (prev == null || prev.timestampMs <= ts) {
      out[m.senderUid] = LatestStatus(s, ts);
    }
  }
  return out;
}

/// 送出狀態；回傳是否送出（沒有連線時為 false）。
bool sendQuickStatus(ChatHub chat, QuickStatus s) =>
    chat.sendChat(quickStatusText(s));

/// 追蹤每個人最新的狀態：聊天有新訊息時重算，並定期重算讓超過兩小時的狀態消失。
/// 主畫面的資訊列與隊友名單共用，不必每次重畫都重新掃整份聊天紀錄。
class QuickStatusTracker extends ChangeNotifier {
  QuickStatusTracker(
    this.chat, {
    int Function()? nowMs,
    Duration tick = const Duration(minutes: 1),
  }) : _now = nowMs ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch) {
    chat.addListener(_recompute);
    _timer = Timer.periodic(tick, (_) => _recompute());
    _recompute();
  }

  final ChatHub chat;
  final int Function() _now;
  Timer? _timer;
  Map<String, LatestStatus> _all = const {};

  /// uid → 最新狀態（兩小時內）。
  Map<String, LatestStatus> get statuses => _all;

  /// 自己最新的狀態。
  QuickStatus? get mine => switch (chat.uid) {
    final uid? => _all[uid]?.status,
    null => null,
  };

  void _recompute() {
    final next = latestStatuses(chat.messages, nowMs: _now());
    if (_same(next, _all)) return;
    _all = next;
    notifyListeners();
  }

  static bool _same(Map<String, LatestStatus> a, Map<String, LatestStatus> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      final o = b[e.key];
      if (o == null ||
          o.status != e.value.status ||
          o.timestampMs != e.value.timestampMs) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    chat.removeListener(_recompute);
    _timer?.cancel();
    super.dispose();
  }
}
