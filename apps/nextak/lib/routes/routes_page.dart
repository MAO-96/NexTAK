import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../nav/route_bridge.dart';
import '../map/measure.dart' show formatDistance;
import 'route_plan_controller.dart';

/// 路線長度（公尺，大圓距離加總）。
double plannedRouteLengthM(List<GeoPointDto> pts) {
  var sum = 0.0;
  for (var i = 1; i < pts.length; i++) {
    sum += _haversineM(pts[i - 1], pts[i]);
  }
  return sum;
}

double _haversineM(GeoPointDto a, GeoPointDto b) {
  const r = 6371008.8;
  final p1 = a.lat * math.pi / 180;
  final p2 = b.lat * math.pi / 180;
  final dp = p2 - p1;
  final dl = (b.lon - a.lon) * math.pi / 180;
  final h =
      math.sin(dp / 2) * math.sin(dp / 2) +
      math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

/// 規劃路線的名稱與交通方式。
class RoutePlanEdit {
  const RoutePlanEdit(this.name, this.mode);
  final String name;
  final TravelModeDto mode;
}

class RoutePlanDialog extends StatefulWidget {
  const RoutePlanDialog({
    super.key,
    required this.title,
    required this.name,
    this.mode = TravelModeDto.walk,
  });

  final String title;
  final String name;
  final TravelModeDto mode;

  static Future<RoutePlanEdit?> show(
    BuildContext context, {
    required String title,
    required String name,
    TravelModeDto mode = TravelModeDto.walk,
  }) => showDialog<RoutePlanEdit>(
    context: context,
    builder: (_) => RoutePlanDialog(title: title, name: name, mode: mode),
  );

  @override
  State<RoutePlanDialog> createState() => _RoutePlanDialogState();
}

class _RoutePlanDialogState extends State<RoutePlanDialog> {
  late final _name = TextEditingController(text: widget.name);
  late TravelModeDto _mode = widget.mode;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('route-plan-name'),
            controller: _name,
            decoration: InputDecoration(labelText: t.routePlanName),
          ),
          const SizedBox(height: 12),
          SegmentedButton<TravelModeDto>(
            segments: [
              ButtonSegment(
                value: TravelModeDto.walk,
                icon: const Icon(Icons.directions_walk),
                label: Text(t.navModeWalk),
              ),
              ButtonSegment(
                value: TravelModeDto.drive,
                icon: const Icon(Icons.directions_car),
                label: Text(t.navModeDrive),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('route-plan-save'),
          onPressed: () {
            final name = _name.text.trim();
            Navigator.pop(
              context,
              RoutePlanEdit(name.isEmpty ? widget.name : name, _mode),
            );
          },
          child: Text(t.save),
        ),
      ],
    );
  }
}

/// 一條路線可做的事（地圖上點路線、或在清單裡點選）。
enum RoutePlanAction { show, share, navigate, follow, edit, delete }

/// 路線動作選單；回傳選到的動作。
Future<RoutePlanAction?> showRoutePlanActions(
  BuildContext context,
  PlannedRoute r, {
  required bool canShare,
  required bool canNavigate,
  bool showOnMap = false,
  bool following = false,
}) {
  final t = AppLocalizations.of(context);
  return showModalBottomSheet<RoutePlanAction>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(r.name),
            subtitle: Text(routePlanSubtitle(t, r)),
          ),
          if (showOnMap)
            ListTile(
              key: const Key('route-plan-show'),
              leading: const Icon(Icons.map_outlined),
              title: Text(t.routePlanShowOnMap),
              onTap: () => Navigator.pop(c, RoutePlanAction.show),
            ),
          ListTile(
            key: const Key('route-plan-share'),
            enabled: canShare,
            leading: const Icon(Icons.share_outlined),
            title: Text(t.routePlanShare),
            subtitle: canShare ? null : Text(t.routePlanShareOffline),
            onTap: () => Navigator.pop(c, RoutePlanAction.share),
          ),
          if (canNavigate)
            ListTile(
              key: const Key('route-plan-navigate'),
              leading: const Icon(Icons.navigation_outlined),
              title: Text(t.routePlanNavigate),
              onTap: () => Navigator.pop(c, RoutePlanAction.navigate),
            ),
          ListTile(
            key: const Key('route-plan-follow'),
            leading: Icon(following ? Icons.flag : Icons.outlined_flag),
            title: Text(following ? t.routePlanFollowStop : t.routePlanFollow),
            subtitle: following ? null : Text(t.routePlanFollowHint),
            onTap: () => Navigator.pop(c, RoutePlanAction.follow),
          ),
          ListTile(
            key: const Key('route-plan-edit'),
            leading: const Icon(Icons.edit_outlined),
            title: Text(t.edit),
            onTap: () => Navigator.pop(c, RoutePlanAction.edit),
          ),
          ListTile(
            key: const Key('route-plan-delete'),
            leading: const Icon(Icons.delete_outline),
            title: Text(t.delete),
            onTap: () => Navigator.pop(c, RoutePlanAction.delete),
          ),
        ],
      ),
    ),
  );
}

String routePlanSubtitle(AppLocalizations t, PlannedRoute r) {
  final mode = r.mode == TravelModeDto.drive ? t.navModeDrive : t.navModeWalk;
  final parts = [
    mode,
    formatDistance(plannedRouteLengthM(r.points)),
    t.routePlanPoints(r.points.length),
    if (r.imported && r.ownerCallsign.isNotEmpty) r.ownerCallsign,
    if (r.shared) t.routePlanShared,
  ];
  return parts.join(' · ');
}

/// 路線清單（ROADMAP 1.18）。
class RoutesPage extends StatelessWidget {
  const RoutesPage({
    super.key,
    required this.controller,
    required this.onAction,
    this.canShare = false,
  });

  final RoutePlanController controller;
  final bool canShare;

  /// 執行選到的動作（顯示、分享、導航等由主畫面處理）。
  final Future<void> Function(PlannedRoute r, RoutePlanAction a) onAction;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.routePlans)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final list = controller.routes;
          if (list.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(t.routePlansEmpty, textAlign: TextAlign.center),
            );
          }
          return ListView(
            children: [
              for (final r in list)
                ListTile(
                  key: Key('route-plan-${r.uid}'),
                  leading: Icon(
                    r.mode == TravelModeDto.drive
                        ? Icons.directions_car
                        : Icons.directions_walk,
                  ),
                  title: Text(r.name),
                  subtitle: Text(routePlanSubtitle(t, r)),
                  onTap: () async {
                    final a = await showRoutePlanActions(
                      context,
                      r,
                      canShare: canShare,
                      canNavigate: true,
                      showOnMap: true,
                      following: controller.followingUid == r.uid,
                    );
                    if (a == null || !context.mounted) return;
                    if (a == RoutePlanAction.show ||
                        a == RoutePlanAction.navigate) {
                      Navigator.pop(context);
                    }
                    unawaited(onAction(r, a));
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
