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
class NavPointer extends StatelessWidget {
  const NavPointer({
    super.key,
    required this.controller,
    this.heading = const DeviceHeadingSource(),
  });

  final NavController controller;
  final HeadingSource heading;

  @override
  Widget build(BuildContext context) => DirectionPointer(
    keyPrefix: 'nav-pointer',
    listenable: controller,
    heading: heading,
    from: () => switch (controller.fix) {
      final f? => (f.lat, f.lon),
      null => null,
    },
    target: () => switch (controller.pointerTarget) {
      final p? => (p.lat, p.lon),
      null => null,
    },
  );
}

/// 指向某個目標的方向箭頭（導航、沿路線前進共用）：依手機朝向轉動，顯示距離。
class DirectionPointer extends StatefulWidget {
  const DirectionPointer({
    super.key,
    required this.keyPrefix,
    required this.listenable,
    required this.from,
    required this.target,
    this.heading = const DeviceHeadingSource(),
    this.caption,
    this.onClose,
  });

  /// 元件 Key 前綴（外框 `<prefix>`、箭頭 `<prefix>-arrow`）。
  final String keyPrefix;

  /// 位置或目標改變時重畫。
  final Listenable listenable;
  final (double, double)? Function() from;
  final (double, double)? Function() target;
  final HeadingSource heading;

  /// 距離下方的說明；null 時顯示「下一個轉彎」或「北方朝上」。
  final String? Function()? caption;

  /// 有值時右上角顯示關閉鈕。
  final VoidCallback? onClose;

  @override
  State<DirectionPointer> createState() => _DirectionPointerState();
}

class _DirectionPointerState extends State<DirectionPointer>
    with WidgetsBindingObserver {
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
    final from = widget.from();
    _sub = widget.heading
        .headings(lat: from?.$1, lon: from?.$2)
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
      listenable: widget.listenable,
      builder: (context, _) {
        final from = widget.from();
        final target = widget.target();
        if (from == null || target == null) return const SizedBox.shrink();
        final bearing = bearingDegrees(from.$1, from.$2, target.$1, target.$2);
        final dist = distanceMeters(from.$1, from.$2, target.$1, target.$2);
        final angle = pointerAngleDeg(bearing, _heading);
        final custom = widget.caption?.call();
        // 沒有朝向感測器時箭頭以北朝上為準，一定要讓使用者知道。
        final caption = custom == null
            ? (_heading == null ? t.navPointerNorthUp : t.navPointerNext)
            : (_heading == null ? '$custom\n${t.navPointerNorthUp}' : custom);
        return Material(
          key: Key(widget.keyPrefix),
          color: NexTakColors.hud,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NexTakRadius.m),
            side: const BorderSide(color: NexTakColors.hudBorder),
          ),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  8,
                  8,
                  widget.onClose == null ? 8 : 28,
                  8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      label: t.navPointerLabel(angle.round()),
                      child: Transform.rotate(
                        key: Key('${widget.keyPrefix}-arrow'),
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Text(
                        caption,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onClose case final close?)
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    key: Key('${widget.keyPrefix}-close'),
                    tooltip: t.panelClose,
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close),
                    onPressed: close,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
