import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../geo.dart';

double _mercY(double lat) {
  final r = lat.clamp(-85.05112878, 85.05112878) * math.pi / 180;
  return math.log(math.tan(math.pi / 4 + r / 2));
}

double _latOf(double y) =>
    (2 * math.atan(math.exp(y)) - math.pi / 2) * 180 / math.pi;

/// 地圖畫面（北朝上、未傾斜）上的一個框（以畫面比例 0–1 表示）換成經緯度範圍。
/// 經度線性；緯度依 Web Mercator 換算（畫面上下等距不等於緯度等距）。
GeoBounds boundsFromFraction(GeoBounds view, Rect f) {
  var east = view.east;
  if (east < view.west) east += 360; // 跨換日線
  final w = east - view.west;
  double lon(double x) {
    final v = view.west + w * x;
    return v > 180 ? v - 360 : v;
  }

  final yn = _mercY(view.north);
  final ys = _mercY(view.south);
  double lat(double y) => _latOf(yn + (ys - yn) * y);
  return GeoBounds(
    west: lon(f.left),
    east: lon(f.right),
    north: lat(f.top),
    south: lat(f.bottom),
  );
}

/// 下載範圍選取（ROADMAP 1.37）：地圖上一個可拖曳四角調整的框，框外變暗；
/// 地圖本身仍可拖曳、縮放來移動範圍。按「下一步」回傳框（畫面比例）。
class AreaSelector extends StatefulWidget {
  const AreaSelector({super.key, required this.onCancel, required this.onNext});

  final VoidCallback onCancel;
  final ValueChanged<Rect> onNext;

  @override
  State<AreaSelector> createState() => _AreaSelectorState();
}

class _AreaSelectorState extends State<AreaSelector> {
  /// 框（畫面比例）。
  Rect _f = const Rect.fromLTRB(0.12, 0.22, 0.88, 0.70);

  /// 框最小邊長（畫面比例），避免縮成一條線。
  static const _min = 0.08;

  void _drag(int corner, Offset delta, Size size) {
    final dx = delta.dx / size.width;
    final dy = delta.dy / size.height;
    var l = _f.left, t = _f.top, r = _f.right, b = _f.bottom;
    if (corner == 0 || corner == 3) l = (l + dx).clamp(0.0, r - _min);
    if (corner == 1 || corner == 2) r = (r + dx).clamp(l + _min, 1.0);
    if (corner == 0 || corner == 1) t = (t + dy).clamp(0.0, b - _min);
    if (corner == 2 || corner == 3) b = (b + dy).clamp(t + _min, 1.0);
    setState(() => _f = Rect.fromLTRB(l, t, r, b));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final rect = Rect.fromLTRB(
          _f.left * size.width,
          _f.top * size.height,
          _f.right * size.width,
          _f.bottom * size.height,
        );
        Widget handle(int corner, Offset at) => Positioned(
          left: at.dx - 28,
          top: at.dy - 28,
          child: GestureDetector(
            key: Key('area-corner-$corner'),
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => _drag(corner, d.delta, size),
            child: SizedBox.square(
              dimension: 56,
              child: Center(
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ),
          ),
        );
        final pad = MediaQuery.paddingOf(context);
        return Stack(
          key: const Key('area-selector'),
          children: [
            // 框外變暗、框線；不攔截手勢，地圖照常拖曳縮放。
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ShadePainter(rect, scheme.primary),
                ),
              ),
            ),
            handle(0, rect.topLeft),
            handle(1, rect.topRight),
            handle(2, rect.bottomRight),
            handle(3, rect.bottomLeft),
            Positioned(
              left: 12 + pad.left,
              right: 12 + pad.right,
              top: pad.top + 12,
              child: Material(
                color: NexTakColors.hud,
                borderRadius: BorderRadius.circular(NexTakRadius.m),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(t.areaSelectHint, textAlign: TextAlign.center),
                ),
              ),
            ),
            Positioned(
              left: 12 + pad.left,
              right: 12 + pad.right,
              bottom: 16 + pad.bottom,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('area-cancel'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(kNexTakTouch),
                        backgroundColor: NexTakColors.hud,
                      ),
                      onPressed: widget.onCancel,
                      child: Text(t.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('area-next'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(kNexTakTouch),
                      ),
                      onPressed: () => widget.onNext(_f),
                      child: Text(t.areaSelectNext),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ShadePainter extends CustomPainter {
  _ShadePainter(this.rect, this.color);

  final Rect rect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(outside, Paint()..color = const Color(0x66000000));
    canvas.drawRect(
      rect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ShadePainter old) =>
      old.rect != rect || old.color != color;
}
