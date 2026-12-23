import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../ui/theme.dart';
import 'chat_extra.dart';
import 'chat_hub.dart';
import 'chat_tools.dart';
import 'room_chat.dart';

/// 清單、通知與引用中顯示的一行內容；附件以文字說明。
String chatPreview(AppLocalizations t, String text, ChatMediaKind? media) =>
    text.isNotEmpty
    ? text
    : switch (media) {
        ChatMediaKind.photo => t.chatPhoto,
        ChatMediaKind.voice => t.chatVoice,
        null => '',
      };

String formatVoiceLength(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// 訊息裡提到了 [callsign]（`@呼號`，不分大小寫，後面不可緊接其他文字）。
bool mentions(String text, String callsign) =>
    callsign.isNotEmpty &&
    RegExp(
      '@${RegExp.escape(callsign)}(?![\\p{L}\\p{N}_])',
      caseSensitive: false,
      unicode: true,
    ).hasMatch(text);

/// 「新標記」提示：點選在地圖上顯示。
class MarkerNote extends StatelessWidget {
  const MarkerNote({
    super.key,
    required this.name,
    required this.at,
    this.onShow,
  });

  final String name;
  final (double, double) at;
  final void Function(double lat, double lon)? onShow;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: onShow == null ? null : () => onShow!(at.$1, at.$2),
      icon: const Icon(Icons.place_outlined, size: 18),
      label: Text(AppLocalizations.of(context).chatNewMarker(name)),
      style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
    ),
  );
}

/// 一則訊息：引用、文字、附件、表情與送達狀態。
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.time,
    this.receipt,
    this.room,
    this.player,
    this.mentioned = false,
    this.onLongPress,
  });

  final ChatDto message;
  final bool mine;
  final String time;

  /// 自己送出的私訊收到的回條（ROADMAP 1.23）。
  final ReceiptState? receipt;

  /// 房間的聊天功能；不在房間裡時為 null。
  final RoomChat? room;
  final VoicePlayer? player;

  /// 訊息提到自己。
  final bool mentioned;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final extra = ChatExtra.parse(message.ext);
    final state = mine ? room?.stateOf(message.messageId) : null;
    final reactions = room?.reactionsOf(message.messageId) ?? const {};
    final media = room?.media;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onLongPress: onLongPress,
            child: Container(
              key: Key('chat-message-${message.messageId}'),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.all(10),
              constraints: const BoxConstraints(maxWidth: 320),
              decoration: BoxDecoration(
                color: mine
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(NexTakRadius.m),
                border: mentioned
                    ? Border.all(color: NexTakColors.accent)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '${message.senderCallsign}  $time',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      ..._status(t, scheme, state),
                    ],
                  ),
                  if (extra.quote case final q?) _Quote(q),
                  if (extra.media case final m? when media != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: switch (m.kind) {
                        ChatMediaKind.photo => _Photo(media: media, photo: m),
                        ChatMediaKind.voice => _Voice(
                          media: media,
                          voice: m,
                          player: player,
                        ),
                      },
                    )
                  else if (extra.media case final m?)
                    Text(chatPreview(t, '', m.kind)),
                  if (message.text.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(message.text),
                  ],
                ],
              ),
            ),
          ),
          if (state == ChatSendState.failed)
            TextButton.icon(
              key: Key('chat-retry-${message.messageId}'),
              onPressed: () => room?.retry(message),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(t.chatRetry),
              style: TextButton.styleFrom(
                foregroundColor: NexTakColors.danger,
                minimumSize: const Size(0, 48),
              ),
            ),
          if (reactions.isNotEmpty)
            Wrap(
              spacing: 4,
              children: [
                for (final e in reactions.entries)
                  ActionChip(
                    label: Text('${e.key} ${e.value}'),
                    side: BorderSide(
                      color: room?.myReaction(message.messageId) == e.key
                          ? NexTakColors.accent
                          : NexTakColors.hairline,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => room?.react(message, e.key),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  List<Widget> _status(
    AppLocalizations t,
    ColorScheme scheme,
    ChatSendState? state,
  ) {
    final (icon, name, label, color) = switch ((receipt, state)) {
      (ReceiptState.read, _) => (
        Icons.done_all,
        'receipt-read',
        t.chatReceiptRead,
        scheme.primary,
      ),
      (ReceiptState.delivered, _) => (
        Icons.done,
        'receipt-delivered',
        t.chatReceiptDelivered,
        null,
      ),
      (null, ChatSendState.pending) => (
        Icons.schedule,
        'state-pending',
        t.chatPending,
        NexTakColors.warn,
      ),
      (null, ChatSendState.sent) => (
        Icons.check,
        'state-sent',
        t.chatSent,
        null,
      ),
      _ => (null, '', '', null),
    };
    if (icon == null) return const [];
    return [
      const SizedBox(width: 4),
      Icon(
        icon,
        key: Key('chat-$name'),
        size: 14,
        color: color,
        semanticLabel: label,
      ),
    ];
  }
}

class _Quote extends StatelessWidget {
  const _Quote(this.quote);

  final ChatQuote quote;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 6, bottom: 2),
    padding: const EdgeInsets.only(left: 8),
    decoration: const BoxDecoration(
      border: Border(left: BorderSide(color: NexTakColors.accent, width: 2)),
    ),
    child: Text(
      '${quote.name}\n${quote.text}',
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: NexTakColors.textDim),
    ),
  );
}

/// 下載並解密附件，失敗時點選再試一次。
class _Fetch extends StatefulWidget {
  const _Fetch({
    super.key,
    required this.media,
    required this.item,
    required this.child,
  });

  final RoomMedia media;
  final ChatMedia item;
  final Widget Function(File file) child;

  @override
  State<_Fetch> createState() => _FetchState();
}

class _FetchState extends State<_Fetch> {
  late Future<File> _file = widget.media.fetch(widget.item);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _file,
    builder: (context, s) {
      if (s.data case final f?) return widget.child(f);
      if (s.hasError) {
        return TextButton.icon(
          onPressed: () => setState(() {
            _file = widget.media.fetch(widget.item);
          }),
          icon: const Icon(Icons.refresh),
          label: Text(AppLocalizations.of(context).chatMediaFailed),
        );
      }
      return const SizedBox(
        width: 48,
        height: 48,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    },
  );
}

class _Photo extends StatelessWidget {
  const _Photo({required this.media, required this.photo});

  final RoomMedia media;
  final ChatMedia photo;

  /// 照片來自其他人：解碼時限制尺寸，避免超大圖耗盡記憶體。
  static Widget _image(File file, int side) => Image(
    image: ResizeImage(
      FileImage(file),
      width: side,
      height: side,
      policy: ResizeImagePolicy.fit,
    ),
    errorBuilder: _broken,
  );

  static Widget _broken(BuildContext context, Object _, StackTrace? _) =>
      const Icon(Icons.broken_image_outlined, size: 48);

  @override
  Widget build(BuildContext context) => _Fetch(
    key: ValueKey(photo.id),
    media: media,
    item: photo,
    child: (file) => GestureDetector(
      onTap: () => unawaited(
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(backgroundColor: Colors.black),
              body: InteractiveViewer(
                maxScale: 6,
                child: Center(child: _image(file, 2048)),
              ),
            ),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(NexTakRadius.s),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: _image(file, 900),
        ),
      ),
    ),
  );
}

class _Voice extends StatelessWidget {
  const _Voice({required this.media, required this.voice, this.player});

  final RoomMedia media;
  final ChatMedia voice;
  final VoicePlayer? player;

  @override
  Widget build(BuildContext context) {
    final p = player;
    final t = AppLocalizations.of(context);
    if (p == null) return Text(t.chatVoice);
    return _Fetch(
      key: ValueKey(voice.id),
      media: media,
      item: voice,
      child: (file) => ListenableBuilder(
        listenable: p,
        builder: (context, _) {
          final on = p.playing == voice.id;
          return TextButton.icon(
            key: Key('chat-voice-${voice.id}'),
            onPressed: () => unawaited(
              p.toggle(voice.id, file).catchError((Object _) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(t.chatMediaFailed)));
              }),
            ),
            icon: Icon(on ? Icons.stop : Icons.play_arrow),
            label: Text('${t.chatVoice}  ${formatVoiceLength(voice.duration)}'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          );
        },
      ),
    );
  }
}
