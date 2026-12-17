import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'chat/chat_hub.dart';
import 'core/core_bridge.dart';
import 'core/cot_errors.dart';
import 'exercise/exercise_controller.dart';
import 'exercise/exercise_page.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale.dart';
import 'map/basemap_sheet.dart';
import 'map/map_config.dart';
import 'map/map_services.dart';
import 'map/nextak_map.dart';
import 'map/offline/offline_page.dart';
import 'markers/marker_controller.dart';
import 'markers/marker_editor.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_page.dart';
import 'nav/nav_controller.dart';
import 'nav/nav_page.dart';
import 'nav/nav_panel.dart';
import 'nav/nav_text.dart';
import 'nav/route_bridge.dart';
import 'nav/routing_data.dart';
import 'settings/settings_page.dart';
import 'tak/chat_page.dart';
import 'tak/tak_controller.dart';
import 'tak/tak_server_page.dart';
import 'tak/team.dart';
import 'update/update_controller.dart';
import 'update/update_page.dart';

/// 主畫面：地圖（可換底圖、匯入、離線下載）、TAK Server 與 Meshtastic 連線、聊天、CoT 編解碼測試。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.core,
    required this.maps,
    required this.locale,
    this.markers,
    this.tak,
    this.mesh,
    this.nav,
    this.routingData,
    this.updates,
    this.exercise,
  });

  final CoreBridge core;
  final MapServices maps;
  final LocaleController locale;

  /// 自己放的標記；null 時不能放標記（測試用）。
  final MarkerController? markers;

  /// TAK Server 連線；null 時不顯示 TAK 功能（測試用）。
  final TakController? tak;

  /// Meshtastic 電台；null 時不顯示 Mesh 功能（測試用）。
  final MeshController? mesh;

  /// 導航；null 時不顯示導航功能（測試用）。
  final NavController? nav;
  final RoutingDataController? routingData;

  /// App 內更新；null 時不顯示（測試用）。
  final UpdateController? updates;

  /// 演練「倒地與救援」；null 時不顯示（測試用）。
  final ExerciseController? exercise;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NexTakMapController? _map;
  ChatHub? _chat;
  String? _lastXml;

  /// CoT 測試失敗時的核心錯誤碼（顯示時才依目前語言轉成訊息）。
  String? _errorCode;
  bool _mismatch = false;

  @override
  void initState() {
    super.initState();
    widget.tak?.addListener(_syncUnits);
    widget.mesh?.addListener(_syncUnits);
    widget.nav?.addListener(_onNav);
    widget.markers?.addListener(_syncUnits);
    widget.exercise?.addListener(_syncUnits);
    final hubs = <ChatHub>[?widget.tak, ?widget.mesh];
    _chat = switch (hubs.length) {
      0 => null,
      1 => hubs.single,
      _ => CombinedChat(hubs),
    };
    if (widget.updates != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
    }
  }

  /// 啟動時檢查新版；有新版才跳提示，離線或失敗不打擾。
  Future<void> _checkUpdate() async {
    final updates = widget.updates;
    if (updates == null) return;
    if (await updates.checkOnLaunch() && mounted) {
      await showUpdatePrompt(context, updates);
    }
  }

  @override
  void dispose() {
    widget.tak?.removeListener(_syncUnits);
    widget.mesh?.removeListener(_syncUnits);
    widget.nav?.removeListener(_onNav);
    widget.markers?.removeListener(_syncUnits);
    widget.exercise?.removeListener(_syncUnits);
    if (_chat case final CombinedChat c) c.dispose();
    super.dispose();
  }

  /// 把 TAK Server 與 Mesh 收到的單位、自己的位置畫到地圖上（同一 uid 以較新的來源為準）。
  void _syncUnits() {
    final tak = widget.tak;
    final mesh = widget.mesh;
    final map = _map;
    if (map == null) return;
    final nav = widget.nav;
    final fix =
        (tak?.active == true ? tak?.fix : null) ??
        (mesh?.active == true ? mesh?.fix : null) ??
        nav?.fix;
    final dest = nav?.active == true ? nav?.destination : null;
    final units = {
      for (final u in [...?mesh?.units, ...?tak?.units]) u.uid: u,
    };
    map.setUnits([
      if (fix != null)
        MapUnit(
          id: '__self',
          lat: fix.lat,
          lon: fix.lon,
          label: tak?.settings?.callsign ?? '',
          kind: MapUnitKind.self,
        ),
      for (final u in units.values)
        MapUnit(
          id: u.uid,
          lat: u.lat,
          lon: u.lon,
          label: _withCasualty(u.uid, u.callsign),
          kind: u.isContact ? MapUnitKind.contact : MapUnitKind.marker,
          color: u.isContact ? teamColorHex(u.team) : markerColorHex(u.cotType),
        ),
      for (final m in [...?widget.markers?.markers])
        MapUnit(
          id: '$_ownMarkerPrefix${m.uid}',
          lat: m.lat,
          lon: m.lon,
          label: m.name,
          kind: MapUnitKind.marker,
          color: markerColorHex(markerCotType(m.affiliation)),
        ),
      if (dest != null)
        MapUnit(
          id: '__destination',
          lat: dest.lat,
          lon: dest.lon,
          label: '',
          kind: MapUnitKind.destination,
        ),
    ]);
    _syncRoutes();
  }

  static const _ownMarkerPrefix = 'own-marker:';

  /// 演練中倒地、救援中、陣亡的隊友在名稱後加註。
  String _withCasualty(String uid, String label) {
    final s = widget.exercise?.others[uid];
    if (s == null || s == CasualtyStateDto.alive || !mounted) return label;
    return '$label (${casualtyLabel(AppLocalizations.of(context), s)})';
  }

  Map<String, String> _contactNames() => {
    for (final u in [...?widget.mesh?.units, ...?widget.tak?.units])
      if (u.isContact) u.uid: u.callsign,
  };

  /// 點選地圖上的圓點：自己的標記可編輯、刪除；其他人顯示名稱與隊伍或備註。
  void _onUnitTap(String id) {
    if (id.startsWith(_ownMarkerPrefix)) {
      final m = widget.markers?.byUid(id.substring(_ownMarkerPrefix.length));
      if (m != null) unawaited(_showOwnMarker(m));
      return;
    }
    final t = AppLocalizations.of(context);
    final unit = {
      for (final u in [...?widget.mesh?.units, ...?widget.tak?.units]) u.uid: u,
    }[id];
    final label = id == '__self'
        ? (widget.tak?.settings?.callsign ?? '')
        : unit?.callsign ?? '';
    if (label.isEmpty) return;
    final extra = unit == null
        ? null
        : unit.isContact && unit.team != null
        ? t.unitTeamRole(
            teamColorLabel(t, unit.team!),
            teamRoleLabel(t, unit.role ?? defaultRole),
          )
        : unit.remarks;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(extra == null ? label : '$label\n$extra')),
    );
  }

  Future<void> _showOwnMarker(MapMarkerDto m) async {
    final markers = widget.markers!;
    final t = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(m.name),
              subtitle: Text(
                [
                  affiliationLabel(t, m.affiliation),
                  if (m.remarks.isNotEmpty) m.remarks,
                  if (m.creatorCallsign.isNotEmpty)
                    t.markerBy(m.creatorCallsign),
                ].join('\n'),
              ),
            ),
            ListTile(
              key: const Key('marker-edit'),
              leading: const Icon(Icons.edit),
              title: Text(t.markerEdit),
              onTap: () => Navigator.pop(c, 'edit'),
            ),
            if (widget.nav != null)
              ListTile(
                key: const Key('marker-nav'),
                leading: const Icon(Icons.directions),
                title: Text(t.navHere),
                onTap: () => Navigator.pop(c, 'nav'),
              ),
            ListTile(
              key: const Key('marker-delete'),
              leading: const Icon(Icons.delete_outline),
              title: Text(t.delete),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'edit':
        final e = await showMarkerEditor(
          context,
          title: t.markerEdit,
          name: m.name,
          affiliation: m.affiliation,
          remarks: m.remarks,
        );
        if (e != null) {
          await markers.update(
            m.uid,
            name: e.name,
            affiliation: e.affiliation,
            remarks: e.remarks,
          );
        }
      case 'nav':
        await _chooseNavMode(m.lat, m.lon);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            content: Text(t.markerDeleteConfirm(m.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(t.cancel),
              ),
              FilledButton(
                key: const Key('marker-delete-confirm'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(t.delete),
              ),
            ],
          ),
        );
        if (ok == true) await markers.delete(m.uid);
    }
  }

  Future<void> _addMarker(double lat, double lon) async {
    final markers = widget.markers;
    if (markers == null) return;
    final t = AppLocalizations.of(context);
    final callsign = widget.tak?.settings?.callsign ?? '';
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final e = await showMarkerEditor(
      context,
      title: t.markerNew,
      name: callsign.isEmpty ? 'M.$stamp' : '$callsign.$stamp',
    );
    if (e == null) return;
    await markers.add(
      name: e.name,
      affiliation: e.affiliation,
      lat: lat,
      lon: lon,
      remarks: e.remarks,
    );
    if (!mounted) return;
    final shared =
        (widget.tak?.active ?? false) || (widget.mesh?.active ?? false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(shared ? t.markerShared : t.markerLocalOnly)),
    );
  }

  /// 隊友分享的路線（TAK Server 優先，同一 uid 只畫一次）。
  Map<String, SharedRouteDto> get _teamRoutes => {
    for (final r in [...?widget.mesh?.routes, ...?widget.tak?.routes]) r.uid: r,
  };

  void _syncRoutes() {
    final map = _map;
    if (map == null) return;
    final own = widget.nav?.route;
    map.setRoutes([
      if (own != null)
        MapRoute(
          id: '__own',
          points: [for (final p in own.points) (p.lat, p.lon)],
          kind: MapRouteKind.own,
        ),
      for (final r in _teamRoutes.values)
        MapRoute(
          id: r.uid,
          points: [for (final p in r.points) (p.lat, p.lon)],
          kind: MapRouteKind.team,
        ),
    ]);
  }

  void _onNav() {
    _syncUnits();
    final nav = widget.nav;
    final p = nav?.progress;
    if (nav?.phase == NavPhase.navigating && p != null) {
      _map?.moveTo(p.snapped.lat, p.snapped.lon);
    }
  }

  void _showTeamRoute(String id) {
    final r = _teamRoutes[id];
    if (r == null) return;
    final t = AppLocalizations.of(context);
    final name = r.ownerCallsign.isNotEmpty ? r.ownerCallsign : r.name;
    final eta = r.etaMs;
    final left = r.remainingM;
    final text = eta == null || left == null
        ? t.teamRouteNoProgress(name)
        : t.teamRouteInfo(
            name,
            TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(eta))
                .format(context),
            distanceText(t, left),
          );
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// 長按地圖：放標記，或導航到這裡。
  Future<void> _onLongPress(double lat, double lon) async {
    final nav = widget.nav;
    final markers = widget.markers;
    if (nav == null && markers == null) return;
    final t = AppLocalizations.of(context);
    final choice = await showModalBottomSheet<Object>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}',
              ),
            ),
            if (markers != null)
              ListTile(
                key: const Key('add-marker'),
                leading: const Icon(Icons.add_location_alt),
                title: Text(t.markerAddHere),
                onTap: () => Navigator.pop(c, 'marker'),
              ),
            if (nav != null) ...[
              ListTile(
                key: const Key('nav-here-drive'),
                leading: const Icon(Icons.directions_car),
                title: Text(t.navHereDrive),
                onTap: () => Navigator.pop(c, TravelModeDto.drive),
              ),
              ListTile(
                key: const Key('nav-here-walk'),
                leading: const Icon(Icons.directions_walk),
                title: Text(t.navHereWalk),
                onTap: () => Navigator.pop(c, TravelModeDto.walk),
              ),
            ],
          ],
        ),
      ),
    );
    switch (choice) {
      case 'marker':
        await _addMarker(lat, lon);
      case final TravelModeDto mode:
        await nav?.planTo(
          GeoPointDto(lat: lat, lon: lon),
          mode: mode,
        );
    }
  }

  Future<void> _chooseNavMode(double lat, double lon) async {
    final nav = widget.nav;
    if (nav == null) return;
    final t = AppLocalizations.of(context);
    final mode = await showModalBottomSheet<TravelModeDto>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.directions_car),
              title: Text(t.navModeDrive),
              onTap: () => Navigator.pop(c, TravelModeDto.drive),
            ),
            ListTile(
              leading: const Icon(Icons.directions_walk),
              title: Text(t.navModeWalk),
              onTap: () => Navigator.pop(c, TravelModeDto.walk),
            ),
          ],
        ),
      ),
    );
    if (mode != null) {
      await nav.planTo(
        GeoPointDto(lat: lat, lon: lon),
        mode: mode,
      );
    }
  }

  void _openNav() {
    final nav = widget.nav;
    final data = widget.routingData;
    if (nav == null || data == null) return;
    _open(
      NavPage(
        nav: nav,
        data: data,
        currentBounds: () async => _map?.visibleBounds(),
      ),
    );
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _runCotTest() async {
    final (lat, lon) =
        await _map?.center() ?? (MapConfig.initialLat, MapConfig.initialLon);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final position = PositionDto(
      uid: 'NEXTAK-PHASE0-DEMO',
      callsign: 'NEXTAK-1',
      lat: lat,
      lon: lon,
      timestampMs: now,
      staleMs: now + 5 * 60 * 1000,
    );
    try {
      final xml = widget.core.encodePositionCot(position);
      final decoded = widget.core.decodePositionCot(xml);
      await _map?.showMarker(decoded.lat, decoded.lon);
      setState(() {
        _lastXml = xml;
        _errorCode = null;
        _mismatch = decoded != position;
      });
    } catch (e) {
      setState(() => _errorCode = cotErrorCode(e) ?? 'COT_UNKNOWN');
    }
  }

  void _openOffline() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OfflinePage(
          controller: widget.maps.offline,
          currentBounds: () async => _map?.visibleBounds(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(t.appTitle),
        actions: [
          if (widget.tak case final tak?) ...[
            ListenableBuilder(
              listenable: tak,
              builder: (context, _) => IconButton(
                key: const Key('open-tak'),
                tooltip: t.takServer,
                icon: Icon(switch (tak.status) {
                  TakStatus.idle => Icons.cloud_off,
                  TakStatus.connected => Icons.cloud_done,
                  _ => Icons.cloud_sync,
                }),
                color: tak.status == TakStatus.connected ? Colors.green : null,
                onPressed: () => _open(TakServerPage(controller: tak)),
              ),
            ),
          ],
          if (widget.mesh case final mesh?)
            ListenableBuilder(
              listenable: mesh,
              builder: (context, _) => IconButton(
                key: const Key('open-mesh'),
                tooltip: t.meshRadio,
                icon: Icon(
                  mesh.status == MeshStatus.idle
                      ? Icons.cell_tower_outlined
                      : Icons.cell_tower,
                ),
                color: mesh.active
                    ? (mesh.needsRegion ? Colors.orange : Colors.green)
                    : null,
                onPressed: () => _open(MeshPage(controller: mesh)),
              ),
            ),
          if (_chat case final chat?)
            ListenableBuilder(
              listenable: chat,
              builder: (context, _) => IconButton(
                key: const Key('open-chat'),
                tooltip: t.chat,
                icon: Badge(
                  isLabelVisible: chat.unreadTotal > 0,
                  label: Text('${chat.unreadTotal}'),
                  child: const Icon(Icons.chat),
                ),
                onPressed: () => _open(ChatListPage(controller: chat)),
              ),
            ),
          if (widget.nav != null && widget.routingData != null)
            IconButton(
              key: const Key('open-nav'),
              tooltip: t.navigation,
              icon: const Icon(Icons.directions),
              onPressed: _openNav,
            ),
          if (widget.exercise case final ex?)
            ListenableBuilder(
              listenable: ex,
              builder: (context, _) => IconButton(
                key: const Key('open-exercise'),
                tooltip: t.exercise,
                icon: const Icon(Icons.sports),
                color: ex.joined ? Colors.orange : null,
                onPressed: () =>
                    _open(ExercisePage(controller: ex, names: _contactNames)),
              ),
            ),
          IconButton(
            key: const Key('open-basemaps'),
            tooltip: t.basemaps,
            icon: const Icon(Icons.layers),
            onPressed: () => BasemapSheet.show(context, widget.maps.store),
          ),
          IconButton(
            key: const Key('open-offline'),
            tooltip: t.offlineMaps,
            icon: const Icon(Icons.download_for_offline),
            onPressed: _openOffline,
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                widget.core.coreVersion(),
                key: const Key('core-version'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          IconButton(
            key: const Key('open-settings'),
            tooltip: t.settings,
            icon: widget.updates == null
                ? const Icon(Icons.settings)
                : ListenableBuilder(
                    listenable: widget.updates!,
                    builder: (context, _) => Badge(
                      isLabelVisible: widget.updates!.hasUpdate,
                      smallSize: 8,
                      child: const Icon(Icons.settings),
                    ),
                  ),
            onPressed: () => _open(
              SettingsPage(
                locale: widget.locale,
                updates: widget.updates,
                coreVersion: widget.core.coreVersion(),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: widget.maps.store,
                    builder: (context, _) => NexTakMap(
                      style: widget.maps.store.selected.styleString(),
                      onReady: (c) {
                        _map = c;
                        _syncUnits();
                      },
                      onUnitTap: _onUnitTap,
                      onLongPress: _onLongPress,
                      onRouteTap: _showTeamRoute,
                    ),
                  ),
                ),
                if (widget.nav case final nav?)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: NavPanel(controller: nav),
                  ),
              ],
            ),
          ),
          if (_lastXml != null || _errorCode != null)
            _CotPanel(
              text: _errorCode != null
                  ? t.errorWithMessage(cotErrorMessage(t, _errorCode!))
                  : _mismatch
                  ? t.errorWithMessage(t.cotMismatch)
                  : '${t.cotRoundtripOk}\n$_lastXml',
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('cot-test'),
        onPressed: _runCotTest,
        icon: const Icon(Icons.swap_vert),
        label: Text(t.cotTest),
      ),
    );
    final ex = widget.exercise;
    if (ex == null) return scaffold;
    // 倒地、救援中、陣亡時蓋住整個畫面，不能關閉。
    return ListenableBuilder(
      listenable: ex,
      builder: (context, child) => Stack(
        children: [
          child!,
          if (ex.joined && ex.state != CasualtyStateDto.alive)
            Positioned.fill(child: DownedOverlay(controller: ex)),
        ],
      ),
      child: scaffold,
    );
  }
}

class _CotPanel extends StatelessWidget {
  const _CotPanel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 180),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: SelectableText(
          text,
          key: const Key('cot-result'),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}
