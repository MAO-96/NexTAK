import 'dart:async';

import 'package:flutter/services.dart' show Clipboard;
import 'package:material_ui/material_ui.dart';

import '../exercise/exercise_page.dart'
    show QrScanner, QrView, barcodeQrView, cameraQrScanner;
import '../l10n/app_localizations.dart';
import '../lobby/lobby_controller.dart';
import '../tak/tak_bridge.dart' show RoomStatusDto;
import '../tak/tak_controller.dart';
import '../tak/tak_errors.dart';
import '../ui/theme.dart';
import 'device_status.dart';
import 'host_panel.dart';
import 'readiness_card.dart';
import 'room_controller.dart';
import 'session_api.dart';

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
  'ROOM_KEY_INVALID' || 'SEAL_INVALID' => t.errRoomKey,
  'SESSIONS_OFF' => t.errSessionsOff,
  'SERVER_BUSY' => t.errServerBusy,
  'RATE_LIMITED' => t.errRateLimited,
  'TOO_LARGE' => t.errTooLarge,
  'NOT_ALLOWED' => t.errNotAllowed,
  'BAD_REQUEST' => t.errBadRequest,
  'ROOM_NOT_FOUND' => t.errRoomEnded,
  'MEMBER_NOT_FOUND' => t.errMemberGone,
  'REQUEST_NOT_FOUND' => t.errRequestDenied,
  'LOBBY_SERVER_INVALID' => t.errLobbyServer,
  'DEMO_MESH_ACTIVE' => t.errDemoMesh,
  _ => takErrorMessage(t, code),
};

/// 房間頁：未入場時掃碼、開啟邀請或自行開場，入場後顯示場次、成員與連線狀態。
class RoomPage extends StatefulWidget {
  const RoomPage({
    super.key,
    required this.controller,
    this.scanner = cameraQrScanner,
    this.qrView = barcodeQrView,
    this.device = const NoDeviceStatus(),
    this.lobby,
    this.invite,
  });

  final RoomController controller;
  final QrScanner scanner;
  final QrView qrView;
  final DeviceStatus device;

  /// 大廳：用來公開自己開的場次。
  final LobbyController? lobby;

  /// 從邀請連結開啟：確認呼號後即可加入。
  final SessionInvite? invite;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late final _callsign = TextEditingController(
    text: widget.controller.callsign,
  );

  final _name = TextEditingController();
  late final _server = TextEditingController(
    text: _c.server ?? '${widget.lobby?.server ?? ''}',
  );
  late SessionInvite? _invite = widget.invite;
  bool _opening = false;
  bool _wasHost = false;

  RoomController get _c => widget.controller;
  bool get _hasCallsign => _callsign.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _c.tak.addListener(_hostChanged);
    _hostChanged();
  }

  /// 成為開場者時查詢是否已公開。
  void _hostChanged() {
    final host = _c.tak.room?.host ?? false;
    if (host && !_wasHost) unawaited(_c.refreshListed());
    _wasHost = host;
  }

  @override
  void dispose() {
    _c.tak.removeListener(_hostChanged);
    _callsign.dispose();
    _name.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final text = await widget.scanner(context);
    if (text == null || !mounted) return;
    await _c.enter(text, _callsign.text);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    await _c.enter(data?.text ?? '', _callsign.text);
  }

  Future<void> _join(SessionInvite i) async {
    if (await _c.join(i, _callsign.text) && mounted) {
      setState(() => _invite = null);
    }
  }

  Future<void> _open() async {
    final server = LobbyController.parseServer(_server.text);
    if (server == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).errLobbyServer)),
      );
      return;
    }
    await _c.open(server, _name.text, _callsign.text);
  }

  void _demo() {
    final t = AppLocalizations.of(context);
    unawaited(_c.startDemo(_callsign.text, () => t));
  }

  Future<void> _leave() async {
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.roomLeave),
        content: Text(
          _c.demo
              ? t.demoLeaveConfirm
              : _c.ticket?.key != null
              ? t.playLeaveConfirm
              : t.roomLeaveConfirm,
        ),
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
            children: _c.inside ? _inside(t) : _entry(t),
          ),
        ),
      ),
    );
  }

  static final _large = FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(kNexTakTouch),
  );
  static final _largeOutline = OutlinedButton.styleFrom(
    minimumSize: const Size.fromHeight(kNexTakTouch),
  );

  List<Widget> _entry(AppLocalizations t) {
    final idle = !_c.entering && !_c.waiting;
    final ready = idle && _hasCallsign;
    final invite = _invite;
    return [
      if (invite != null)
        Text(
          t.playJoinFrom(invite.server.host),
          key: const Key('session-invited'),
          style: Theme.of(context).textTheme.titleMedium,
        )
      else
        Text(t.roomJoinHint),
      const SizedBox(height: 20),
      TextField(
        key: const Key('room-callsign'),
        controller: _callsign,
        maxLength: 32,
        enabled: idle,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: t.roomCallsign,
          helperText: t.roomCallsignHint,
          counterText: '',
        ),
      ),
      const SizedBox(height: 20),
      ReadinessCard(device: widget.device, location: _c.tak.location),
      const SizedBox(height: 20),
      if (_c.errorCode case final code?) ...[
        _error(t, code),
        const SizedBox(height: 12),
      ],
      if (_c.waiting) ...[
        Text(t.playWaiting, key: const Key('session-waiting')),
        const SizedBox(height: 12),
        const LinearProgressIndicator(minHeight: 2),
        const SizedBox(height: 12),
        OutlinedButton(
          key: const Key('session-cancel-request'),
          onPressed: _c.cancelRequest,
          style: _largeOutline,
          child: Text(t.cancel),
        ),
      ] else if (invite != null) ...[
        FilledButton(
          key: const Key('session-join'),
          onPressed: ready ? () => unawaited(_join(invite)) : null,
          style: _large,
          child: Text(_c.entering ? t.roomEntering : t.playJoin),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: idle ? () => setState(() => _invite = null) : null,
          child: Text(t.cancel),
        ),
      ] else ...[
        FilledButton.icon(
          key: const Key('room-scan'),
          onPressed: ready ? () => unawaited(_scan()) : null,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(_c.entering ? t.roomEntering : t.roomScan),
          style: _large,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('session-paste'),
          onPressed: ready ? () => unawaited(_paste()) : null,
          icon: const Icon(Icons.content_paste),
          label: Text(t.playPaste),
          style: _largeOutline,
        ),
        const SizedBox(height: 8),
        if (!_opening)
          OutlinedButton.icon(
            key: const Key('session-new'),
            onPressed: ready ? () => setState(() => _opening = true) : null,
            icon: const Icon(Icons.add),
            label: Text(t.playNew),
            style: _largeOutline,
          )
        else
          _newSession(t, ready),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('session-demo'),
          onPressed: idle ? _demo : null,
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(kNexTakTouch),
          ),
          child: Text(t.demoStart),
        ),
      ],
      const SizedBox(height: 20),
      _note(invite == null && !_opening ? t.roomPrivacy : t.playPrivacy),
      if (_c.tak.active) _note(t.roomLastServer),
    ];
  }

  Widget _error(AppLocalizations t, String code) => Text(
    roomErrorMessage(t, code),
    key: const Key('room-error'),
    style: const TextStyle(color: NexTakColors.danger),
  );

  Widget _newSession(AppLocalizations t, bool ready) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('session-name'),
            controller: _name,
            autofocus: true,
            maxLength: 32,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: t.playName, counterText: ''),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('session-server'),
            controller: _server,
            autocorrect: false,
            keyboardType: TextInputType.url,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: t.playServer),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('session-open'),
            onPressed:
                ready &&
                    _name.text.trim().isNotEmpty &&
                    _server.text.trim().isNotEmpty
                ? () => unawaited(_open())
                : null,
            style: _large,
            child: Text(_c.entering ? t.playOpening : t.playOpen),
          ),
        ],
      ),
    ),
  );

  List<Widget> _inside(AppLocalizations t) {
    final ticket = _c.ticket;
    final tak = _c.tak;
    final room = tak.room;
    final online = tak.status == TakStatus.connected;
    final session = ticket?.key != null;
    return [
      if (_invite != null) ...[
        Text(
          t.playAlreadyInside,
          key: const Key('session-inside'),
          style: const TextStyle(color: NexTakColors.warn),
        ),
        const SizedBox(height: 12),
      ],
      Text(
        room?.name ?? ticket?.session ?? t.demoSession,
        key: const Key('room-name'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 16),
      if (ticket != null && ticket.venue.isNotEmpty)
        _row(t.roomVenue, ticket.venue),
      _row(t.roomCallsign, room?.callsign ?? _c.callsign),
      if (room != null) ...[
        if (!room.session)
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
      if (_c.errorCode case final code?) _error(t, code),
      if (session && (room?.host ?? false))
        HostPanel(
          controller: _c,
          device: widget.device,
          qrView: widget.qrView,
          lobby: widget.lobby,
        )
      else if (session && room?.state == 'standby')
        _note(t.playStandbyHint),
      if (room?.session ?? false) SessionMembers(controller: _c),
      const SizedBox(height: 20),
      if (_c.demo)
        _note(t.demoHint)
      else if (session)
        _note(t.playPrivacy)
      else ...[
        _note(t.roomPrivacy),
        _note(t.roomSideCleared),
      ],
      const SizedBox(height: 20),
      OutlinedButton(
        key: const Key('room-leave'),
        onPressed: () => unawaited(_leave()),
        style: _largeOutline,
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
