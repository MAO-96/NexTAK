import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart' show bearingDegrees, distanceMeters;
import '../ui/theme.dart';
import 'heading.dart';
import 'nav_controller.dart';
import 'nav_text.dart';

/// 箭頭相對螢幕上方要轉幾度：有手機朝向時是「目標方位 − 朝向」，
/// 沒有時以北方為上，直接用目標方位。
double pointerAngleDeg(double targetBearing, double? heading) =>
    ((targetBearing - (heading ?? 0)) % 360 + 360) % 360;

/// 導航方向箭頭（步行看方位用）：放在螢幕角落，指向下一個轉彎（沒有時指向目的地），
/// 顯示距離。Android 依手機朝向轉動；沒有指南針時以北方為上並標示。
class NavPointer extends StatefulWidget {
  const NavPointer({
    super.key,
    required this.controller,
    this.heading = const DeviceHeadingSource(),
  });

  final NavController controller;
  final HeadingSource heading;

  @override
  State<NavPointer> createState() => _NavPointerState();
}

class _NavPointerState extends State<NavPointer> with WidgetsBindingObserver {
  StreamSubscription<double>? _sub;
  double? _heading;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
  }

  /// App 到背景（或關螢幕）時關掉指南針省電，回到前景再開。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_sub == null) _listen();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _sub?.cancel();
      _sub = null;
    }
  }

  void _listen() {
    final fix = widget.controller.fix;
    _sub = widget.heading
        .headings(lat: fix?.lat, lon: fix?.lon)
        .listen(
          (h) {
            if (mounted) setState(() => _heading = h);
          },
          onError: (Object _) {
            if (mounted) setState(() => _heading = null);
          },
        );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final fix = c.fix;
        final target = c.pointerTarget;
        if (fix == null || target == null) return const SizedBox.shrink();
        final bearing = bearingDegrees(
          fix.lat,
          fix.lon,
          target.lat,
          target.lon,
        );
        final dist = distanceMeters(fix.lat, fix.lon, target.lat, target.lon);
        final angle = pointerAngleDeg(bearing, _heading);
        return Material(
          key: const Key('nav-pointer'),
          color: NexTakColors.hud,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: NexTakColors.hudBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: t.navPointerLabel(angle.round()),
                  child: Transform.rotate(
                    key: const Key('nav-pointer-arrow'),
                    angle: angle * math.pi / 180,
                    child: const Icon(
                      Icons.navigation,
                      size: 56,
                      color: NexTakColors.accent,
                    ),
                  ),
                ),
                Text(
                  distanceText(t, dist),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  _heading == null ? t.navPointerNorthUp : t.navPointerNext,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
