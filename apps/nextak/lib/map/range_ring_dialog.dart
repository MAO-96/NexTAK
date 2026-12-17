import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'measure.dart' show formatDistance;
import 'range_rings.dart';

/// 範圍環設定結果。
typedef RangeRingSpec = ({
  int count,
  double spacingM,
  bool bearingLines,
  bool followSelf,
});

/// 範圍環設定：圈數、間隔、方位線、是否跟著自己。
class RangeRingDialog extends StatefulWidget {
  const RangeRingDialog({super.key, this.canFollowSelf = true});

  final bool canFollowSelf;

  static Future<RangeRingSpec?> show(
    BuildContext context, {
    bool canFollowSelf = true,
  }) => showDialog<RangeRingSpec>(
    context: context,
    builder: (_) => RangeRingDialog(canFollowSelf: canFollowSelf),
  );

  @override
  State<RangeRingDialog> createState() => _RangeRingDialogState();
}

class _RangeRingDialogState extends State<RangeRingDialog> {
  int _count = 3;
  double _spacing = 100;
  bool _bearing = false;
  bool _self = false;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.rangeRings),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.rangeRingCount(_count)),
            Slider(
              key: const Key('ring-count'),
              value: _count.toDouble(),
              min: 1,
              max: RangeRingController.maxCount.toDouble(),
              divisions: RangeRingController.maxCount - 1,
              label: '$_count',
              onChanged: (v) => setState(() => _count = v.round()),
            ),
            Text(t.rangeRingSpacing),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in RangeRingController.spacings)
                  ChoiceChip(
                    key: Key('ring-spacing-${s.round()}'),
                    label: Text(formatDistance(s)),
                    selected: _spacing == s,
                    onSelected: (_) => setState(() => _spacing = s),
                  ),
              ],
            ),
            SwitchListTile(
              key: const Key('ring-bearing'),
              contentPadding: EdgeInsets.zero,
              title: Text(t.rangeRingBearingLines),
              value: _bearing,
              onChanged: (v) => setState(() => _bearing = v),
            ),
            if (widget.canFollowSelf)
              SwitchListTile(
                key: const Key('ring-self'),
                contentPadding: EdgeInsets.zero,
                title: Text(t.rangeRingFollowSelf),
                value: _self,
                onChanged: (v) => setState(() => _self = v),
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
          key: const Key('ring-save'),
          onPressed: () => Navigator.pop(context, (
            count: _count,
            spacingM: _spacing,
            bearingLines: _bearing,
            followSelf: _self,
          )),
          child: Text(t.save),
        ),
      ],
    );
  }
}
