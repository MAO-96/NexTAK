import 'package:material_ui/material_ui.dart';

import '../core/core_bridge.dart';
import '../core/cot_errors.dart';
import '../l10n/app_localizations.dart';
import '../map/map_config.dart';

/// 開發者工具：CoT 編解碼往返等自我測試。排查問題用，不放在主畫面。
class DevToolsPage extends StatefulWidget {
  const DevToolsPage({super.key, required this.core, this.center});

  final CoreBridge core;

  /// 目前地圖中心；null 時用預設位置。
  final Future<(double, double)?> Function()? center;

  @override
  State<DevToolsPage> createState() => _DevToolsPageState();
}

class _DevToolsPageState extends State<DevToolsPage> {
  String? _lastXml;

  /// CoT 測試失敗時的核心錯誤碼（顯示時才依目前語言轉成訊息）。
  String? _errorCode;
  bool _mismatch = false;

  Future<void> _runCotTest() async {
    final (lat, lon) =
        await widget.center?.call() ??
        (MapConfig.initialLat, MapConfig.initialLon);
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
      setState(() {
        _lastXml = xml;
        _errorCode = null;
        _mismatch = decoded != position;
      });
    } catch (e) {
      setState(() => _errorCode = cotErrorCode(e) ?? 'COT_UNKNOWN');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = _errorCode != null
        ? t.errorWithMessage(cotErrorMessage(t, _errorCode!))
        : _mismatch
        ? t.errorWithMessage(t.cotMismatch)
        : _lastXml == null
        ? null
        : '${t.cotRoundtripOk}\n$_lastXml';
    return Scaffold(
      appBar: AppBar(title: Text(t.devTools)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t.devToolsNote, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 8),
          Text(
            widget.core.coreVersion(),
            key: const Key('core-version'),
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('cot-test'),
            onPressed: _runCotTest,
            icon: const Icon(Icons.swap_vert),
            label: Text(t.cotTest),
          ),
          if (text != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                text,
                key: const Key('cot-result'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
