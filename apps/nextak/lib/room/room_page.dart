import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../exercise/exercise_page.dart' show QrScanner, cameraQrScanner;
import '../l10n/app_localizations.dart';
import '../tak/tak_bridge.dart' show RoomStatusDto;
import '../tak/tak_controller.dart';
import '../tak/tak_errors.dart';
import '../ui/theme.dart';
import 'room_controller.dart';

/// 自己在房間裡的身分：主辦方、隊伍名稱或等待分隊。
String roomSideLabel(AppLocalizations t, RoomStatusDto r) =>
    r.organizer ? t.roomOrganizer : r.faction ?? t.roomNoSide;

/// 房間錯誤碼 → 介面文字。
String roomErrorMessage(AppLocalizations t, String code) => switch (code) {
  'ROOM_NOT_A_CODE' => t.errRoomNotACode,
  'CODE_INVALID' => t.errRoomCodeInvalid,
  'CODE_USED' => t.errRoomCodeUsed,
  'ROOM_ENDED' => t.errRoomEnded,
  'ROOM_FULL' => t.errRoomFull,
  'REMOVED' => t.errRoomRemoved,
  'REPLACED' => t.errRoomReplaced,
  'UNAUTHORIZED' => t.errRoomUnauthorized,
  'ROOM_SERVER' || 'INTERNAL' => t.errRoomServer,
  _ => takErrorMessage(t, code),
};

/// 房間頁：未入場時掃碼，入場後顯示場次、隊伍與連線狀態。
class RoomPage extends StatefulWidget {
  const RoomPage({
    super.key,
    required this.controller,
    this.scanner = cameraQrScanner,
  });

  final RoomController controller;
  final QrScanner scanner;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late final _callsign = TextEditingController(
    text: widget.controller.callsign,
  );

  RoomController get _c => widget.controller;

  @override
  void dispose() {
    _callsign.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final text = await widget.scanner(context);
    if (text == null || !mounted) return;
    await _c.enter(text, _callsign.text);
  }

  Future<void> _leave() async {
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.roomLeave),
        content: Text(t.roomLeaveConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('room-leave-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.roomLeave),
          ),
        ],
      ),
    );
    if (ok ?? false) await _c.leave();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.room)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_c, _c.tak]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(20),
            children: _c.ticket == null ? _entry(t) : _inside(t),
          ),
        ),
      ),
    );
  }

  List<Widget> _entry(AppLocalizations t) => [
    Text(t.roomJoinHint),
    const SizedBox(height: 20),
    TextField(
      key: const Key('room-callsign'),
      controller: _callsign,
      maxLength: 32,
      enabled: !_c.entering,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: t.roomCallsign,
        helperText: t.roomCallsignHint,
        counterText: '',
      ),
    ),
    const SizedBox(height: 20),
    if (_c.errorCode case final code?) ...[
      Text(
        roomErrorMessage(t, code),
        key: const Key('room-error'),
        style: const TextStyle(color: NexTakColors.danger),
      ),
      const SizedBox(height: 12),
    ],
    FilledButton.icon(
      key: const Key('room-scan'),
      onPressed: _c.entering || _callsign.text.trim().isEmpty ? null : _scan,
      icon: const Icon(Icons.qr_code_scanner),
      label: Text(_c.entering ? t.roomEntering : t.roomScan),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
    ),
    const SizedBox(height: 20),
    _note(t.roomPrivacy),
    if (_c.tak.active) _note(t.roomLastServer),
  ];

  List<Widget> _inside(AppLocalizations t) {
    final ticket = _c.ticket!;
    final tak = _c.tak;
    final room = tak.room;
    final online = tak.status == TakStatus.connected;
    return [
      Text(
        room?.name ?? ticket.session,
        key: const Key('room-name'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 16),
      if (ticket.venue.isNotEmpty) _row(t.roomVenue, ticket.venue),
      _row(t.roomCallsign, room?.callsign ?? _c.callsign),
      if (room != null) ...[
        _row(t.roomSide, roomSideLabel(t, room), key: const Key('room-side')),
        _row(
          t.roomState,
          room.state == 'active' ? t.roomActive : t.roomStandby,
        ),
      ],
      _row(
        t.roomConnection,
        online
            ? t.takStatusConnected
            : tak.status == TakStatus.retrying
            ? t.takStatusRetrying
            : t.takStatusConnecting,
        color: online ? NexTakColors.ok : NexTakColors.warn,
      ),
      const SizedBox(height: 20),
      _note(t.roomPrivacy),
      _note(t.roomSideCleared),
      const SizedBox(height: 20),
      OutlinedButton(
        key: const Key('room-leave'),
        onPressed: () => unawaited(_leave()),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        child: Text(t.roomLeave),
      ),
    ];
  }

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(color: NexTakColors.textDim)),
  );

  Widget _row(String label, String value, {Key? key, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(color: NexTakColors.textDim),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: key,
            style: TextStyle(color: color),
          ),
        ),
      ],
    ),
  );
}
