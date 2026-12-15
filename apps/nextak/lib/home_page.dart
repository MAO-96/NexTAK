import 'package:material_ui/material_ui.dart';

import 'core/core_bridge.dart';
import 'l10n/app_localizations.dart';
import 'map/basemap_sheet.dart';
import 'map/map_config.dart';
import 'map/map_services.dart';
import 'map/nextak_map.dart';
import 'map/offline/offline_page.dart';

/// 主畫面：地圖（可換底圖、匯入、離線下載）＋CoT 編解碼測試。
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.core, required this.maps});

  final CoreBridge core;
  final MapServices maps;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NexTakMapController? _map;
  String? _lastXml;
  String? _error;
  bool _mismatch = false;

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
                onReady: (c) => _map = c,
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
