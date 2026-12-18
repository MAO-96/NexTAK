import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart';
import '../tak/tak_controller.dart' show TakUnit;
import '../tak/team.dart';
import '../ui/unit_age.dart';

/// 隊友名單的一列（ROADMAP 1.34）。
class RosterEntry {
  const RosterEntry({
    required this.unit,
    required this.freshness,
    this.distanceM,
    this.bearingDeg,
  });

  final TakUnit unit;
  final UnitFreshness freshness;

  /// 離自己的距離與方位；沒有自己的定位時為 null。
  final double? distanceM;
  final double? bearingDeg;
}

/// 只列隊友（不含標記），由近到遠；沒有定位時依呼號。已過期的排最後。
List<RosterEntry> buildRoster(
  Iterable<TakUnit> units, {
  required int nowMs,
  (double, double)? from,
}) {
  final out = [
    for (final u in units)
      if (u.isContact)
        RosterEntry(
          unit: u,
          freshness: unitFreshness(
            nowMs: nowMs,
            receivedMs: u.receivedMs,
            staleMs: u.staleMs,
            agingAfter: u.agingAfter,
          ),
          distanceM: from == null
              ? null
              : distanceMeters(from.$1, from.$2, u.lat, u.lon),
          bearingDeg: from == null
              ? null
              : bearingDegrees(from.$1, from.$2, u.lat, u.lon),
        ),
  ];
  out.sort((a, b) {
    final sa = a.freshness == UnitFreshness.stale ? 1 : 0;
    final sb = b.freshness == UnitFreshness.stale ? 1 : 0;
    if (sa != sb) return sa - sb;
    final da = a.distanceM;
    final db = b.distanceM;
    if (da != null && db != null && da != db) return da.compareTo(db);
    return a.unit.callsign.toLowerCase().compareTo(
      b.unit.callsign.toLowerCase(),
    );
  });
  return out;
}

Color? _hex(String? hex) => hex == null
    ? null
    : Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

/// 隊友名單：顏色、呼號、角色、距離方位、最後更新。點選回傳 uid。
class RosterPage extends StatefulWidget {
  const RosterPage({
    super.key,
    required this.listenable,
    required this.units,
    required this.from,
  });

  /// 隊友位置變動時重畫（TAK、Mesh 控制器）。
  final Listenable listenable;
  final Iterable<TakUnit> Function() units;
  final (double, double)? Function() from;

  @override
  State<RosterPage> createState() => _RosterPageState();
}

class _RosterPageState extends State<RosterPage> {
  /// 沒有新資料時也定期重算：過期淡化、更新時間、自己移動後的距離方位。
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.roster)),
      body: ListenableBuilder(
        listenable: widget.listenable,
        builder: (context, _) {
          final now = DateTime.now().toUtc().millisecondsSinceEpoch;
          final rows = buildRoster(
            widget.units(),
            nowMs: now,
            from: widget.from(),
          );
          if (rows.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  t.rosterEmpty,
                  key: const Key('roster-empty'),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    t.rosterCount(rows.length),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                );
              }
              final r = rows[i - 1];
              final u = r.unit;
              final min = minutesSince(nowMs: now, receivedMs: u.receivedMs);
              final team = u.team;
              final info = [
                if (team != null)
                  t.unitTeamRole(
                    teamColorLabel(t, team),
                    teamRoleLabel(t, u.role ?? defaultRole),
                  ),
                if (r.distanceM case final d?)
                  '${formatDistance(d)} ${formatBearing(r.bearingDeg!)}',
                if (r.freshness == UnitFreshness.stale)
                  t.unitStale(min)
                else if (min >= 1)
                  t.unitUpdatedAgo(min),
              ];
              return Opacity(
                opacity: unitOpacity(r.freshness),
                child: ListTile(
                  key: Key('roster-${u.uid}'),
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor:
                        _hex(teamColorHex(team)) ??
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  title: Text(u.callsign),
                  subtitle: Text(info.join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, u.uid),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
