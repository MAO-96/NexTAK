import 'package:material_ui/material_ui.dart';

import 'chat/chat_hub.dart';
import 'core/core_bridge.dart';
import 'l10n/app_localizations.dart';
import 'map/basemap_sheet.dart';
import 'map/map_config.dart';
import 'map/map_services.dart';
import 'map/nextak_map.dart';
import 'map/offline/offline_page.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_page.dart';
import 'tak/chat_page.dart';
import 'tak/tak_controller.dart';
import 'tak/tak_server_page.dart';

/// 主畫面：地圖（可換底圖、匯入、離線下載）、TAK Server 與 Meshtastic 連線、聊天、CoT 編解碼測試。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.core,
    required this.maps,
    this.tak,
    this.mesh,
  });

  final CoreBridge core;
  final MapServices maps;

  /// TAK Server 連線；null 時不顯示 TAK 功能（測試用）。
  final TakController? tak;

  /// Meshtastic 電台；null 時不顯示 Mesh 功能（測試用）。
  final MeshController? mesh;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NexTakMapController? _map;
  ChatHub? _chat;
  String? _lastXml;
  String? _error;
  bool _mismatch = false;

  @override
  void initState() {
    super.initState();
    widget.tak?.addListener(_syncUnits);
    widget.mesh?.addListener(_syncUnits);
    final hubs = <ChatHub>[?widget.tak, ?widget.mesh];
    _chat = switch (hubs.length) {
      0 => null,
      1 => hubs.single,
      _ => CombinedChat(hubs),
    };
  }

  @override
  void dispose() {
    widget.tak?.removeListener(_syncUnits);
    widget.mesh?.removeListener(_syncUnits);
    if (_chat case final CombinedChat c) c.dispose();
    super.dispose();
  }

  /// 把 TAK Server 與 Mesh 收到的單位、自己的位置畫到地圖上（同一 uid 以較新的來源為準）。
  void _syncUnits() {
    final tak = widget.tak;
    final mesh = widget.mesh;
    final map = _map;
    if (map == null) return;
    final fix =
        (tak?.active == true ? tak?.fix : null) ??
        (mesh?.active == true ? mesh?.fix : null);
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
          label: u.callsign,
          kind: u.isContact ? MapUnitKind.contact : MapUnitKind.marker,
        ),
    ]);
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
        _error = null;
        _mismatch = decoded != position;
      });
    } catch (e) {
      setState(() => _error = e.toString());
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
    return Scaffold(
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
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                widget.core.coreVersion(),
                key: const Key('core-version'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: widget.maps.store,
              builder: (context, _) => NexTakMap(
                style: widget.maps.store.selected.styleString(),
                onReady: (c) {
                  _map = c;
                  _syncUnits();
                },
                onUnitTap: (label) =>
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(label))),
              ),
            ),
          ),
          if (_lastXml != null || _error != null)
            _CotPanel(
              text: _error != null
                  ? t.errorWithMessage(_error!)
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
