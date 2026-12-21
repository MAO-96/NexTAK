import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_hub.dart';
import '../l10n/app_localizations.dart';
import '../ui/hud.dart';
import '../ui/theme.dart';
import 'quick_status.dart';

String quickStatusLabel(AppLocalizations t, QuickStatus s) => switch (s) {
  QuickStatus.ok => t.qsOk,
  QuickStatus.moving => t.qsMoving,
  QuickStatus.holding => t.qsHolding,
  QuickStatus.needSupport => t.qsNeedSupport,
  QuickStatus.contact => t.qsContact,
  QuickStatus.rtb => t.qsRtb,
};

IconData quickStatusIcon(QuickStatus s) => switch (s) {
  QuickStatus.ok => Icons.check_circle_outline,
  QuickStatus.moving => Icons.directions_walk,
  QuickStatus.holding => Icons.pause_circle_outline,
  QuickStatus.needSupport => Icons.support,
  QuickStatus.contact => Icons.gps_fixed,
  QuickStatus.rtb => Icons.home_outlined,
};

Color quickStatusColor(QuickStatus s) => switch (s) {
  QuickStatus.ok => NexTakColors.ok,
  QuickStatus.moving ||
  QuickStatus.holding ||
  QuickStatus.rtb => NexTakColors.text,
  QuickStatus.needSupport => NexTakColors.warn,
  QuickStatus.contact => NexTakColors.danger,
};

/// 一鍵狀態回報面板（ROADMAP 1.39）：六個大按鈕，按一下就送出並關閉。
/// 目前自己的狀態加主色外框。
class QuickStatusSheet extends StatelessWidget {
  const QuickStatusSheet({super.key, required this.chat, required this.nowMs});

  final ChatHub chat;
  final int Function() nowMs;

  static Future<void> show(BuildContext context, ChatHub chat) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => QuickStatusSheet(
          chat: chat,
          nowMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void send(QuickStatus s) {
      final ok = sendQuickStatus(chat, s);
      HapticFeedback.mediumImpact();
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ok ? t.quickStatusSent(quickStatusLabel(t, s)) : t.rollCallOffline,
          ),
        ),
      );
    }

    // 連線斷開或恢復、送出新狀態時即時更新；橫拿時一排六個並可捲動。
    return ListenableBuilder(
      listenable: chat,
      builder: (context, _) {
        final self = chat.uid;
        final mine = self == null
            ? null
            : latestStatuses(chat.messages, nowMs: nowMs())[self]?.status;
        final wide = MediaQuery.sizeOf(context).width > 560;
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionLabel(
                    t.quickStatus,
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                    child: Text(
                      t.quickStatusHint,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: NexTakColors.textDim),
                    ),
                  ),
                  GridView.count(
                    crossAxisCount: wide ? 6 : 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.1,
                    children: [
                      for (final s in QuickStatus.values)
                        _StatusButton(
                          key: Key('qs-${s.name}'),
                          icon: quickStatusIcon(s),
                          label: quickStatusLabel(t, s),
                          color: quickStatusColor(s),
                          selected: s == mine,
                          enabled: chat.active,
                          onTap: () => send(s),
                        ),
                    ],
                  ),
                  if (!chat.active)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        t.chatNotConnected,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: NexTakColors.warn),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: selected
            ? NexTakColors.accent.withValues(alpha: 0.14)
            : NexTakColors.surfaceMid,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexTakRadius.m),
          side: BorderSide(
            color: selected ? NexTakColors.accent : NexTakColors.hairline,
            width: selected ? 1.2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 30, color: color),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
