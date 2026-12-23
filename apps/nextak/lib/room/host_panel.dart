import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../exercise/exercise_page.dart' show QrView;
import '../l10n/app_localizations.dart';
import '../lobby/lobby_controller.dart';
import '../lobby/lobby_widgets.dart' show confirmAction;
import '../tak/tak_bridge.dart' show JoinRequestDto, RoomMemberDto;
import '../ui/hud.dart' show SectionLabel;
import '../ui/theme.dart';
import 'device_status.dart';
import 'room_controller.dart';

/// 開場者的控制：開始與暫停、邀請、加入申請、公開、發言限制與結束。
class HostPanel extends StatelessWidget {
  const HostPanel({
    super.key,
    required this.controller,
    required this.device,
    required this.qrView,
    this.lobby,
  });

  final RoomController controller;
  final DeviceStatus device;
  final QrView qrView;
  final LobbyController? lobby;

  Future<void> _copy(BuildContext context, String link) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: link));
    messenger.showSnackBar(SnackBar(content: Text(t.playLinkCopied)));
  }

  Future<void> _share(BuildContext context, String link) async {
    final t = AppLocalizations.of(context);
    if (!await device.share(t.playShareText(link)) && context.mounted) {
      await _copy(context, link);
    }
  }

  Future<void> _renew(BuildContext context) async {
    final t = AppLocalizations.of(context);
    if (await confirmAction(
      context,
      title: t.playNewLink,
      body: t.playNewLinkConfirm,
    )) {
      await controller.renewInvite();
    }
  }

  Future<void> _end(BuildContext context) async {
    final t = AppLocalizations.of(context);
    if (await confirmAction(
      context,
      title: t.playEnd,
      body: t.playEndConfirm,
    )) {
      await controller.end();
    }
  }

  /// 公開名稱會以明文給大廳，所以讓開場者自己確認。
  Future<void> _publish(BuildContext context) async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => _PublishDialog(name: controller.tak.room?.name ?? ''),
    );
    final api = lobby?.api;
    if (title == null || api == null) return;
    await controller.list((code) => api.publishSession(code, title));
  }

  /// 大廳與場次在同一個網域，且已登入。
  bool get _canPublish =>
      lobby?.api?.server.host ==
      Uri.tryParse(controller.ticket?.roomUrl ?? '')?.host;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final room = controller.tak.room;
    final chat = controller.tak.roomChat;
    final busy = controller.busy;
    final active = room?.state == 'active';
    const size = Size.fromHeight(kNexTakTouch);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        for (final r in controller.tak.joinRequests) _request(t, r),
        const SizedBox(height: 8),
        if (active)
          OutlinedButton.icon(
            key: const Key('session-pause'),
            onPressed: busy
                ? null
                : () => unawaited(controller.setState('standby')),
            icon: const Icon(Icons.pause),
            label: Text(t.playPause),
            style: OutlinedButton.styleFrom(minimumSize: size),
          )
        else
          FilledButton.icon(
            key: const Key('session-start'),
            onPressed: busy
                ? null
                : () => unawaited(controller.setState('active')),
            icon: const Icon(Icons.play_arrow),
            label: Text(t.playStart),
            style: FilledButton.styleFrom(minimumSize: size),
          ),
        const SizedBox(height: 4),
        Text(
          active ? t.playActiveHint : t.playStandbyHint,
          style: const TextStyle(color: NexTakColors.textDim),
        ),
        SectionLabel(t.playInvite),
        if (controller.invite?.link case final link?) ...[
          Center(child: qrView(link)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const Key('session-share'),
                  onPressed: () => unawaited(_share(context, link)),
                  icon: const Icon(Icons.ios_share),
                  label: Text(t.playShare),
                  style: FilledButton.styleFrom(minimumSize: size),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('session-copy'),
                  onPressed: () => unawaited(_copy(context, link)),
                  icon: const Icon(Icons.copy),
                  label: Text(t.playCopy),
                  style: OutlinedButton.styleFrom(minimumSize: size),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.playInviteHint,
            style: const TextStyle(color: NexTakColors.textDim),
          ),
        ],
        TextButton(
          key: const Key('session-new-link'),
          onPressed: busy ? null : () => unawaited(_renew(context)),
          style: TextButton.styleFrom(minimumSize: size),
          child: Text(t.playNewLink),
        ),
        if (lobby != null)
          SwitchListTile(
            key: const Key('session-public'),
            contentPadding: EdgeInsets.zero,
            title: Text(t.playPublic),
            subtitle: Text(
              _canPublish || controller.listed
                  ? t.playPublicHint
                  : t.playPublicSignIn,
            ),
            value: controller.listed,
            onChanged: busy || !(_canPublish || controller.listed)
                ? null
                : (on) =>
                      unawaited(on ? _publish(context) : controller.unlist()),
          ),
        if (chat != null)
          SwitchListTile(
            key: const Key('session-host-only'),
            contentPadding: EdgeInsets.zero,
            title: Text(t.playHostOnly),
            subtitle: Text(t.playHostOnlyHint),
            value: chat.hostOnly,
            onChanged: chat.setHostOnly,
          ),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('session-end'),
          onPressed: busy ? null : () => unawaited(_end(context)),
          style: TextButton.styleFrom(
            minimumSize: size,
            foregroundColor: NexTakColors.danger,
          ),
          child: Text(t.playEnd),
        ),
      ],
    );
  }

  Widget _request(AppLocalizations t, JoinRequestDto r) => Card(
    key: Key('request-${r.id}'),
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(child: Text(t.playRequest(r.name))),
          TextButton(
            key: Key('request-deny-${r.id}'),
            onPressed: controller.busy
                ? null
                : () => unawaited(controller.answer(r, accept: false)),
            child: Text(t.playDeny),
          ),
          const SizedBox(width: 4),
          FilledButton(
            key: Key('request-accept-${r.id}'),
            onPressed: controller.busy
                ? null
                : () => unawaited(controller.answer(r, accept: true)),
            child: Text(t.playAccept),
          ),
        ],
      ),
    ),
  );
}

class _PublishDialog extends StatefulWidget {
  const _PublishDialog({required this.name});

  final String name;

  @override
  State<_PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<_PublishDialog> {
  late final _title = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.playPublic),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.playPublicConfirm),
          const SizedBox(height: 16),
          TextField(
            key: const Key('session-title'),
            controller: _title,
            maxLength: 40,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: t.playPublicTitle,
              counterText: '',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('session-publish'),
          onPressed: _title.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _title.text.trim()),
          child: Text(t.playPublish),
        ),
      ],
    );
  }
}

/// 場次成員；開場者可以移除成員或交接。
class SessionMembers extends StatelessWidget {
  const SessionMembers({super.key, required this.controller});

  final RoomController controller;

  Future<void> _act(BuildContext context, RoomMemberDto m, bool kick) async {
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: kick ? t.playKick : t.playHandOver,
      body: kick ? t.playKickConfirm(m.name) : t.playHandOverConfirm(m.name),
    );
    if (!ok) return;
    kick ? await controller.kick(m.id) : await controller.handOver(m.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final room = controller.tak.room;
    final members = controller.tak.roomMembers;
    final host = (room?.host ?? false) && controller.ticket != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(t.playMembers(members.length + 1)),
        if (room != null)
          _tile(t, '${room.callsign} (${t.playYou})', room.host, true),
        for (final m in members)
          _tile(
            t,
            m.name,
            m.host,
            m.online,
            key: Key('member-${m.id}'),
            trailing: !host
                ? null
                : PopupMenuButton<bool>(
                    key: Key('member-menu-${m.id}'),
                    enabled: !controller.busy,
                    onSelected: (kick) => unawaited(_act(context, m, kick)),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: false, child: Text(t.playHandOver)),
                      PopupMenuItem(value: true, child: Text(t.playKick)),
                    ],
                  ),
          ),
      ],
    );
  }

  Widget _tile(
    AppLocalizations t,
    String name,
    bool host,
    bool online, {
    Key? key,
    Widget? trailing,
  }) => ListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      Icons.circle,
      size: 10,
      color: online ? NexTakColors.ok : NexTakColors.idle,
      semanticLabel: online ? t.playOnline : t.playOffline,
    ),
    minLeadingWidth: 16,
    title: Text(name),
    subtitle: host ? Text(t.playHost) : null,
    trailing: trailing,
  );
}
