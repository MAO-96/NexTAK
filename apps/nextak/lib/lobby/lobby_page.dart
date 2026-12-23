import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/nextak_map.dart';
import '../room/room_controller.dart';
import '../ui/hud.dart';
import '../ui/theme.dart';
import 'lobby_api.dart';
import 'lobby_controller.dart';
import 'lobby_widgets.dart';
import 'venue_admin_page.dart';
import 'venue_edit_page.dart';

/// 大廳：場地清單或地圖，以及自己管理的場地。
class LobbyPage extends StatefulWidget {
  const LobbyPage({
    super.key,
    required this.controller,
    required this.room,
    required this.mapStyle,
    this.onNavigate,
    this.onOpenRoom,
  });

  final LobbyController controller;
  final RoomController room;
  final String mapStyle;

  /// 開始導航到場地；null 時不顯示導航。
  final void Function(double lat, double lon)? onNavigate;

  /// 開啟房間頁（顯示申請加入的進度）。
  final VoidCallback? onOpenRoom;

  @override
  State<LobbyPage> createState() => _LobbyPageState();
}

class _LobbyPageState extends State<LobbyPage> {
  static const _refreshEvery = Duration(seconds: 30);
  Timer? _timer;
  bool _showMap = false;
  NexTakMapController? _map;

  LobbyController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (_c.api != null) unawaited(_c.refresh());
    _timer = Timer.periodic(_refreshEvery, (_) {
      // 被其他頁面蓋住時不更新，節省流量。
      if (_c.api != null && (ModalRoute.of(context)?.isCurrent ?? true)) {
        unawaited(_c.refresh());
      }
    });
    _c.addListener(_syncMap);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.removeListener(_syncMap);
    super.dispose();
  }

  void _syncMap() {
    final map = _map;
    if (map == null || !_showMap) return;
    unawaited(
      map.setUnits([
        for (final v in _c.venues)
          if (v.venue case Venue(:final lat?, :final lon?))
            MapUnit(
              id: v.venue.id,
              lat: lat,
              lon: lon,
              label: v.venue.name,
              kind: MapUnitKind.marker,
            ),
      ]),
    );
  }

  void _push(Widget page) => unawaited(
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
  );

  void _openVenue(LobbyVenue v) =>
      _push(VenuePage(venue: v, onNavigate: widget.onNavigate));

  /// 申請加入玩家自辦的公開場次；同意後由房間頁接手。
  Future<void> _requestJoin(PlayerSession s) async {
    final t = AppLocalizations.of(context);
    final server = LobbyController.parseServer(s.server);
    if (server == null) return;
    if (widget.room.inside) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.lobbyLeaveRoomFirst)));
      return;
    }
    final ok = await confirmAction(
      context,
      title: t.lobbyRequestJoin,
      body: '${s.info.name}\n\n${t.lobbyRequestJoinHint}',
    );
    if (!ok) return;
    final name = widget.room.callsign;
    unawaited(
      widget.room.requestJoin(
        server,
        s.room,
        name.isEmpty ? _c.account?.callsign ?? '' : name,
      ),
    );
    widget.onOpenRoom?.call();
  }

  Future<void> _deleteAccount() async {
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: t.lobbyDeleteAccount,
      body: t.lobbyDeleteAccountConfirm,
    );
    if (ok) await _c.deleteAccount();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        if (_c.api == null) {
          return Scaffold(
            appBar: AppBar(title: Text(t.lobby)),
            body: _SignInForm(controller: _c),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(t.lobby),
            actions: [
              IconButton(
                key: const Key('lobby-view'),
                tooltip: _showMap ? t.lobbyList : t.lobbyMap,
                icon: Icon(_showMap ? Icons.list : Icons.map_outlined),
                onPressed: () => setState(() {
                  _showMap = !_showMap;
                  _map = null;
                }),
              ),
              IconButton(
                key: const Key('lobby-refresh'),
                tooltip: t.lobbyRefresh,
                icon: const Icon(Icons.refresh),
                onPressed: _c.busy ? null : () => unawaited(_c.refresh()),
              ),
              PopupMenuButton<VoidCallback>(
                key: const Key('lobby-menu'),
                onSelected: (f) => f(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: () => _push(VenueEditPage(controller: _c)),
                    child: Text(t.lobbyAddVenue),
                  ),
                  PopupMenuItem(
                    value: () => unawaited(_c.signOut()),
                    child: Text(t.lobbySignOut),
                  ),
                  PopupMenuItem(
                    value: () => unawaited(_deleteAccount()),
                    child: Text(t.lobbyDeleteAccount),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (_c.errorCode case final code?)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      lobbyErrorMessage(t, code),
                      style: const TextStyle(color: NexTakColors.danger),
                    ),
                  ),
                Expanded(child: _showMap ? _mapView() : _list(t)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _mapView() => NexTakMap(
    style: widget.mapStyle,
    onReady: (m) {
      _map = m;
      _syncMap();
      for (final v in _c.venues) {
        if (v.venue case Venue(:final lat?, :final lon?)) {
          unawaited(m.moveTo(lat, lon, zoom: 9));
          break;
        }
      }
    },
    onUnitTap: (id) {
      final v = _c.venues.where((v) => v.venue.id == id).firstOrNull;
      if (v != null) _openVenue(v);
    },
  );

  Widget _list(AppLocalizations t) => RefreshIndicator(
    onRefresh: _c.refresh,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (_c.managed.isNotEmpty) ...[
          SectionLabel(t.lobbyMyVenues),
          for (final m in _c.managed)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: Key('managed-${m.venue.id}'),
                title: Text(m.venue.name),
                subtitle: Text(
                  !m.venue.verified
                      ? t.venuePending
                      : m.owner
                      ? t.venueOwner
                      : t.venueStaff,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(
                  VenueAdminPage(
                    lobby: _c,
                    venueId: m.venue.id,
                    room: widget.room,
                  ),
                ),
              ),
            ),
          SectionLabel(t.lobby),
        ],
        if (_c.venues.isEmpty && _c.playerSessions.isEmpty && !_c.busy)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                t.lobbyEmpty,
                style: const TextStyle(color: NexTakColors.textDim),
              ),
            ),
          ),
        for (final v in _c.venues)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('venue-${v.venue.id}'),
              onTap: () => _openVenue(v),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.venue.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (v.venue.area.isNotEmpty)
                      Text(
                        v.venue.area,
                        style: const TextStyle(color: NexTakColors.textDim),
                      ),
                    const SizedBox(height: 8),
                    _rooms(t, v.rooms),
                  ],
                ),
              ),
            ),
          ),
        if (_c.playerSessions.isNotEmpty) ...[
          SectionLabel(t.lobbyPlayerSessions),
          for (final s in _c.playerSessions)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('player-session-${s.room}'),
                onTap: () => unawaited(_requestJoin(s)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: RoomRow(
                    name: s.info.name,
                    state: s.info.state,
                    players: s.info.players,
                    capacity: s.info.capacity,
                  ),
                ),
              ),
            ),
        ],
      ],
    ),
  );
}

Widget _rooms(AppLocalizations t, List<LobbyRoom> rooms) => rooms.isEmpty
    ? Text(t.lobbyNoRooms, style: const TextStyle(color: NexTakColors.textDim))
    : Column(
        children: [
          for (final r in rooms)
            RoomRow(
              name: r.name,
              state: r.state,
              players: r.players,
              capacity: r.capacity,
            ),
        ],
      );

/// 場地介紹。
class VenuePage extends StatelessWidget {
  const VenuePage({super.key, required this.venue, this.onNavigate});

  final LobbyVenue venue;
  final void Function(double lat, double lon)? onNavigate;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final v = venue.venue;
    return Scaffold(
      appBar: AppBar(title: Text(v.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (v.area.isNotEmpty) Text(v.area),
            SectionLabel(t.venueRooms),
            _rooms(t, venue.rooms),
            const SizedBox(height: 4),
            Text(
              t.lobbyScanHint,
              style: const TextStyle(color: NexTakColors.textDim),
            ),
            for (final (label, text) in [
              (t.venueFee, v.fee),
              (t.venueIntro, v.intro),
              (t.venueRules, v.rules),
            ])
              if (text.isNotEmpty) ...[SectionLabel(label), Text(text)],
            if ((v.lat, v.lon, onNavigate) case (
              final lat?,
              final lon?,
              final go?,
            )) ...[
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('venue-navigate'),
                onPressed: () {
                  Navigator.popUntil(context, (r) => r.isFirst);
                  go(lat, lon);
                },
                icon: const Icon(Icons.navigation_outlined),
                label: Text(t.venueNavigate),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(kNexTakTouch),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SignInForm extends StatefulWidget {
  const _SignInForm({required this.controller});

  final LobbyController controller;

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  late final _server = TextEditingController(
    text: widget.controller.server?.toString() ?? '',
  );
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _callsign = TextEditingController();
  bool _register = false;

  @override
  void dispose() {
    for (final c in [_server, _login, _password, _callsign]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready =>
      _server.text.trim().isNotEmpty &&
      _login.text.trim().length >= 3 &&
      _password.text.length >= (_register ? 10 : 1) &&
      (!_register || _callsign.text.trim().isNotEmpty);

  Future<void> _submit() => widget.controller.signIn(
    _server.text,
    _login.text,
    _password.text,
    callsign: _register ? _callsign.text : null,
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final busy = widget.controller.busy;
    Widget field(
      String key,
      TextEditingController c,
      String label, {
      String? helper,
      bool secret = false,
      TextInputType? type,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        key: Key(key),
        controller: c,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: type,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, helperText: helper),
      ),
    );
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(t.lobbyIntro),
          const SizedBox(height: 20),
          field(
            'lobby-server',
            _server,
            t.lobbyServer,
            type: TextInputType.url,
          ),
          field(
            'lobby-login',
            _login,
            t.lobbyLogin,
            helper: _register ? t.lobbyLoginHint : null,
          ),
          field(
            'lobby-password',
            _password,
            t.lobbyPassword,
            helper: _register ? t.lobbyPasswordHint : null,
            secret: true,
          ),
          if (_register) field('lobby-callsign', _callsign, t.roomCallsign),
          if (widget.controller.errorCode case final code?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                lobbyErrorMessage(t, code),
                key: const Key('lobby-error'),
                style: const TextStyle(color: NexTakColors.danger),
              ),
            ),
          FilledButton(
            key: const Key('lobby-submit'),
            onPressed: busy || !_ready ? null : () => unawaited(_submit()),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(kNexTakTouch),
            ),
            child: Text(_register ? t.lobbyRegister : t.lobbySignIn),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('lobby-mode'),
            onPressed: () => setState(() => _register = !_register),
            child: Text(_register ? t.lobbyHaveAccount : t.lobbyRegister),
          ),
        ],
      ),
    );
  }
}
