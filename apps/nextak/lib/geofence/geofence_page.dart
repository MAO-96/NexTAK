import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart' show formatDistance;
import 'geofence_controller.dart';

String fenceTriggerLabel(AppLocalizations t, FenceTrigger v) => switch (v) {
  FenceTrigger.enter => t.fenceTriggerEnter,
  FenceTrigger.exit => t.fenceTriggerExit,
  FenceTrigger.both => t.fenceTriggerBoth,
};

String fenceMonitorLabel(AppLocalizations t, FenceMonitor v) => switch (v) {
  FenceMonitor.self => t.fenceMonitorSelf,
  FenceMonitor.everyone => t.fenceMonitorEveryone,
};

/// 圍籬名稱、半徑、觸發條件、監看對象、是否通知隊友。回傳編輯後的圍籬（取消為 null）。
class FenceEditDialog extends StatefulWidget {
  const FenceEditDialog({super.key, required this.fence});

  final Geofence fence;

  static const radiusChoices = [50.0, 100.0, 250.0, 500.0, 1000.0, 2000.0];

  static Future<Geofence?> show(BuildContext context, Geofence fence) =>
      showDialog<Geofence>(
        context: context,
        builder: (_) => FenceEditDialog(fence: fence),
      );

  @override
  State<FenceEditDialog> createState() => _FenceEditDialogState();
}

class _FenceEditDialogState extends State<FenceEditDialog> {
  late final _name = TextEditingController(text: widget.fence.name);
  late double? _radius = widget.fence.radiusM;
  late FenceTrigger _trigger = widget.fence.trigger;
  late FenceMonitor _monitor = widget.fence.monitor;
  late bool _notify = widget.fence.notifyTeam;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.geofence),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('fence-name'),
              controller: _name,
              decoration: InputDecoration(labelText: t.fenceName),
            ),
            if (_radius != null)
              DropdownButtonFormField<double>(
                key: const Key('fence-radius'),
                initialValue: FenceEditDialog.radiusChoices.contains(_radius)
                    ? _radius
                    : null,
                decoration: InputDecoration(labelText: t.fenceRadius),
                items: [
                  for (final r in FenceEditDialog.radiusChoices)
                    DropdownMenuItem(value: r, child: Text(formatDistance(r))),
                ],
                onChanged: (r) => setState(() => _radius = r ?? _radius),
              ),
            DropdownButtonFormField<FenceTrigger>(
              key: const Key('fence-trigger'),
              initialValue: _trigger,
              decoration: InputDecoration(labelText: t.fenceTrigger),
              items: [
                for (final v in FenceTrigger.values)
                  DropdownMenuItem(
                    value: v,
                    child: Text(fenceTriggerLabel(t, v)),
                  ),
              ],
              onChanged: (v) => setState(() => _trigger = v ?? _trigger),
            ),
            DropdownButtonFormField<FenceMonitor>(
              key: const Key('fence-monitor'),
              initialValue: _monitor,
              decoration: InputDecoration(labelText: t.fenceMonitor),
              items: [
                for (final v in FenceMonitor.values)
                  DropdownMenuItem(
                    value: v,
                    child: Text(fenceMonitorLabel(t, v)),
                  ),
              ],
              onChanged: (v) => setState(() => _monitor = v ?? _monitor),
            ),
            SwitchListTile(
              key: const Key('fence-notify'),
              contentPadding: EdgeInsets.zero,
              title: Text(t.fenceNotifyTeam),
              subtitle: Text(t.fenceNotifyTeamHint),
              value: _notify,
              onChanged: (v) => setState(() => _notify = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('fence-save'),
          onPressed: () {
            final name = _name.text.trim();
            final f = widget.fence;
            Navigator.of(context).pop(
              Geofence(
                id: f.id,
                name: name.isEmpty ? t.geofence : name,
                points: f.points,
                radiusM: _radius,
                trigger: _trigger,
                monitor: _monitor,
                notifyTeam: _notify,
                enabled: f.enabled,
              ),
            );
          },
          child: Text(t.save),
        ),
      ],
    );
  }
}

/// 電子圍籬清單：啟用開關、編輯、刪除，點名稱移到地圖上的位置。
class GeofencePage extends StatelessWidget {
  const GeofencePage({super.key, required this.controller, this.onShow});

  final GeofenceController controller;

  /// 在地圖上顯示這個圍籬（移動到中心）。
  final void Function(Geofence fence)? onShow;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.geofences)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final fences = controller.fences;
            return ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t.geofenceHowTo),
                ),
                for (final f in fences)
                  ListTile(
                    key: Key('fence-${f.id}'),
                    leading: Switch(
                      key: Key('fence-enabled-${f.id}'),
                      value: f.enabled,
                      onChanged: (v) =>
                          unawaited(controller.put(f.copyWith(enabled: v))),
                    ),
                    title: Text(f.name),
                    subtitle: Text(
                      [
                        if (f.radiusM case final r?)
                          t.fenceCircle(formatDistance(r))
                        else
                          t.fencePolygon(f.points.length),
                        fenceTriggerLabel(t, f.trigger),
                        fenceMonitorLabel(t, f.monitor),
                        if (f.notifyTeam) t.fenceNotifyTeam,
                      ].join('・'),
                    ),
                    onTap: onShow == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            onShow!(f);
                          },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('fence-edit-${f.id}'),
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: t.edit,
                          onPressed: () async {
                            final g = await FenceEditDialog.show(context, f);
                            if (g != null) await controller.put(g);
                          },
                        ),
                        IconButton(
                          key: Key('fence-delete-${f.id}'),
                          icon: const Icon(Icons.delete_outline),
                          tooltip: t.delete,
                          onPressed: () => unawaited(controller.remove(f.id)),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
