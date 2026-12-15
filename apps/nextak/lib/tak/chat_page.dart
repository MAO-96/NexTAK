import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'tak_bridge.dart';
import 'tak_controller.dart';

/// 聊天：對話清單（所有聊天室＋私訊對象）。
class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key, required this.controller});

  final TakController controller;

  void _open(BuildContext context, ConversationId id, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationPage(
          controller: controller,
          conversation: id,
          title: title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.chat)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final peers = controller.directPeers.entries.toList()
            ..sort((a, b) => a.value.compareTo(b.value));
          return ListView(
            children: [
              ListTile(
                key: const Key('chat-all'),
                leading: const Icon(Icons.forum),
                title: Text(t.chatAllRooms),
                trailing: _Badge(count: controller.unread(null)),
                onTap: () => _open(context, null, t.chatAllRooms),
              ),
              const Divider(height: 1),
              for (final p in peers)
                ListTile(
                  key: Key('chat-peer-${p.key}'),
                  leading: const Icon(Icons.person),
                  title: Text(p.value),
                  trailing: _Badge(count: controller.unread(p.key)),
                  onTap: () => _open(context, p.key, t.chatDirectWith(p.value)),
                ),
            ],
          );
        },
      ),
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

/// 單一對話。`conversation` 為 null 表示 All Chat Rooms，否則為對方 uid。
class ConversationPage extends StatefulWidget {
  const ConversationPage({
    super.key,
    required this.controller,
    required this.conversation,
    required this.title,
  });

  final TakController controller;
  final ConversationId conversation;
  final String title;

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final _text = TextEditingController();

  TakController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_markRead);
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  void _markRead() => _c.markRead(widget.conversation);

  @override
  void dispose() {
    _c.removeListener(_markRead);
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final peerUid = widget.conversation;
    final ok = _c.sendChat(
      _text.text,
      toUid: peerUid,
      toCallsign: peerUid == null ? null : _c.directPeers[peerUid],
    );
    if (ok) _text.clear();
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
          return Column(
            children: [
              Expanded(
                child: msgs.isEmpty
                    ? Center(child: Text(t.chatEmpty))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(8),
                        itemCount: msgs.length,
                        itemBuilder: (context, i) {
                          final m = msgs[msgs.length - 1 - i];
                          return _Bubble(
                            message: m,
                            mine: m.senderUid == _c.uid,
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
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('chat-input'),
                          controller: _text,
                          enabled: _c.active,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(hintText: t.chatHint),
                        ),
                      ),
                      IconButton(
                        key: const Key('chat-send'),
                        tooltip: t.chatSend,
                        onPressed: _c.active ? _send : null,
                        icon: const Icon(Icons.send),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.time,
  });

  final ChatDto message;
  final bool mine;
  final String time;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: mine ? scheme.primaryContainer : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${message.senderCallsign}  $time',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 2),
            Text(message.text),
          ],
        ),
      ),
    );
  }
}
