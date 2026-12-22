import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../exercise/exercise_page.dart' show QrView, barcodeQrView;
import '../l10n/app_localizations.dart';
import '../room/room_controller.dart';
import '../room/venue_api.dart';
import '../ui/hud.dart';
import '../ui/theme.dart';
import 'lobby_api.dart';
import 'lobby_controller.dart';
import 'lobby_widgets.dart';
import 'venue_edit_page.dart';

/// 場地管理：發碼、玩家、房間、報表。
class VenueAdminPage extends StatefulWidget {
  const VenueAdminPage({
    super.key,
    required this.lobby,
    required this.venueId,
    required this.room,
    this.qrView = barcodeQrView,
  });

  final LobbyController lobby;
  final String venueId;
  final RoomController room;
  final QrView qrView;

  @override
  State<VenueAdminPage> createState() => _VenueAdminPageState();
}

class _VenueAdminPageState extends State<VenueAdminPage> {
  static const _refreshEvery = Duration(seconds: 5);

  /// 登出後離開頁面前仍可能用到，所以保留建立時的用戶端。
  late final LobbyApi _api = widget.lobby.api!;
  Timer? _timer;
  List<VenueSession> _sessions = const [];
  String? _selected;
  SessionDetail? _detail;
  List<RoomPlayer> _players = const [];
  String? _errorCode;
  bool _loading = false;

  ManagedVenue? get _managed => widget.lobby.managed
      .where((m) => m.venue.id == widget.venueId)
      .firstOrNull;

  List<VenueSession> get _open => [
    for (final s in _sessions)
      if (!s.ended) s,
  ];

  VenueSession? get _session =>
      _open.where((s) => s.id == _selected).firstOrNull;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _timer = Timer.periodic(_refreshEvery, (_) {
      if (ModalRoute.of(context)?.isCurrent ?? true) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final sessions = await _api.sessions(widget.venueId);
      final open = sessions.where((s) => !s.ended);
      final id = open.any((s) => s.id == _selected)
          ? _selected
          : open.firstOrNull?.id;
      final detail = id == null ? null : await _api.session(id);
      final players = id == null || detail!.state == 'ended'
          ? const <RoomPlayer>[]
          : await _api.players(id);
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        // 讀取期間使用者可能換了房間；下一輪再讀新選的那間。
        if (_selected == null || _selected == id || _session == null) {
          _selected = id;
          _detail = detail;
          _players = players;
        }
        _errorCode = null;
      });
    } on RoomApiException catch (e) {
      if (mounted) setState(() => _errorCode = e.code);
    } finally {
      _loading = false;
    }
  }

  /// 執行後立即重新讀取。
  Future<bool> _do(Future<void> Function() action) async {
    final ok = await runVenueAction(context, action);
    if (mounted) await _load();
    return ok;
  }

  void _select(String id) {
    setState(() {
      _selected = id;
      _detail = null;
      _players = const [];
    });
    unawaited(_load());
  }

  void _push(Widget page) => unawaited(
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.lobby, widget.room]),
      builder: (context, _) {
        final m = _managed;
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Text(m?.venue.name ?? ''),
              actions: [
                if (m != null && m.owner) ...[
                  IconButton(
                    key: const Key('venue-staff'),
                    tooltip: t.venueStaff,
                    icon: const Icon(Icons.badge_outlined),
                    onPressed: () =>
                        _push(VenueStaffPage(api: _api, venue: m.venue)),
                  ),
                  IconButton(
                    key: const Key('venue-edit'),
                    tooltip: t.edit,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _push(
                      VenueEditPage(controller: widget.lobby, venue: m.venue),
                    ),
                  ),
                ],
              ],
              bottom: TabBar(
                tabs: [
                  Tab(text: t.venueTabCodes),
                  Tab(text: t.venueTabPlayers),
                  Tab(text: t.venueTabRooms),
                  Tab(text: t.venueTabReport),
                ],
              ),
            ),
            body: SafeArea(
              child: Column(
                children: [
                  if (m != null && !m.venue.verified)
                    _banner(t.venuePending, NexTakColors.warn),
                  if (_errorCode case final code?)
                    _banner(lobbyErrorMessage(t, code), NexTakColors.danger),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _withSession(
                          t,
                          (s) => _IssueTab(
                            key: ValueKey(s.id),
                            api: _api,
                            session: s,
                            qrView: widget.qrView,
                            onChanged: _load,
                          ),
                        ),
                        _withSession(t, (s) => _playersTab(t, s)),
                        _roomsTab(t),
                        _reportTab(t),
                      ],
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

  Widget _banner(String text, Color color) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Text(text, style: TextStyle(color: color)),
  );

  /// 上方選擇房間；沒有開放中的房間時提示先開房間。
  Widget _withSession(
    AppLocalizations t,
    Widget Function(VenueSession) builder,
  ) {
    final s = _session;
    if (s == null) {
      return Center(
        child: Text(
          t.venueNoSession,
          style: const TextStyle(color: NexTakColors.textDim),
        ),
      );
    }
    return Column(
      children: [
        if (_open.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final o in _open)
                    ButtonSegment(value: o.id, label: Text(o.name)),
                ],
                selected: {s.id},
                onSelectionChanged: (v) => _select(v.first),
              ),
            ),
          ),
        Expanded(child: builder(s)),
      ],
    );
  }

  // ---- 玩家 ----

  Widget _playersTab(AppLocalizations t, VenueSession s) {
    final sides = _detail?.sides ?? const <RoomSide>[];
    final players = _players.where((p) => !p.organizer).toList();
    final waiting = players.where((p) => p.side == null).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        FilledButton.icon(
          key: const Key('player-split'),
          onPressed: waiting.isEmpty
              ? null
              : () => unawaited(_suggest(s, sides, players)),
          icon: const Icon(Icons.call_split),
          label: Text(
            waiting.isEmpty && players.isNotEmpty
                ? t.playerSplitNone
                : t.playerSplit,
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(kNexTakTouch),
          ),
        ),
        if (players.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Text(
                t.playerNone,
                style: const TextStyle(color: NexTakColors.textDim),
              ),
            ),
          ),
        for (final (label, list) in [
          (t.roomNoSide, waiting),
          for (final side in sides)
            (side.name, players.where((p) => p.side == side.id).toList()),
        ])
          if (list.isNotEmpty) ...[
            SectionLabel('$label  ${list.length}'),
            for (final p in list)
              ListTile(
                key: Key('player-${p.id}'),
                title: Text(p.name),
                subtitle: p.online ? null : Text(t.playerOffline),
                trailing: const Icon(Icons.more_vert),
                onTap: () => unawaited(_playerActions(s, sides, p)),
              ),
          ],
      ],
    );
  }

  Future<void> _suggest(
    VenueSession s,
    List<RoomSide> sides,
    List<RoomPlayer> players,
  ) async {
    Map<String, String?>? plan;
    final ok = await runVenueAction(
      context,
      () async => plan = await _api.suggestion(s.id),
    );
    if (!ok || !mounted || plan!.isEmpty) return;
    final apply = await showDialog<Map<String, String?>>(
      context: context,
      builder: (_) => _SplitDialog(plan: plan!, sides: sides, players: players),
    );
    if (apply != null && mounted) await _do(() => _api.assign(s.id, apply));
  }

  Future<void> _playerActions(
    VenueSession s,
    List<RoomSide> sides,
    RoomPlayer p,
  ) async {
    final t = AppLocalizations.of(context);
    final action = await showModalBottomSheet<Future<void> Function()>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(p.name)),
            for (final side in sides)
              if (side.id != p.side)
                ListTile(
                  key: Key('move-${side.id}'),
                  leading: const Icon(Icons.swap_horiz),
                  title: Text(t.playerMove(side.name)),
                  onTap: () => Navigator.pop(
                    c,
                    () => _do(() => _api.assign(s.id, {p.id: side.id})),
                  ),
                ),
            ListTile(
              key: const Key('player-reissue'),
              leading: const Icon(Icons.phonelink_setup),
              title: Text(t.codeReissue),
              onTap: () => Navigator.pop(c, () => _reissue(s, p)),
            ),
            ListTile(
              key: const Key('player-remove'),
              leading: const Icon(
                Icons.person_remove_outlined,
                color: NexTakColors.danger,
              ),
              title: Text(t.playerRemove),
              onTap: () => Navigator.pop(c, () async {
                final ok = await confirmAction(
                  context,
                  title: t.playerRemove,
                  body: t.playerRemoveConfirm,
                );
                if (ok) await _do(() => _api.removePlayer(s.id, p.id));
              }),
            ),
          ],
        ),
      ),
    );
    if (action != null && mounted) await action();
  }

  Future<void> _reissue(VenueSession s, RoomPlayer p) async {
    final t = AppLocalizations.of(context);
    IssuedCode? code;
    final ok = await runVenueAction(
      context,
      () async => code = await _api.reissue(s.id, p.id),
    );
    if (!ok || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(p.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            widget.qrView(code!.url),
            const SizedBox(height: 16),
            Text(t.codeReissueHint),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
        ],
      ),
    );
  }

  // ---- 房間 ----

  Widget _roomsTab(AppLocalizations t) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      for (final s in _open)
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: s.id == _selected && _detail != null
              ? _roomCard(t, s, _detail!)
              : ListTile(
                  key: Key('session-${s.id}'),
                  title: Text(s.name),
                  trailing: const Icon(Icons.expand_more),
                  onTap: () => _select(s.id),
                ),
        ),
      OutlinedButton.icon(
        key: const Key('session-new'),
        onPressed: _managed?.venue.verified ?? false
            ? () => unawaited(_newSession())
            : null,
        icon: const Icon(Icons.add),
        label: Text(t.sessionNew),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(kNexTakTouch),
        ),
      ),
    ],
  );

  Widget _roomCard(AppLocalizations t, VenueSession s, SessionDetail d) {
    final active = d.state == 'active';
    final busy = widget.room.ticket != null;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RoomRow(
            name: s.name,
            state: d.state,
            players: d.players,
            capacity: s.capacity,
          ),
          const SizedBox(height: 12),
          if (d.state != 'ended') ...[
            FilledButton(
              key: const Key('session-state'),
              onPressed: () => unawaited(
                _do(() => _api.setState(s.id, active ? 'standby' : 'active')),
              ),
              child: Text(active ? t.sessionPause : t.sessionStart),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('session-organize'),
              onPressed: busy ? null : () => unawaited(_organize(s)),
              child: Text(busy ? t.sessionInRoom : t.sessionOrganize),
            ),
            const SizedBox(height: 8),
          ],
          TextButton(
            key: const Key('session-end'),
            onPressed: () => unawaited(_end(s)),
            style: TextButton.styleFrom(foregroundColor: NexTakColors.danger),
            child: Text(t.sessionEnd),
          ),
        ],
      ),
    );
  }

  Future<void> _organize(VenueSession s) async {
    final venue = _managed?.venue.name ?? '';
    final ok = await runVenueAction(
      context,
      () async => widget.room.enterAs(await _api.organize(s.id, venue)),
    );
    if (ok && mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  Future<void> _end(VenueSession s) async {
    final t = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: t.sessionEnd,
      body: t.sessionEndConfirm,
    );
    if (ok && mounted) await _do(() => _api.setState(s.id, 'ended'));
  }

  Future<void> _newSession() async {
    final input = await showDialog<_SessionInput>(
      context: context,
      builder: (_) => const _SessionDialog(),
    );
    if (input == null || !mounted) return;
    await _do(
      () => _api.createSession(
        widget.venueId,
        name: input.name,
        capacity: input.capacity,
        sides: input.sides,
      ),
    );
  }

  // ---- 報表 ----

  Widget _reportTab(AppLocalizations t) {
    final l = MaterialLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(t.reportHint, style: const TextStyle(color: NexTakColors.textDim)),
        for (final s in _sessions) ...[
          SectionLabel(
            '${l.formatShortDate(s.createdAt.toLocal())}  ${s.name}',
          ),
          Row(
            children: [
              for (final (label, n) in [
                (t.reportIssued, s.counts.issued),
                (t.codeEntered, s.counts.entered),
                (t.reportVoided, s.counts.voided),
                (t.reportWaiting, s.counts.waiting),
              ])
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '$n',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontFeatures: kTabular),
                      ),
                      Text(
                        label,
                        style: const TextStyle(color: NexTakColors.textDim),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 發碼：顯示一張 QR Code，用掉後自動換下一張。
class _IssueTab extends StatefulWidget {
  const _IssueTab({
    super.key,
    required this.api,
    required this.session,
    required this.qrView,
    required this.onChanged,
  });

  final LobbyApi api;
  final VenueSession session;
  final QrView qrView;
  final Future<void> Function() onChanged;

  @override
  State<_IssueTab> createState() => _IssueTabState();
}

class _IssueTabState extends State<_IssueTab>
    with AutomaticKeepAliveClientMixin {
  static const _checkEvery = Duration(seconds: 2);

  Timer? _timer;
  IssuedCode? _code;
  Future<void>? _running;
  String? _errorCode;

  /// 切到其他分頁時繼續保留目前這張碼。
  @override
  bool get wantKeepAlive => _code != null;

  @override
  void dispose() {
    _timer?.cancel();
    // 沒用掉的碼會占名額，離開時作廢；已用掉的碼不受影響。
    if (_code case final c?) unawaited(_voidQuietly(c));
    super.dispose();
  }

  Future<void> _voidQuietly(IssuedCode c) async {
    try {
      await widget.api.voidCode(widget.session.id, c.id);
    } on RoomApiException {
      // 已用掉、或離線：未使用的碼會自行到期。
    }
  }

  /// 依序執行：按鈕碰上定時檢查時等它結束，不會漏掉這次點按。
  Future<void> _run(Future<void> Function() action) async {
    while (_running != null) {
      await _running;
    }
    if (!mounted) return;
    await (_running = _guard(action));
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
      _errorCode = null;
    } on RoomApiException catch (e) {
      _errorCode = e.code;
    } finally {
      _running = null;
      if (mounted) {
        setState(() {});
        updateKeepAlive();
      }
    }
  }

  Future<void> _issue() async {
    _code = null;
    final c = await widget.api.issue(widget.session.id);
    if (!mounted) return _voidQuietly(c);
    _code = c;
    _timer ??= Timer.periodic(_checkEvery, (_) {
      if (_running == null) unawaited(_run(_check));
    });
  }

  Future<void> _check() async {
    final c = _code;
    if (c == null || !await widget.api.codeUsed(widget.session.id, c.id)) {
      return;
    }
    // 這張已用掉，先收起來：名額滿時不能繼續顯示失效的碼。
    _code = null;
    unawaited(widget.onChanged());
    if (mounted) await _issue();
  }

  Future<void> _replace() async {
    if (_code case final c?) await _voidQuietly(c);
    await _issue();
  }

  Future<void> _stop() async {
    _timer?.cancel();
    _timer = null;
    final c = _code;
    _code = null;
    if (c != null) await _voidQuietly(c);
    unawaited(widget.onChanged());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = AppLocalizations.of(context);
    final c = _code;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          '${t.codeEntered}  ${widget.session.counts.entered} / '
          '${widget.session.capacity}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontFeatures: kTabular),
        ),
        const SizedBox(height: 20),
        if (c != null) ...[
          Center(
            child: KeyedSubtree(
              key: ValueKey('code-${c.id}'),
              child: widget.qrView(c.url),
            ),
          ),
          const SizedBox(height: 16),
          Text(t.codeHint, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          OutlinedButton(
            key: const Key('code-replace'),
            onPressed: () => unawaited(_run(_replace)),
            child: Text(t.codeReplace),
          ),
          TextButton(
            key: const Key('code-stop'),
            onPressed: () => unawaited(_run(_stop)),
            child: Text(t.codeStop),
          ),
        ] else
          FilledButton.icon(
            key: const Key('code-start'),
            onPressed: () => unawaited(_run(_issue)),
            icon: const Icon(Icons.qr_code_2),
            label: Text(t.codeStart),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(kNexTakTouch),
            ),
          ),
        if (_errorCode case final code?)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              lobbyErrorMessage(t, code),
              key: const Key('code-error'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: NexTakColors.danger),
            ),
          ),
      ],
    );
  }
}

/// 建議的分隊；可逐一調整後套用。
class _SplitDialog extends StatefulWidget {
  const _SplitDialog({
    required this.plan,
    required this.sides,
    required this.players,
  });

  final Map<String, String?> plan;
  final List<RoomSide> sides;
  final List<RoomPlayer> players;

  @override
  State<_SplitDialog> createState() => _SplitDialogState();
}

class _SplitDialogState extends State<_SplitDialog> {
  late final Map<String, String?> _plan = Map.of(widget.plan);

  void _next(String player) {
    final ids = [for (final s in widget.sides) s.id];
    if (ids.isEmpty) return;
    final i = ids.indexOf(_plan[player] ?? '');
    setState(() => _plan[player] = ids[(i + 1) % ids.length]);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final names = {for (final p in widget.players) p.id: p.name};
    // 套用後各隊的總人數。
    int total(String side) => widget.players
        .where((p) => (_plan.containsKey(p.id) ? _plan[p.id] : p.side) == side)
        .length;
    return AlertDialog(
      title: Text(t.playerSplitTitle),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(t.playerSplitHint),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              children: [
                for (final s in widget.sides)
                  Text(
                    '${s.name} ${total(s.id)}',
                    key: Key('split-total-${s.id}'),
                    style: const TextStyle(color: NexTakColors.accent),
                  ),
              ],
            ),
            for (final id in _plan.keys)
              ListTile(
                key: Key('split-$id'),
                contentPadding: EdgeInsets.zero,
                title: Text(names[id] ?? '—'),
                trailing: Text(
                  widget.sides
                          .where((s) => s.id == _plan[id])
                          .firstOrNull
                          ?.name ??
                      t.roomNoSide,
                ),
                onTap: () => _next(id),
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
          key: const Key('split-apply'),
          onPressed: () => Navigator.pop(context, _plan),
          child: Text(t.playerApply),
        ),
      ],
    );
  }
}

typedef _SessionInput = ({String name, int capacity, List<String> sides});

class _SessionDialog extends StatefulWidget {
  const _SessionDialog();

  @override
  State<_SessionDialog> createState() => _SessionDialogState();
}

class _SessionDialogState extends State<_SessionDialog> {
  final _name = TextEditingController();
  final _capacity = TextEditingController(text: '40');
  TextEditingController? _sides;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sides ??= TextEditingController(
      text: AppLocalizations.of(context).sessionSidesDefault,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _capacity.dispose();
    _sides?.dispose();
    super.dispose();
  }

  _SessionInput? get _input {
    final name = _name.text.trim();
    final capacity = int.tryParse(_capacity.text.trim()) ?? 0;
    final sides = [
      for (final s in _sides!.text.split(RegExp('[,，、]')))
        if (s.trim().isNotEmpty) s.trim(),
    ];
    if (name.isEmpty || capacity < 1 || capacity > 500) return null;
    if (sides.isEmpty || sides.length > 8) return null;
    if (sides.toSet().length != sides.length) return null;
    return (name: name, capacity: capacity, sides: sides);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final input = _input;
    return AlertDialog(
      title: Text(t.sessionNew),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('session-name'),
              controller: _name,
              maxLength: 60,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: t.sessionName,
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('session-capacity'),
              controller: _capacity,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: t.sessionCapacity,
                helperText: '1–500',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('session-sides'),
              controller: _sides,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: t.sessionSides),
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
          key: const Key('session-create'),
          onPressed: input == null ? null : () => Navigator.pop(context, input),
          child: Text(t.sessionNew),
        ),
      ],
    );
  }
}
