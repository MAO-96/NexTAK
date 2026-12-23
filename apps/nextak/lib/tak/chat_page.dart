import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_bubble.dart';
import '../chat/chat_composer.dart';
import '../chat/chat_extra.dart';
import '../chat/chat_hub.dart';
import '../chat/chat_tools.dart';
import '../chat/room_chat.dart';
import '../l10n/app_localizations.dart';
import '../ui/theme.dart';

/// 聊天：對話清單（所有聊天室、房間裡的群組、私訊對象）。
class ChatListPage extends StatelessWidget {
  const ChatListPage({
    super.key,
    required this.controller,
    this.tools = const ChatTools(),
  });

  final ChatHub controller;
  final ChatTools tools;

  void _open(BuildContext context, ConversationId id, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationPage(
          controller: controller,
          conversation: id,
          title: title,
          tools: tools,
        ),
      ),
    );
  }

  Future<void> _newGroup(BuildContext context, RoomChat room) async {
    final g = await showDialog<ChatGroup>(
      context: context,
      builder: (_) => _NewGroupDialog(room: room),
    );
    if (g != null && context.mounted) {
      _open(context, '$groupPrefix${g.id}', g.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final room = roomChatOf(controller);
        final peers = controller.directPeers.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));
        return Scaffold(
          appBar: AppBar(
            title: Text(t.chat),
            actions: [
              if (room != null && room.members().isNotEmpty)
                IconButton(
                  key: const Key('chat-new-group'),
                  tooltip: t.chatNewGroup,
                  onPressed: () => unawaited(_newGroup(context, room)),
                  icon: const Icon(Icons.group_add_outlined),
                ),
            ],
          ),
          body: ListView(
            children: [
              ListTile(
                key: const Key('chat-all'),
                leading: const Icon(Icons.forum),
                title: Text(t.chatAllRooms),
                trailing: _Badge(count: controller.unread(null)),
                onTap: () => _open(context, null, t.chatAllRooms),
              ),
              const Divider(height: 1),
              for (final g in room?.groups.values ?? const <ChatGroup>[])
                ListTile(
                  key: Key('chat-group-${g.id}'),
                  leading: const Icon(Icons.group),
                  title: Text(g.name),
                  subtitle: Text(t.chatGroupSize(g.members.length)),
                  trailing: _Badge(
                    count: controller.unread('$groupPrefix${g.id}'),
                  ),
                  onTap: () => _open(context, '$groupPrefix${g.id}', g.name),
                ),
              for (final p in peers)
                ListTile(
                  key: Key('chat-peer-${p.key}'),
                  leading: const Icon(Icons.person),
                  title: Text(p.value),
                  trailing: _Badge(count: controller.unread(p.key)),
                  onTap: () => _open(context, p.key, t.chatDirectWith(p.value)),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NewGroupDialog extends StatefulWidget {
  const _NewGroupDialog({required this.room});

  final RoomChat room;

  @override
  State<_NewGroupDialog> createState() => _NewGroupDialogState();
}

class _NewGroupDialogState extends State<_NewGroupDialog> {
  final _name = TextEditingController();
  final _picked = <String>{};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.chatNewGroup),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            TextField(
              key: const Key('group-name'),
              controller: _name,
              maxLength: 32,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: t.chatGroupName,
                counterText: '',
              ),
            ),
            for (final m in widget.room.members())
              CheckboxListTile(
                key: Key('group-member-${m.uid}'),
                contentPadding: EdgeInsets.zero,
                title: Text(m.name),
                value: _picked.contains(m.uid),
                onChanged: (on) => setState(
                  () =>
                      on ?? false ? _picked.add(m.uid) : _picked.remove(m.uid),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('group-create'),
          onPressed: _name.text.trim().isEmpty || _picked.isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  widget.room.createGroup(_name.text, _picked),
                ),
          child: Text(t.chatGroupCreate),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) =>
      count == 0 ? const SizedBox.shrink() : Badge(label: Text('$count'));
}

/// 單一對話。`conversation` 為 null 表示 All Chat Rooms，其餘見 [ConversationId]。
class ConversationPage extends StatefulWidget {
  const ConversationPage({
    super.key,
    required this.controller,
    required this.conversation,
    required this.title,
    this.tools = const ChatTools(),
  });

  final ChatHub controller;
  final ConversationId conversation;
  final String title;
  final ChatTools tools;

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage>
    with WidgetsBindingObserver {
  ChatDto? _reply;

  ChatHub get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_markRead);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  /// 只在使用者看得到畫面時標為已讀（並回已讀回條）；App 在背景時留待回到前景。
  void _markRead() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      return;
    }
    _c.markRead(widget.conversation);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _markRead();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_markRead);
    super.dispose();
  }

  Future<void> _actions(ChatDto m) async {
    final t = AppLocalizations.of(context);
    final room = roomChatOf(_c);
    final pinned = room?.pinned?.id == m.messageId;
    final act = await showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (room != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final e in RoomChat.emojis)
                      IconButton(
                        key: Key('chat-react-$e'),
                        isSelected: room.myReaction(m.messageId) == e,
                        onPressed: () =>
                            Navigator.pop(c, () => room.react(m, e)),
                        icon: Text(e, style: const TextStyle(fontSize: 24)),
                      ),
                  ],
                ),
              ),
              if (room.canPost(widget.conversation))
                ListTile(
                  key: const Key('chat-action-reply'),
                  leading: const Icon(Icons.reply),
                  title: Text(t.chatReply),
                  onTap: () =>
                      Navigator.pop(c, () => setState(() => _reply = m)),
                ),
              if (widget.conversation == null && room.moderator)
                ListTile(
                  key: const Key('chat-action-pin'),
                  leading: const Icon(Icons.push_pin_outlined),
                  title: Text(pinned ? t.chatUnpin : t.chatPin),
                  onTap: () =>
                      Navigator.pop(c, () => room.pin(pinned ? null : m)),
                ),
            ],
            if (m.text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(t.chatCopy),
                onTap: () => Navigator.pop(
                  c,
                  () =>
                      unawaited(Clipboard.setData(ClipboardData(text: m.text))),
                ),
              ),
          ],
        ),
      ),
    );
    if (mounted) act?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final time = DateFormat.Hm();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final msgs = _c.conversation(widget.conversation);
          final room = roomChatOf(_c);
          final me = room?.status()?.callsign ?? '';
          return Column(
            children: [
              if (room?.pinned case final p? when widget.conversation == null)
                _PinBar(
                  name: p.name,
                  text: chatPreview(
                    t,
                    p.text,
                    ChatExtra.parse(
                      msgs.where((m) => m.messageId == p.id).firstOrNull?.ext,
                    ).media?.kind,
                  ),
                  onUnpin: room!.moderator ? () => room.pin(null) : null,
                ),
              Expanded(
                child: msgs.isEmpty
                    ? Center(child: Text(t.chatEmpty))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(8),
                        itemCount: msgs.length,
                        itemBuilder: (context, i) {
                          final m = msgs[msgs.length - 1 - i];
                          // 沒有寄件者的是本機產生的提示。
                          if (m.senderUid.isEmpty) {
                            if (ChatExtra.parse(m.ext).marker case final at?) {
                              return MarkerNote(
                                name: m.text,
                                at: at,
                                onShow: widget.tools.onShowOnMap,
                              );
                            }
                          }
                          final mine = m.senderUid == _c.uid;
                          return ChatBubble(
                            key: ValueKey(m.messageId),
                            message: m,
                            mine: mine,
                            room: room,
                            player: widget.tools.player,
                            mentioned: !mine && mentions(m.text, me),
                            receipt: mine && m.toUid != null
                                ? _c.receiptOf(m.messageId)
                                : null,
                            onLongPress: () => unawaited(_actions(m)),
                            time: time.format(
                              DateTime.fromMillisecondsSinceEpoch(
                                m.timestampMs,
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (!_c.active)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(t.chatNotConnected),
                ),
              ChatComposer(
                controller: _c,
                conversation: widget.conversation,
                tools: widget.tools,
                reply: _reply,
                onReplyDone: () {
                  if (_reply != null) setState(() => _reply = null);
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PinBar extends StatelessWidget {
  const _PinBar({required this.name, required this.text, this.onUnpin});

  final String name;
  final String text;
  final VoidCallback? onUnpin;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('chat-pin'),
    padding: const EdgeInsets.only(left: 16),
    constraints: const BoxConstraints(minHeight: 48),
    decoration: const BoxDecoration(
      color: NexTakColors.surfaceMid,
      border: Border(bottom: BorderSide(color: NexTakColors.hairline)),
    ),
    child: Row(
      children: [
        const Icon(Icons.push_pin, size: 16, color: NexTakColors.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '$name: $text',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (onUnpin != null)
          IconButton(
            tooltip: AppLocalizations.of(context).chatUnpin,
            onPressed: onUnpin,
            icon: const Icon(Icons.close, size: 18),
          ),
      ],
    ),
  );
}
