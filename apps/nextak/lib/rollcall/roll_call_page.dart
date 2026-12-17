import 'package:material_ui/material_ui.dart';

import '../chat/chat_hub.dart';
import '../l10n/app_localizations.dart';
import '../ui/theme.dart';
import 'roll_call.dart';

String rollCallStatusLabel(AppLocalizations t, RollCallStatus? s) =>
    switch (s) {
      RollCallStatus.ok => t.rollCallOk,
      RollCallStatus.needSupport => t.rollCallNeedSupport,
      RollCallStatus.hurt => t.rollCallHurt,
      null => t.rollCallNoReply,
    };

Color rollCallStatusColor(RollCallStatus? s) => switch (s) {
  RollCallStatus.ok => NexTakColors.ok,
  RollCallStatus.needSupport => NexTakColors.warn,
  RollCallStatus.hurt => NexTakColors.danger,
  null => NexTakColors.idle,
};

String _hhmm(int ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}

/// 點名與狀態回報頁（ROADMAP 1.20）。
class RollCallPage extends StatelessWidget {
  const RollCallPage({super.key, required this.chat});

  final ChatHub chat;

  void _toast(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.rollCall)),
      body: ListenableBuilder(
        listenable: chat,
        builder: (context, _) {
          final rc = currentRollCall(chat.messages);
          final self = chat.uid;
          final roster = <String, String>{...chat.directPeers};
          if (rc != null) {
            for (final r in rc.replies.values) {
              roster.putIfAbsent(r.uid, () => r.callsign);
            }
            if (!rc.isMine(self)) {
              roster.putIfAbsent(rc.callerUid, () => rc.callerCallsign);
            }
          }
          roster.remove(self);
          final mine = rc?.replies[self]?.status;
          final answered = rc == null
              ? 0
              : roster.keys.where(rc.replies.containsKey).length;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(t.rollCallHint),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  key: const Key('roll-call-start'),
                  onPressed: chat.active
                      ? () {
                          if (startRollCall(chat) == null) {
                            _toast(context, t.rollCallOffline);
                          }
                        }
                      : null,
                  icon: const Icon(Icons.campaign_outlined),
                  label: Text(t.rollCallStart),
                ),
              ),
              if (!chat.active)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(t.rollCallOffline),
                ),
              if (rc == null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t.rollCallNone),
                )
              else ...[
                ListTile(
                  title: Text(
                    t.rollCallBy(
                      rc.isMine(self) ? t.fenceYou : rc.callerCallsign,
                      _hhmm(rc.timestampMs),
                    ),
                  ),
                  subtitle: Text(t.rollCallAnswered(answered, roster.length)),
                ),
                if (!rc.isMine(self))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final s in RollCallStatus.values)
                          ChoiceChip(
                            key: Key('roll-call-reply-${s.name}'),
                            label: Text(rollCallStatusLabel(t, s)),
                            selected: mine == s,
                            selectedColor: rollCallStatusColor(s)
                                .withValues(alpha: 0.4),
                            onSelected: chat.active
                                ? (_) {
                                    if (!replyRollCall(chat, rc.id, s)) {
                                      _toast(context, t.rollCallOffline);
                                    }
                                  }
                                : null,
                          ),
                      ],
                    ),
                  ),
                const Divider(),
                for (final e in roster.entries)
                  ListTile(
                    key: Key('roll-call-member-${e.key}'),
                    leading: Icon(
                      Icons.circle,
                      size: 14,
                      color: rollCallStatusColor(rc.replies[e.key]?.status),
                    ),
                    title: Text(e.value),
                    trailing: Text(
                      rollCallStatusLabel(t, rc.replies[e.key]?.status),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
