import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../room/room_page.dart' show roomErrorMessage;
import '../room/venue_api.dart' show RoomApiException;
import '../ui/theme.dart';
import 'chat_bubble.dart';
import 'chat_extra.dart';
import 'chat_hub.dart';
import 'chat_tools.dart';
import 'photo_privacy.dart';
import 'room_chat.dart';

/// 輸入列：文字、回覆、提及建議、照片與語音。
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.conversation,
    required this.tools,
    required this.reply,
    required this.onReplyDone,
  });

  final ChatHub controller;
  final ConversationId conversation;
  final ChatTools tools;

  /// 正在回覆的訊息。
  final ChatDto? reply;
  final VoidCallback onReplyDone;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _text = TextEditingController();
  bool _uploading = false;

  /// 錄音經過的時間；沒有在錄音時為 null。
  Duration? _voice;

  /// 已停止、等待送出或捨棄的錄音。
  Uint8List? _recorded;
  Timer? _voiceTimer;
  bool _voiceBusy = false;

  ChatHub get _c => widget.controller;
  RoomChat? get _room => roomChatOf(_c);

  @override
  void initState() {
    super.initState();
    _text.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _voiceTimer?.cancel();
    if (_voice != null && _recorded == null) {
      unawaited(widget.tools.recorder?.cancel());
    }
    _text.dispose();
    super.dispose();
  }

  String? get _toCallsign => switch (widget.conversation) {
    final c? => _c.directPeers[c],
    null => null,
  };

  ChatQuote? _quote(AppLocalizations t) => switch (widget.reply) {
    final m? => ChatQuote(
      id: m.messageId,
      name: m.senderCallsign,
      text: chatPreview(t, m.text, ChatExtra.parse(m.ext).media?.kind),
    ),
    null => null,
  };

  void _send() {
    final room = _room;
    final c = widget.conversation;
    final group = c?.startsWith(groupPrefix) ?? false;
    final bool ok;
    if (room != null && (group || widget.reply != null)) {
      ok = room.send(
        _text.text,
        conversation: c,
        toCallsign: _toCallsign,
        extra: ChatExtra(quote: _quote(AppLocalizations.of(context))),
      );
    } else {
      ok = _c.sendChat(_text.text, toUid: c, toCallsign: _toCallsign);
    }
    if (ok) {
      _text.clear();
      widget.onReplyDone();
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// 上傳附件並送出訊息；失敗時回傳 false。
  Future<bool> _sendMedia(
    ChatMediaKind kind,
    Uint8List data, {
    Duration duration = Duration.zero,
  }) async {
    final room = _room;
    final media = room?.media;
    if (room == null || media == null) return false;
    final t = AppLocalizations.of(context);
    final quote = _quote(t);
    final to = _toCallsign;
    setState(() => _uploading = true);
    try {
      final m = await media.upload(kind, data, duration: duration);
      final ok = room.send(
        '',
        conversation: widget.conversation,
        toCallsign: to,
        extra: ChatExtra(quote: quote, media: m),
      );
      if (ok && mounted) widget.onReplyDone();
      return ok;
    } on RoomApiException catch (e) {
      if (mounted) _say(roomErrorMessage(t, e.code));
      return false;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _photo({required bool camera}) async {
    final t = AppLocalizations.of(context);
    final Uint8List? raw;
    try {
      raw = await widget.tools.photos?.pick(camera: camera);
    } on Exception {
      if (mounted) _say(t.chatPhotoFailed);
      return;
    }
    if (raw == null || !mounted) return;
    // 拍攝位置與機型不隨照片送出。
    final clean = stripPhotoMetadata(raw);
    if (clean == null) return _say(t.chatPhotoFailed);
    await _sendMedia(ChatMediaKind.photo, clean);
  }

  Future<void> _startVoice() async {
    if (_voiceBusy) return;
    _voiceBusy = true;
    final t = AppLocalizations.of(context);
    final recorder = widget.tools.recorder!;
    var ok = false;
    try {
      ok = await recorder.start();
    } on Exception {
      // 麥克風被其他 App 佔用等。
    }
    _voiceBusy = false;
    if (!mounted) {
      if (ok) await recorder.cancel();
      return;
    }
    if (!ok) return _say(t.chatMicDenied);
    setState(() => _voice = Duration.zero);
    final since = Stopwatch()..start();
    _voiceTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (since.elapsed >= VoiceRecorder.maxLength) {
        unawaited(_stopVoice());
      } else {
        setState(() => _voice = since.elapsed);
      }
    });
  }

  /// 停止錄音並保留內容，等使用者送出或捨棄。
  Future<void> _stopVoice() async {
    _voiceTimer?.cancel();
    if (_voiceBusy || _recorded != null) return;
    _voiceBusy = true;
    Uint8List? data;
    try {
      data = await widget.tools.recorder!.stop();
    } on Exception {
      // 錄音已被系統中斷：當作沒有錄到。
    }
    _voiceBusy = false;
    if (!mounted) return;
    setState(() {
      _recorded = data;
      if (data == null) _voice = null;
    });
  }

  Future<void> _dropVoice() async {
    _voiceTimer?.cancel();
    if (_recorded == null) await widget.tools.recorder!.cancel();
    if (!mounted) return;
    setState(() {
      _voice = null;
      _recorded = null;
    });
  }

  Future<void> _sendVoice() async {
    final length = _voice ?? Duration.zero;
    await _stopVoice();
    final data = _recorded;
    if (data == null || !mounted) return;
    if (await _sendMedia(ChatMediaKind.voice, data, duration: length) &&
        mounted) {
      setState(() {
        _voice = null;
        _recorded = null;
      });
    }
  }

  /// 正在輸入的 `@…`：起點與內容。
  (int, String)? get _mention {
    final end = _text.selection.baseOffset;
    if (end < 0) return null;
    final m = RegExp(r'(?:^|\s)@(\S*)$')
        .firstMatch(_text.text.substring(0, end));
    return m == null ? null : (end - m.group(1)!.length, m.group(1)!);
  }

  List<String> _suggestions() {
    final typed = _mention?.$2.toLowerCase();
    if (typed == null || widget.conversation != null && _room == null) {
      return const [];
    }
    final group = switch (widget.conversation) {
      final c? when c.startsWith(groupPrefix) =>
        _room?.groups[c.substring(groupPrefix.length)]?.members,
      _ => null,
    };
    return [
      for (final p in _c.directPeers.entries)
        if ((group == null || group.contains(p.key)) &&
            p.value.toLowerCase().startsWith(typed) &&
            p.value.toLowerCase() != typed)
          p.value,
    ].take(6).toList();
  }

  void _insert(String name) {
    final start = _mention?.$1;
    if (start == null) return;
    final end = _text.selection.baseOffset;
    final head = '${_text.text.substring(0, start)}$name ';
    _text.value = TextEditingValue(
      text: head + _text.text.substring(end),
      selection: TextSelection.collapsed(offset: head.length),
    );
  }

  Future<void> _attach() async {
    final t = AppLocalizations.of(context);
    final camera = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.tools.photos!.canTakePhoto)
              ListTile(
                key: const Key('chat-camera'),
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(t.chatTakePhoto),
                onTap: () => Navigator.pop(c, true),
              ),
            ListTile(
              key: const Key('chat-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t.chatPickPhoto),
              onTap: () => Navigator.pop(c, false),
            ),
          ],
        ),
      ),
    );
    if (camera != null && mounted) await _photo(camera: camera);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final room = _room;
    if (_c.active && room != null && !room.canPost(widget.conversation)) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            t.chatHostOnly,
            key: const Key('chat-host-only'),
            style: const TextStyle(color: NexTakColors.textDim),
          ),
        ),
      );
    }
    final canMedia = _c.active && room?.media != null && !_uploading;
    final names = _suggestions();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_uploading) const LinearProgressIndicator(minHeight: 2),
            if (_quote(t) case final q?)
              Row(
                children: [
                  const Icon(Icons.reply, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${q.name}: ${q.text}',
                      key: const Key('chat-reply'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: t.cancel,
                    onPressed: widget.onReplyDone,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            if (names.isNotEmpty)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final n in names)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          key: Key('chat-mention-$n'),
                          label: Text('@$n'),
                          onPressed: () => _insert(n),
                        ),
                      ),
                  ],
                ),
              ),
            if (_voice case final length?)
              _voiceRow(t, length)
            else
              Row(
                children: [
                  if (canMedia && widget.tools.photos != null)
                    IconButton(
                      key: const Key('chat-attach'),
                      tooltip: t.chatPhoto,
                      onPressed: () => unawaited(_attach()),
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                    ),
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
                  if (canMedia &&
                      widget.tools.recorder != null &&
                      _text.text.isEmpty)
                    IconButton(
                      key: const Key('chat-record'),
                      tooltip: t.chatVoice,
                      onPressed: () => unawaited(_startVoice()),
                      icon: const Icon(Icons.mic_none),
                    )
                  else
                    IconButton(
                      key: const Key('chat-send'),
                      tooltip: t.chatSend,
                      onPressed: _c.active ? _send : null,
                      icon: const Icon(Icons.send),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _voiceRow(AppLocalizations t, Duration length) => SizedBox(
    height: kNexTakTouch,
    child: Row(
      children: [
        IconButton(
          key: const Key('chat-voice-cancel'),
          tooltip: t.chatVoiceDiscard,
          onPressed: _uploading ? null : () => unawaited(_dropVoice()),
          icon: const Icon(Icons.delete_outline),
        ),
        Icon(
          Icons.fiber_manual_record,
          size: 14,
          color: _recorded == null ? NexTakColors.danger : NexTakColors.idle,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${formatVoiceLength(length)} / '
            '${formatVoiceLength(VoiceRecorder.maxLength)}',
          ),
        ),
        IconButton(
          key: const Key('chat-voice-send'),
          tooltip: t.chatSend,
          onPressed: _uploading ? null : () => unawaited(_sendVoice()),
          icon: const Icon(Icons.send),
        ),
      ],
    ),
  );
}
