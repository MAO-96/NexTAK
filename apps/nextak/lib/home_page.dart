import 'package:material_ui/material_ui.dart';

import 'core/core_bridge.dart';
import 'map/map_config.dart';
import 'map/nextak_map.dart';

/// Phase 0 主畫面：地圖＋CoT 編解碼測試。
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.core});

  final CoreBridge core;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NexTakMapController? _map;
  String? _lastXml;
  String? _error;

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
        _error = decoded == position ? null : '解碼結果與原始資料不一致';
      });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('NexTAK'),
        actions: [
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
          Expanded(child: NexTakMap(onReady: (c) => _map = c)),
          if (_lastXml != null || _error != null)
            _CotPanel(xml: _lastXml, error: _error),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('cot-test'),
        onPressed: _runCotTest,
        icon: const Icon(Icons.swap_vert),
        label: const Text('CoT 測試'),
      ),
    );
  }
}

class _CotPanel extends StatelessWidget {
  const _CotPanel({this.xml, this.error});

  final String? xml;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 180),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: SelectableText(
          error != null ? '錯誤：$error' : 'CoT 往返成功\n$xml',
          key: const Key('cot-result'),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}
