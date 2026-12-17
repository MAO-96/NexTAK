import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'nav_controller.dart';
import 'nav_errors.dart';
import 'nav_text.dart';
import 'route_bridge.dart';

IconData maneuverIcon(ManeuverDto? m) {
  if (m == null) return Icons.navigation;
  return switch (m.kind) {
    ManeuverKindDto.arrive => Icons.flag,
    ManeuverKindDto.roundabout => Icons.roundabout_right,
    ManeuverKindDto.merge => Icons.merge,
    ManeuverKindDto.rampOn || ManeuverKindDto.rampOff => Icons.ramp_right,
    ManeuverKindDto.fork => Icons.fork_right,
    ManeuverKindDto.depart => Icons.navigation,
    _ => switch (m.modifier) {
      ModifierDto.slightLeft => Icons.turn_slight_left,
      ModifierDto.left => Icons.turn_left,
      ModifierDto.sharpLeft => Icons.turn_sharp_left,
      ModifierDto.slightRight => Icons.turn_slight_right,
      ModifierDto.right => Icons.turn_right,
      ModifierDto.sharpRight => Icons.turn_sharp_right,
      ModifierDto.uTurn => Icons.u_turn_left,
      _ => Icons.straight,
    },
  };
}

/// 地圖上方的導航面板：預覽（距離、時間、來源、開始）、導航中（下一個指示、剩餘、預計抵達）、抵達。
class NavPanel extends StatelessWidget {
  const NavPanel({super.key, required this.controller});

  final NavController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final t = AppLocalizations.of(context);
        final err = c.errorCode;
        if (err != null && c.phase == NavPhase.idle) {
          return _Card(
            key: const Key('nav-error'),
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(routeErrorMessage(t, err)),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: t.navClose,
                onPressed: c.dismiss,
              ),
            ),
          );
        }
        return switch (c.phase) {
          NavPhase.idle => const SizedBox.shrink(),
          NavPhase.planning => _Card(
            key: const Key('nav-planning'),
            child: ListTile(
              leading: const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              title: Text(t.navPlanning),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: t.navClose,
                onPressed: c.dismiss,
              ),
            ),
          ),
          NavPhase.preview => _Preview(c: c),
          NavPhase.navigating => _Navigating(c: c),
          NavPhase.arrived => _Card(
            key: const Key('nav-arrived'),
            child: ListTile(
              leading: const Icon(Icons.flag, color: Colors.green),
              title: Text(t.navArrivedTitle),
              trailing: TextButton(
                onPressed: c.dismiss,
                child: Text(t.navClose),
              ),
            ),
          ),
        };
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: Card(elevation: 4, child: child),
  );
}

String _clock(BuildContext context, DateTime? t) {
  if (t == null) return '--:--';
  return DateFormat.Hm(Localizations.localeOf(context).toString()).format(t);
}

class _Preview extends StatelessWidget {
  const _Preview({required this.c});

  final NavController c;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final r = c.route!;
    return _Card(
      key: const Key('nav-preview'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<TravelModeDto>(
              segments: [
                ButtonSegment(
                  value: TravelModeDto.drive,
                  icon: const Icon(Icons.directions_car),
                  label: Text(t.navModeDrive),
                ),
                ButtonSegment(
                  value: TravelModeDto.walk,
                  icon: const Icon(Icons.directions_walk),
                  label: Text(t.navModeWalk),
                ),
              ],
              selected: {r.mode},
              onSelectionChanged: (s) => c.setMode(s.first),
            ),
            const SizedBox(height: 8),
            Text(
              t.navSummary(
                distanceText(t, r.distanceM),
                durationText(t, r.durationS),
              ),
              key: const Key('nav-summary'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(t.navEta(_clock(context, c.eta))),
            Text(
              r.online ? t.navSourceOnline : t.navSourceOffline,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(t.navShareToggle),
              value: c.settings.shareWithTeam,
              onChanged: (v) =>
                  c.updateSettings(c.settings.copyWith(shareWithTeam: v)),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: c.dismiss, child: Text(t.cancel)),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('nav-start'),
                  onPressed: c.start,
                  icon: const Icon(Icons.navigation),
                  label: Text(t.navStart),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Navigating extends StatelessWidget {
  const _Navigating({required this.c});

  final NavController c;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final m = c.nextManeuver;
    final p = c.progress;
    final dist = p?.distanceToNextM ?? m?.distanceM;
    return _Card(
      key: const Key('nav-active'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(maneuverIcon(m), size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (dist != null)
                        Text(
                          distanceText(t, dist),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      if (m != null)
                        Text(
                          maneuverText(t, m),
                          key: const Key('nav-instruction'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('nav-pointer-toggle'),
                  tooltip: t.navPointer,
                  isSelected: c.settings.pointer,
                  icon: const Icon(Icons.explore_outlined),
                  selectedIcon: const Icon(Icons.explore),
                  onPressed: () => c.updateSettings(
                    c.settings.copyWith(pointer: !c.settings.pointer),
                  ),
                ),
                IconButton(
                  tooltip: t.navVoice,
                  icon: Icon(
                    c.settings.voice ? Icons.volume_up : Icons.volume_off,
                  ),
                  onPressed: () => c.updateSettings(
                    c.settings.copyWith(voice: !c.settings.voice),
                  ),
                ),
              ],
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${distanceText(t, c.remainingM ?? 0)} · '
                    '${t.navEta(_clock(context, c.eta))}',
                  ),
                ),
                if (c.settings.shareWithTeam)
                  Tooltip(
                    message: t.navSharing,
                    child: const Icon(Icons.share_location, size: 20),
                  ),
                TextButton(
                  key: const Key('nav-stop'),
                  onPressed: c.stop,
                  child: Text(t.navStop),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
