import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;

import '../chat/chat_bubble.dart' show chatPreview;
import '../chat/chat_extra.dart';
import '../chat/chat_hub.dart';
import '../emergency/emergency_controller.dart';
import '../emergency/emergency_page.dart' show emergencyLabel;
import '../geofence/geofence_controller.dart';
import '../l10n/app_localizations.dart';
import '../tak/tak_bridge.dart' show JoinRequestDto;

/// 系統通知的種類；Android 上各是一個通知頻道，使用者可在系統設定分別關閉。
enum AlertKind { emergency, geofence, chat }

/// 平台的系統通知（ROADMAP 1.17）。
abstract class AlertNotifier {
  /// 顯示或取代 [id] 的通知。
  Future<void> show(AlertKind kind, int id, String title, String body);

  Future<void> cancel(int id);
}

/// 不支援系統通知的平台（iOS、Windows，見 PLATFORM-GAPS IOS-18、WIN-20）。
class NoAlertNotifier implements AlertNotifier {
  const NoAlertNotifier();

  @override
  Future<void> show(AlertKind kind, int id, String title, String body) async {}

  @override
  Future<void> cancel(int id) async {}
}

/// Android：`AlertNotifications.kt`（channel `app.nextak/alerts`）。
class AndroidAlertNotifier implements AlertNotifier {
  AndroidAlertNotifier(this.strings);

  /// 頻道名稱依介面語言。
  final AppLocalizations Function() strings;

  static const _channel = MethodChannel('app.nextak/alerts');

  @override
  Future<void> show(AlertKind kind, int id, String title, String body) async {
    final t = strings();
    try {
      await _channel.invokeMethod<void>('show', {
        'kind': kind.name,
        'id': id,
        'title': title,
        'body': body,
        'channel': switch (kind) {
          AlertKind.emergency => t.alertChannelEmergency,
          AlertKind.geofence => t.alertChannelGeofence,
          AlertKind.chat => t.alertChannelChat,
        },
      });
    } on PlatformException {
      // 沒有通知權限等：App 內的提示照常。
    } on MissingPluginException {
      // 測試環境。
    }
  }

  @override
  Future<void> cancel(int id) async {
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on PlatformException {
      // 忽略。
    } on MissingPluginException {
      // 測試環境。
    }
  }
}

AlertNotifier platformAlertNotifier(AppLocalizations Function() strings) =>
    !kIsWeb && Platform.isAndroid
    ? AndroidAlertNotifier(strings)
    : const NoAlertNotifier();

/// 通知 id：依內容鍵穩定產生（同一人的警報、同一個對話只佔一則通知），
/// 避開前景服務常駐通知的 1001。
int alertId(String key) {
  // FNV-1a 32 位元：跨次執行穩定（String.hashCode 不保證）。
  var h = 0x811c9dc5;
  for (final c in key.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  final id = h & 0x7fffffff;
  return id == 1001 ? 1002 : id;
}

/// App 不在前景時，把緊急求救、電子圍籬與聊天訊息發成系統通知（ROADMAP 1.17）。
///
/// App 在前景時畫面上已有橫幅、提示與未讀數，不再重複發通知。
class AlertCenter {
  AlertCenter({
    required this.notifier,
    required this.strings,
    this.emergency,
    bool Function()? inForeground,
    DateTime Function()? clock,
  }) : _inForeground = inForeground ?? _bindingForeground,
       _clock = clock ?? DateTime.now {
    emergency?.addListener(_onEmergencyChanged);
  }

  final AlertNotifier notifier;
  final AppLocalizations Function() strings;
  final EmergencyController? emergency;
  final bool Function() _inForeground;
  final DateTime Function() _clock;

  /// 畫面仍看得到 App 時（resumed，或分割畫面、下拉通知列時的 inactive）不發通知。
  static bool _bindingForeground() {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == null ||
        s == AppLifecycleState.resumed ||
        s == AppLifecycleState.inactive;
  }

  /// 同一人的圍籬通知（本機圍籬事件與隊友送來的圍籬警報）最近一次的時間，
  /// 避免同一次進出發兩則通知。
  final Map<String, DateTime> _fenceRecent = {};
  static const _fenceDedup = Duration(seconds: 30);

  bool _fenceDuplicate(String uid) {
    final now = _clock();
    final last = _fenceRecent[uid];
    _fenceRecent[uid] = now;
    return last != null && now.difference(last) < _fenceDedup;
  }

  /// 已發過通知的聊天訊息 id（同一則經 TAK 與 Mesh 各收到一次時只通知一次）。
  final Set<String> _chatSeen = {};
  final List<String> _chatOrder = [];
  static const _chatSeenMax = 500;

  /// 目前有通知的隊友緊急警報：uid → 通知 id。
  final Map<String, int> _sosShown = {};

  /// 每個對話在背景期間累積的則數（回到前景後歸零）。
  final Map<String?, int> _chatCounts = {};
  final Set<int> _chatShown = {};
  AppLifecycleListener? _lifecycle;

  /// 監聽 App 從背景回到畫面：清掉聊天通知（訊息已在 App 內顯示）。
  void attachLifecycle() {
    _lifecycle ??= AppLifecycleListener(onShow: onShow);
  }

  void onShow() {
    _chatCounts.clear();
    for (final id in _chatShown) {
      unawaited(notifier.cancel(id));
    }
    _chatShown.clear();
  }

  /// 收到新的隊友警報（[EmergencyController.onIncoming]）。
  void onEmergency(EmergencyAlertDto a) {
    if (a.cancelled || _inForeground()) {
      // 前景時警報種類改變：收回背景時發的舊通知，不留下錯誤的種類。
      final old = _sosShown.remove(a.uid);
      if (old != null) unawaited(notifier.cancel(old));
      return;
    }
    final t = strings();
    final fence = a.kind == EmergencyKindDto.geoFenceBreached;
    if (fence && _fenceDuplicate(a.authorUid)) return;
    final id = alertId('sos:${a.uid}');
    _sosShown[a.uid] = id;
    unawaited(
      notifier.show(
        fence ? AlertKind.geofence : AlertKind.emergency,
        id,
        '${emergencyLabel(t, a.kind)} · ${a.callsign}',
        fence
            ? t.alertGeofenceBody(a.callsign)
            : t.alertEmergencyBody(a.callsign),
      ),
    );
  }

  /// 警報取消或過期時收回通知。
  void _onEmergencyChanged() {
    final e = emergency;
    if (e == null || _sosShown.isEmpty) return;
    final active = {for (final a in e.incoming) a.uid};
    for (final uid in _sosShown.keys.toList()) {
      if (!active.contains(uid)) {
        unawaited(notifier.cancel(_sosShown.remove(uid)!));
      }
    }
  }

  /// 自己或隊友進出圍籬（[GeofenceController.onEvent]）。
  void onFence(FenceEvent e) {
    if (_inForeground() || _fenceDuplicate(e.uid)) return;
    final t = strings();
    final who = e.uid == GeofenceController.selfUid ? t.fenceYou : e.name;
    unawaited(
      notifier.show(
        AlertKind.geofence,
        alertId('fence:${e.fence.id}:${e.uid}'),
        e.fence.name,
        e.entered
            ? t.fenceEntered(who, e.fence.name)
            : t.fenceExited(who, e.fence.name),
      ),
    );
  }

  /// 收到聊天訊息（[ChatLog.onIncomingMessage]）。
  void onChat(ChatDto m) {
    if (!_chatSeen.add(m.messageId)) return;
    _chatOrder.add(m.messageId);
    if (_chatOrder.length > _chatSeenMax) {
      _chatSeen.remove(_chatOrder.removeAt(0));
    }
    if (_inForeground()) return;
    final t = strings();
    // 私訊依對方、群組依群組分組，公開聊天室一則通知。
    final conv = m.groupId != null
        ? '$groupPrefix${m.groupId}'
        : m.toUid == null
        ? null
        : m.senderUid;
    final n = (_chatCounts[conv] ?? 0) + 1;
    _chatCounts[conv] = n;
    final id = alertId('chat:${conv ?? '*'}');
    _chatShown.add(id);
    final title = conv == null
        ? t.alertChatRoomTitle(m.senderCallsign)
        : m.groupId != null
        ? '${m.senderCallsign} · ${m.groupName ?? ''}'
        : m.senderCallsign;
    unawaited(
      notifier.show(
        AlertKind.chat,
        id,
        n > 1 ? t.alertChatMore(title, n) : title,
        chatPreview(t, m.text, ChatExtra.parse(m.ext).media?.kind),
      ),
    );
  }

  /// 有人申請加入自己開的公開場次（[TakController.onJoinRequest]）。
  void onJoinRequest(JoinRequestDto r) {
    if (_inForeground()) return;
    final id = alertId('join:${r.id}');
    _chatShown.add(id);
    unawaited(
      notifier.show(
        AlertKind.chat,
        id,
        strings().room,
        strings().alertJoinRequest(r.name),
      ),
    );
  }

  void dispose() {
    emergency?.removeListener(_onEmergencyChanged);
    _lifecycle?.dispose();
  }
}
