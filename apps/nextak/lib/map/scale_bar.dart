import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ui/theme.dart';

/// 地球赤道周長（公尺）。MapLibre 的 zoom 以 512 px 圖磚為準。
const double _earthCircumference = 40075016.686;

/// 這個緯度與縮放下，一個邏輯像素代表幾公尺。
double metersPerPixel(double lat, double zoom) =>
    _earthCircumference *
    math.cos(lat * math.pi / 180).abs() /
    (512 * math.pow(2, zoom));

/// 比例尺（ROADMAP 1.32）：不超過 [maxPx] 的最大「1、2、5 × 10ⁿ」公尺長度，
/// 回傳 (公尺, 像素)。
(double, double) scaleBarFor(double lat, double zoom, {double maxPx = 96}) {
  final mpp = metersPerPixel(lat, zoom);
  if (mpp <= 0 || !mpp.isFinite) return (0, 0);
  final maxM = mpp * maxPx;
  final exp = math.pow(10, (math.log(maxM) / math.ln10).floor()).toDouble();
  var nice = exp;
  for (final f in const [5.0, 2.0, 1.0]) {
    if (f * exp <= maxM) {
      nice = f * exp;
      break;
    }
  }
  return (nice, nice / mpp);
}

String formatScale(double m) {
  if (m >= 1000) {
    final km = m / 1000;
    return '${km == km.roundToDouble() ? km.toStringAsFixed(0) : km.toStringAsFixed(1)} km';
  }
  return '${m.toStringAsFixed(0)} m';
}

/// 地圖左下的比例尺：一條有端點的線加距離。
class ScaleBar extends StatelessWidget {
  const ScaleBar({super.key, required this.lat, required this.zoom});

  final double lat;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final (m, px) = scaleBarFor(lat, zoom);
    if (m <= 0) return const SizedBox.shrink();
    final color = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(
        color: NexTakColors.hud,
        borderRadius: BorderRadius.circular(NexTakRadius.s),
        border: Border.all(color: NexTakColors.hudBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatScale(m),
            key: const Key('scale-bar-label'),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: px,
            height: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: color, width: 2),
                  right: BorderSide(color: color, width: 2),
                  bottom: BorderSide(color: color, width: 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
