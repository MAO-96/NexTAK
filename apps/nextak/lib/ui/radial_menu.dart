import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 圓形快捷選單的一個按鈕（ROADMAP 1.35）。
class RadialItem {
  const RadialItem({
    required this.id,
    required this.icon,
    required this.label,
    this.color,
  });

  final String id;
  final IconData icon;
  final String label;
  final Color? color;
}

/// 圓環半徑與按鈕大小（觸控區至少 56 dp）。
const double kRadialRadius = 100;
const double _button = 56;

/// 圓心與各按鈕中心：按鈕從正上方順時針平均分布；圓心往內推，讓整圈
/// （含按鈕下方文字）都在畫面內。
({Offset center, List<Offset> buttons}) radialLayout(
  Offset at,
  int n,
  Size size, {
  double radius = kRadialRadius,
  EdgeInsets padding = EdgeInsets.zero,
}) {
  const margin = _button / 2 + 24;
  final minX = padding.left + radius + margin;
  final maxX = size.width - padding.right - radius - margin;
  final minY = padding.top + radius + margin;
  // 下方多留一行座標說明的空間。
  final maxY = size.height - padding.bottom - radius - margin - 28;
  final c = Offset(
    minX > maxX ? size.width / 2 : at.dx.clamp(minX, maxX),
    minY > maxY ? size.height / 2 : at.dy.clamp(minY, maxY),
  );
  return (
    center: c,
    buttons: [
      for (var i = 0; i < n; i++)
        c + Offset.fromDirection(-math.pi / 2 + 2 * math.pi * i / n, radius),
    ],
  );
}

/// 長按地圖時圍繞手指的圓形快捷鈕：常用動作一按就到，中間「更多」開完整清單。
/// 點空白處關閉。
class RadialMenu extends StatelessWidget {
  const RadialMenu({
    super.key,
    required this.at,
    required this.items,
    required this.onSelect,
    required this.onMore,
    required this.onDismiss,
    required this.moreLabel,
    this.title,
  });

  /// 長按的位置（本元件座標）。
  final Offset at;
  final List<RadialItem> items;
  final ValueChanged<String> onSelect;
  final VoidCallback onMore;
  final VoidCallback onDismiss;
  final String moreLabel;

  /// 圓心下方的說明（例如座標）。
  final String? title;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final layout = radialLayout(
          at,
          items.length,
          size,
          padding: MediaQuery.paddingOf(context),
        );
        final c = layout.center;
        Widget button({
          required Key key,
          required IconData icon,
          required String label,
          required VoidCallback onTap,
          required Offset pos,
          Color? color,
          bool filled = false,
        }) {
          return Positioned(
            left: pos.dx - 48,
            top: pos.dy - _button / 2,
            width: 96,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  // 中間的「更多」用主色細框，與底部列的主要動作一致。
                  color: filled
                      ? Color.alphaBlend(
                          NexTakColors.accent.withValues(alpha: 0.18),
                          NexTakColors.hud,
                        )
                      : NexTakColors.hud,
                  shape: CircleBorder(
                    side: BorderSide(
                      color: filled
                          ? NexTakColors.accent
                          : NexTakColors.hudBorder,
                      width: filled ? 1.2 : 1,
                    ),
                  ),
                  elevation: 3,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: key,
                    onTap: onTap,
                    child: SizedBox.square(
                      dimension: _button,
                      child: Icon(
                        icon,
                        size: 26,
                        color: filled ? NexTakColors.accent : color,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: NexTakColors.hud,
                    borderRadius: BorderRadius.circular(NexTakRadius.s),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          );
        }

        return Stack(
          key: const Key('radial-menu'),
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: const Key('radial-scrim'),
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: const ColoredBox(color: Color(0x33000000)),
              ),
            ),
            // 長按的位置。
            Positioned(
              left: at.dx - 6,
              top: at.dy - 6,
              child: IgnorePointer(
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: NexTakColors.warn,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ),
            for (final (i, it) in items.indexed)
              button(
                key: Key('radial-${it.id}'),
                icon: it.icon,
                label: it.label,
                color: it.color,
                pos: layout.buttons[i],
                onTap: () => onSelect(it.id),
              ),
            button(
              key: const Key('radial-more'),
              icon: Icons.more_horiz,
              label: moreLabel,
              pos: c,
              filled: true,
              onTap: onMore,
            ),
            if (title case final s?)
              Positioned(
                left: c.dx - 120,
                width: 240,
                top: c.dy + kRadialRadius + 52,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: NexTakColors.hud,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      s,
                      key: const Key('radial-title'),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
