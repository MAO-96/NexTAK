import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'emergency_controller.dart';

String emergencyLabel(AppLocalizations t, EmergencyKindDto k) => switch (k) {
  EmergencyKindDto.alert911 => t.emergencyAlert911,
  EmergencyKindDto.inContact => t.emergencyInContact,
  EmergencyKindDto.ringTheBell => t.emergencyRingTheBell,
  EmergencyKindDto.geoFenceBreached => t.emergencyGeofence,
  EmergencyKindDto.custom => t.emergencyCustom,
};

/// 緊急求救頁（ADR-027）：長按發出、取消、隊友警報清單。
class EmergencyPage extends StatelessWidget {
  const EmergencyPage({super.key, required this.controller, this.onShowOnMap});

  final EmergencyController controller;

  /// 點隊友警報：在地圖上顯示該位置。
  final void Function(EmergencyAlertDto alert)? onShowOnMap;

  static const kinds = [
    EmergencyKindDto.alert911,
    EmergencyKindDto.inContact,
    EmergencyKindDto.ringTheBell,
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.emergency)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final active = controller.active;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (active != null) ...[
                Text(
                  t.emergencyActive(emergencyLabel(t, active)),
                  key: const Key('emergency-active'),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: scheme.error),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    key: const Key('emergency-cancel'),
                    onPressed: () => unawaited(controller.cancel()),
                    icon: const Icon(Icons.cancel),
                    label: Text(t.emergencyCancel),
                  ),
                ),
              ] else ...[
                for (final k in kinds)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      height: 72,
                      child: FilledButton(
                        key: Key('emergency-${k.name}'),
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.error,
                          foregroundColor: scheme.onError,
                        ),
                        // 長按才送出，避免誤觸。
                        onPressed: () {},
                        onLongPress: () => unawaited(controller.raise(k)),
                        child: Text(
                          emergencyLabel(t, k),
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    ),
                  ),
                Text(t.emergencyHint),
              ],
              if (!controller.reachable || !controller.delivered)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    controller.reachable
                        ? t.emergencyNotDelivered
                        : t.emergencyNoLink,
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                t.emergencyIncoming,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (controller.incoming.isEmpty) Text(t.emergencyNone),
              for (final a in controller.incoming)
                ListTile(
                  key: Key('emergency-in-${a.uid}'),
                  leading: Icon(Icons.warning, color: scheme.error),
                  title: Text(
                    t.emergencyFrom(a.callsign, emergencyLabel(t, a.kind)),
                  ),
                  subtitle: Text(
                    EmergencyController.hasPosition(a)
                        ? '${a.lat.toStringAsFixed(5)}, ${a.lon.toStringAsFixed(5)}'
                        : t.emergencyNoPosition,
                  ),
                  onTap:
                      onShowOnMap == null || !EmergencyController.hasPosition(a)
                      ? null
                      : () => onShowOnMap!(a),
                  trailing: IconButton(
                    tooltip: t.emergencyDismiss,
                    icon: const Icon(Icons.close),
                    onPressed: () => controller.dismiss(a.uid),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 主畫面上方的隊友警報橫幅；沒有警報時不佔空間。
class EmergencyBanner extends StatelessWidget {
  const EmergencyBanner({super.key, required this.controller, this.onTap});

  final EmergencyController controller;
  final void Function(EmergencyAlertDto alert)? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final list = controller.incoming;
        if (list.isEmpty) return const SizedBox.shrink();
        final a = list.first;
        return Material(
          key: const Key('emergency-banner'),
          color: scheme.error,
          child: InkWell(
            onTap: onTap == null || !EmergencyController.hasPosition(a)
                ? null
                : () => onTap!(a),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.warning, color: scheme.onError),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        t.emergencyFrom(a.callsign, emergencyLabel(t, a.kind)),
                        if (list.length > 1) '+${list.length - 1}',
                      ].join('  '),
                      style: TextStyle(
                        color: scheme.onError,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: t.emergencyDismiss,
                    color: scheme.onError,
                    icon: const Icon(Icons.close),
                    onPressed: () => controller.dismiss(a.uid),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
