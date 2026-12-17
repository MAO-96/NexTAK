import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart' show formatDistance;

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
