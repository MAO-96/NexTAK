import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../basemap.dart';
import '../geo.dart';
import '../map_errors.dart';
import 'offline_controller.dart';

/// 下載目前畫面區域：選畫質（縮放層級），即時顯示圖磚數與容量估計。
class DownloadSheet extends StatefulWidget {
  const DownloadSheet({
    super.key,
    required this.controller,
    required this.basemap,
    required this.bounds,
  });

  final OfflineController controller;
  final Basemap basemap;
  final GeoBounds bounds;

  static Future<void> show(
    BuildContext context, {
    required OfflineController controller,
    required Basemap basemap,
    required GeoBounds bounds,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        DownloadSheet(controller: controller, basemap: basemap, bounds: bounds),
  );

  @override
  State<DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<DownloadSheet> {
  late final TextEditingController _name;
  late final String _date;
  late int _minZoom;
  late int _maxZoom;
  bool _busy = false;
  String? _error;

  int get _sourceMin => widget.basemap.minZoom;

  /// 點陣圖源上限到 20；更高層級圖磚數暴增且多數圖源沒有資料。
  int get _sourceMax => math.min(widget.basemap.maxZoom, 20);

  List<(String Function(AppLocalizations), int)> get _presets => [
    ((t) => t.qualityLow, 12),
    ((t) => t.qualityMedium, 14),
    ((t) => t.qualityHigh, 16),
    ((t) => t.qualityMax, _sourceMax),
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    _date =
        '${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}:${two(now.minute)}';
    _name = TextEditingController(text: _date);
    _minZoom = _sourceMin;
    _maxZoom = math.min(14, _sourceMax);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final t = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await widget.controller.start(
        basemap: widget.basemap,
        name: _name.text.trim().isEmpty
            ? t.defaultRegionName(_date)
            : _name.text.trim(),
        bounds: widget.bounds,
        minZoom: _minZoom,
        maxZoom: _maxZoom,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = mapErrorMessage(t, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final b = widget.basemap;
    final tiles = TileMath.count(widget.bounds, _minZoom, _maxZoom);
    final size = formatBytes(TileMath.estimateBytes(tiles, vector: b.vector));
    final code = widget.controller.validate(
      b,
      widget.bounds,
      _minZoom,
      _maxZoom,
    );
    final max = OfflineController.maxTiles(b);
    final problem = code == null
        ? null
        : code == 'MAP_OFFLINE_TOO_MANY_TILES'
        ? t.errMapOfflineTooManyTiles(max)
        : mapErrorMessage(t, StateError(code));
    final canZoom = _sourceMax > _sourceMin;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.downloadArea,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(t.downloadAreaHint),
              Text(t.downloadSource(b.name)),
              const SizedBox(height: 12),
              TextField(
                key: const Key('region-name'),
                controller: _name,
                decoration: InputDecoration(labelText: t.regionName),
              ),
              const SizedBox(height: 12),
              Text(t.quality, style: Theme.of(context).textTheme.titleSmall),
              Wrap(
                spacing: 8,
                children: [
                  for (final (label, z) in _presets)
                    if (z <= _sourceMax && z >= _sourceMin)
                      ChoiceChip(
                        key: Key('quality-$z'),
                        label: Text('${label(t)} (z$z)'),
                        selected: _maxZoom == z,
                        onSelected: (_) => setState(() => _maxZoom = z),
                      ),
                ],
              ),
              if (canZoom)
                RangeSlider(
                  values: RangeValues(_minZoom.toDouble(), _maxZoom.toDouble()),
                  min: _sourceMin.toDouble(),
                  max: _sourceMax.toDouble(),
                  divisions: _sourceMax - _sourceMin,
                  labels: RangeLabels('$_minZoom', '$_maxZoom'),
                  onChanged: (v) => setState(() {
                    _minZoom = v.start.round();
                    _maxZoom = v.end.round();
                  }),
                ),
              Text(t.zoomRange(_minZoom, _maxZoom)),
              Text(t.qualityHelp, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(
                t.estimate(tiles, size),
                key: const Key('download-estimate'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (b.offlinePolicy == OfflinePolicy.allowed)
                Text(
                  t.offlineSourceLicense,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (problem != null || _error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error ?? problem!,
                    key: const Key('download-problem'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  key: const Key('start-download'),
                  onPressed: problem == null && !_busy ? _start : null,
                  icon: const Icon(Icons.download),
                  label: Text(t.startDownload),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
