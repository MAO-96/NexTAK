import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart' show formatDistance;
import 'terrain_service.dart' show ExposureSampleDto;

/// 下載高程圖磚前詢問（下載會讓圖源伺服器知道該區域）。
Future<bool> confirmTerrainDownload(BuildContext context, int count) async {
  final t = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t.losDownloadTitle),
      content: Text(t.losDownloadBody(count)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('los-download-ok'),
          onPressed: () => Navigator.pop(c, true),
          child: Text(t.losDownloadOk),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 把取樣點中「看得到」的連續段落切成線段（每段至少兩點）。
List<List<(double, double)>> exposedStretches(List<ExposureSampleDto> s) {
  final out = <List<(double, double)>>[];
  List<(double, double)>? cur;
  for (var i = 0; i < s.length; i++) {
    if (s[i].visible) {
      cur ??= [
        // 從前一個看不到的點中間開始，讓短暴露段也畫得出來。
        if (i > 0) _mid(s[i - 1], s[i]),
      ];
      cur.add((s[i].lat, s[i].lon));
    } else if (cur != null) {
      cur.add(_mid(s[i - 1], s[i]));
      out.add(cur);
      cur = null;
    }
  }
  if (cur != null) out.add(cur);
  return [
    for (final l in out)
      if (l.length >= 2) l,
  ];
}

(double, double) _mid(ExposureSampleDto a, ExposureSampleDto b) =>
    ((a.lat + b.lat) / 2, (a.lon + b.lon) / 2);

/// 路線上會被看到的長度（公尺）與總長。
(double, double) exposedLength(List<ExposureSampleDto> s) {
  var exposed = 0.0;
  for (var i = 1; i < s.length; i++) {
    final seg = s[i].distanceM - s[i - 1].distanceM;
    if (s[i].visible && s[i - 1].visible) {
      exposed += seg;
    } else if (s[i].visible || s[i - 1].visible) {
      exposed += seg / 2;
    }
  }
  return (exposed, s.isEmpty ? 0 : s.last.distanceM);
}

/// 可視範圍的設定。
typedef ViewshedParams = ({
  double radiusM,
  double observerHeightM,
  double targetHeightM,
});

/// 可選的可視範圍半徑（公尺）。
const viewshedRadii = [500.0, 1000.0, 2000.0, 5000.0, 10000.0];

/// 選可視範圍的半徑與高度；取消時回傳 null。
Future<ViewshedParams?> showViewshedDialog(BuildContext context) {
  return showDialog<ViewshedParams>(
    context: context,
    builder: (c) => const _ViewshedDialog(),
  );
}

class _ViewshedDialog extends StatefulWidget {
  const _ViewshedDialog();

  @override
  State<_ViewshedDialog> createState() => _ViewshedDialogState();
}

class _ViewshedDialogState extends State<_ViewshedDialog> {
  double _radius = 2000;
  final _observer = TextEditingController(text: '2');
  final _target = TextEditingController(text: '2');

  @override
  void dispose() {
    _observer.dispose();
    _target.dispose();
    super.dispose();
  }

  double _h(TextEditingController c) {
    final v = double.tryParse(c.text.trim());
    return v == null || !v.isFinite ? 2 : v.clamp(0, 5000).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.viewshedTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.viewshedRadius),
            Wrap(
              spacing: 8,
              children: [
                for (final r in viewshedRadii)
                  ChoiceChip(
                    key: Key('viewshed-radius-${r.round()}'),
                    label: Text(formatDistance(r)),
                    selected: _radius == r,
                    onSelected: (_) => setState(() => _radius = r),
                  ),
              ],
            ),
            TextField(
              key: const Key('viewshed-observer-height'),
              controller: _observer,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: t.viewshedObserverHeight),
            ),
            TextField(
              key: const Key('viewshed-target-height'),
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: t.losTargetHeight),
            ),
            const SizedBox(height: 8),
            Text(t.losNote, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('viewshed-ok'),
          onPressed: () => Navigator.pop(context, (
            radiusM: _radius,
            observerHeightM: _h(_observer),
            targetHeightM: _h(_target),
          )),
          child: Text(t.viewshedRun),
        ),
      ],
    );
  }
}
