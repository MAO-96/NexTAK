import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart' show formatDistance;
import 'terrain_dialogs.dart';
import 'terrain_service.dart';

/// 降落區適合程度（ROADMAP 1.29）。依一般直升機降落區的坡度經驗值：
/// 7° 以下適合、7–15° 需注意（可能只能單輪著地或懸停）、超過 15° 不適合。
enum HlzVerdict { suitable, caution, unsuitable }

const hlzCautionSlopeDeg = 7.0;
const hlzUnsuitableSlopeDeg = 15.0;

HlzVerdict hlzVerdict(double maxSlopeDeg) => maxSlopeDeg <= hlzCautionSlopeDeg
    ? HlzVerdict.suitable
    : maxSlopeDeg <= hlzUnsuitableSlopeDeg
    ? HlzVerdict.caution
    : HlzVerdict.unsuitable;

/// 標記降落區時的備註（送給隊友，固定英文）。
String hlzRemarks(double diameterM, HlzDto r) =>
    'HLZ D ${diameterM.round()} m, max slope ${r.maxSlopeDeg.toStringAsFixed(1)} deg, '
    'relief ${r.reliefM.round()} m (terrain data, verify on site)';

/// 可選的降落區直徑（公尺）。
const hlzDiameters = [50.0, 100.0, 200.0];

/// 長按地圖「直升機降落區檢查」：計算圓內坡度與起伏並給出建議；
/// `onMark(直徑, 結果)` 把這裡標記成降落區。
class HlzSheet extends StatefulWidget {
  const HlzSheet({
    super.key,
    required this.service,
    required this.center,
    this.onMark,
  });

  final TerrainService service;
  final (double, double) center;
  final void Function(double diameterM, HlzDto result)? onMark;

  @override
  State<HlzSheet> createState() => _HlzSheetState();
}

class _HlzSheetState extends State<HlzSheet> {
  double _diameter = hlzDiameters.first;
  HlzDto? _result;
  String? _error;
  (int, int)? _progress;
  bool _busy = false;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _analyze());
  }

  Future<void> _analyze() async {
    final run = ++_run;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _progress = null;
    });
    try {
      final r = await widget.service.hlz(
        widget.center,
        _diameter / 2,
        onDownload: (d, n) {
          if (mounted && run == _run) setState(() => _progress = (d, n));
        },
        confirmDownload: (n) async =>
            mounted && await confirmTerrainDownload(context, n),
      );
      if (mounted && run == _run) setState(() => _result = r);
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = terrainErrorCode(e));
    } finally {
      if (mounted && run == _run) setState(() => _busy = false);
    }
  }

  String _errorText(AppLocalizations t, String code) => switch (code) {
    'TERRAIN_DOWNLOAD' || 'TERRAIN_INVALID' => t.losErrorDownload,
    'TERRAIN_TOO_MANY_TILES' => t.losErrorTooManyTiles,
    'TERRAIN_CANCELLED' => t.losCancelled,
    'TERRAIN_MISSING' => t.losErrorMissing,
    'TERRAIN_UNSUPPORTED_AREA' => t.viewshedErrorArea,
    _ => t.losErrorUnknown(code),
  };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final r = _result;
    final verdict = r == null ? null : hlzVerdict(r.maxSlopeDeg);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.hlzTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(t.hlzDiameter),
            Wrap(
              spacing: 8,
              children: [
                for (final d in hlzDiameters)
                  ChoiceChip(
                    key: Key('hlz-diameter-${d.round()}'),
                    label: Text(formatDistance(d)),
                    selected: _diameter == d,
                    onSelected: _busy
                        ? null
                        : (_) {
                            setState(() => _diameter = d);
                            _analyze();
                          },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_busy)
              Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _progress == null
                          ? t.hlzCalculating
                          : t.losDownloading(_progress!.$1, _progress!.$2),
                    ),
                  ),
                ],
              )
            else if (_error case final code?)
              Text(_errorText(t, code), style: TextStyle(color: scheme.error))
            else if (r != null && verdict != null) ...[
              Row(
                children: [
                  Icon(
                    switch (verdict) {
                      HlzVerdict.suitable => Icons.check_circle,
                      HlzVerdict.caution => Icons.warning_amber,
                      HlzVerdict.unsuitable => Icons.cancel,
                    },
                    color: switch (verdict) {
                      HlzVerdict.suitable => Colors.green,
                      HlzVerdict.caution => Colors.orange,
                      HlzVerdict.unsuitable => scheme.error,
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      switch (verdict) {
                        HlzVerdict.suitable => t.hlzSuitable,
                        HlzVerdict.caution => t.hlzCaution,
                        HlzVerdict.unsuitable => t.hlzUnsuitable,
                      },
                      key: const Key('hlz-verdict'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                t.hlzSummary(
                  r.maxSlopeDeg.toStringAsFixed(1),
                  r.meanSlopeDeg.toStringAsFixed(1),
                  r.reliefM.round(),
                  r.centerGroundM.round(),
                ),
                key: const Key('hlz-summary'),
              ),
              const SizedBox(height: 8),
              Text(
                t.hlzNote(r.spacingM.round()),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (widget.onMark != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('hlz-mark'),
                    icon: const Icon(Icons.add_location_alt),
                    label: Text(t.hlzMark),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onMark!(_diameter, r);
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
