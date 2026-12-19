import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 地圖上的浮動方形按鈕（圖層、定位）。至少 56×56，戴手套也按得到。
///
/// 放在 [MapButtonGroup] 裡時不畫自己的外框，由群組畫一個共同的外框。
class MapButton extends StatelessWidget {
  const MapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.label,
    this.iconAngle = 0,
  });

  final IconData icon;
  final String tooltip;

  /// 圖示旋轉（弧度，順時針），指北針用。
  final double iconAngle;

  /// 圖示下方的短字（圖層、3D、定位），不用猜圖示意思。
  final String? label;
  final VoidCallback onPressed;

  /// 狀態色（啟用中、注意）；沒有時用一般文字色。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final grouped =
        context.findAncestorWidgetOfExactType<_GroupScope>() != null;
    final fg = color ?? NexTakColors.text;
    final body = InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onPressed();
      },
      child: SizedBox(
        width: kNexTakTouch,
        height: label == null ? kNexTakTouch : kNexTakTouch + 8,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.rotate(
              angle: iconAngle,
              child: Icon(icon, size: 24, color: fg),
            ),
            if (label case final l?) ...[
              const SizedBox(height: 3),
              Text(
                l,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color ?? NexTakColors.textDim,
                  fontSize: 10.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Tooltip(
      message: tooltip,
      child: grouped
          ? Material(type: MaterialType.transparency, child: body)
          : Material(
              color: NexTakColors.hud,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(NexTakRadius.m)),
                side: BorderSide(color: NexTakColors.hudBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: body,
            ),
    );
  }
}

class _GroupScope extends InheritedWidget {
  const _GroupScope({required super.child});

  @override
  bool updateShouldNotify(_GroupScope oldWidget) => false;
}

/// 幾個相關的地圖按鈕疊成一組，共用一個外框，中間細線分隔（圖層＋3D）。
class MapButtonGroup extends StatelessWidget {
  const MapButtonGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: NexTakColors.hud,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(NexTakRadius.m)),
        side: BorderSide(color: NexTakColors.hudBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: _GroupScope(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                const SizedBox(
                  width: kNexTakTouch - 16,
                  child: Divider(height: 1, color: NexTakColors.hudBorder),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// 分段標題：小字、加字距、次要文字色（「更多」、設定頁的段落）。
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.padding});

  final String text;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Container(width: 3, height: 12, color: NexTakColors.accent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: NexTakColors.textDim, letterSpacing: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// 頂端狀態列上的一個小標籤：圖示＋文字，以顏色表示狀態。
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// 頂端狀態列：呼號、隊伍色、各連線狀態。整條可點，打開連線面板。
class StatusBar extends StatelessWidget {
  const StatusBar({
    super.key,
    required this.callsign,
    required this.teamColor,
    required this.chips,
    required this.onTap,
  });

  final String callsign;
  final Color? teamColor;
  final List<Widget> chips;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: NexTakColors.hud,
      // 狀態多時會換行，用圓角矩形（兩行時仍好看）。
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(NexTakRadius.m)),
        side: BorderSide(color: NexTakColors.hudBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 隊伍色是左邊一條直色條，低調但一眼看得出來。
                if (teamColor != null) ...[
                  Container(
                    width: 4,
                    height: 20,
                    decoration: BoxDecoration(
                      color: teamColor,
                      borderRadius: BorderRadius.circular(2),
                      // 深藍、暗紅等深色隊伍在深色底上也看得到。
                      border: Border.all(color: Colors.white38, width: 0.8),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (callsign.isNotEmpty) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      callsign,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  if (chips.isNotEmpty)
                    Container(
                      width: 1,
                      height: 16,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: NexTakColors.hudBorder,
                    ),
                ],
                // 晶片多時換行，不會溢出畫面。
                Flexible(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: chips,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部操作列的一格。
class DockItem {
  const DockItem({
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.dot = false,
    this.color,
    this.primary = false,
  });

  final Key key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 直式底部列畫成中間的大圓鈕。
  final bool primary;

  /// 未讀數；0 不顯示。
  final int badge;

  /// 只顯示小紅點（例如有新版）。
  final bool dot;
  final Color? color;
}

/// 底部操作列（直式）：使用者自訂的常駐工具（ROADMAP 0.14）加最右邊的「更多」。
/// `primary` 的工具（在準星放標記）畫成大圓鈕。拇指單手可及。
class BottomDock extends StatelessWidget {
  const BottomDock({super.key, required this.items, required this.more});

  final List<DockItem> items;
  final DockItem more;

  @override
  Widget build(BuildContext context) {
    Widget cell(DockItem d) {
      if (!d.primary) return Expanded(child: _DockCell(item: d));
      // 主要動作（在準星放標記）：主色細框的方鈕，不用大圓色塊搶眼。
      return SizedBox(
        width: 84,
        child: Center(
          child: Tooltip(
            message: d.label,
            child: Material(
              key: d.key,
              color: NexTakColors.accent.withValues(alpha: 0.14),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(NexTakRadius.m)),
                side: BorderSide(color: NexTakColors.accent, width: 1.2),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  d.onTap();
                },
                child: SizedBox.square(
                  dimension: 58,
                  child: Icon(d.icon, size: 28, color: NexTakColors.accent),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: NexTakColors.base,
        border: Border(top: BorderSide(color: NexTakColors.hairline)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 72,
            child: Row(children: [...items.map(cell), cell(more)]),
          ),
        ),
      ),
    );
  }
}

/// 橫式工具列（右上角，ROADMAP 0.14）：常駐工具一排，每個都有圖示與短名稱，
/// 最右邊是「更多」。`selected` 的工具（例如面板開著的聊天）加底色。
class TopToolbar extends StatelessWidget {
  const TopToolbar({
    super.key,
    required this.items,
    required this.more,
    this.selected,
  });

  final List<DockItem> items;
  final DockItem more;
  final Key? selected;

  @override
  Widget build(BuildContext context) {
    Widget cell(DockItem d) => SizedBox(
      width: 68,
      height: 62,
      child: Material(
        color: d.key == selected
            ? NexTakColors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(NexTakRadius.s),
        clipBehavior: Clip.antiAlias,
        child: _DockCell(item: d, selected: d.key == selected),
      ),
    );
    return Material(
      color: NexTakColors.hud,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(NexTakRadius.m)),
        side: BorderSide(color: NexTakColors.hudBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [...items.map(cell), cell(more)],
        ),
      ),
    );
  }
}

class _DockCell extends StatelessWidget {
  const _DockCell({required this.item, this.selected = false});

  final DockItem item;

  /// 目前打開的工具（例如面板開著的聊天）：圖示與文字用主色。
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final d = item;
    final color =
        d.color ?? (selected ? NexTakColors.accent : NexTakColors.text);
    return InkWell(
      key: d.key,
      onTap: () {
        HapticFeedback.selectionClick();
        d.onTap();
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Badge(
            isLabelVisible: d.badge > 0 || d.dot,
            smallSize: 8,
            label: d.badge > 0 ? Text('${d.badge}') : null,
            child: Icon(d.icon, size: 24, color: color),
          ),
          const SizedBox(height: 5),
          Text(
            d.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: d.color ?? (selected ? color : NexTakColors.textDim),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「更多」面板裡的一格大圖示。
class ToolTile extends StatelessWidget {
  const ToolTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.dot = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dot;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: NexTakColors.surfaceMid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(NexTakRadius.m)),
        side: BorderSide(color: NexTakColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: dot,
                smallSize: 8,
                child: Icon(icon, size: 28, color: color ?? NexTakColors.text),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: color ?? NexTakColors.textDim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 連線面板裡的一張卡：圖示、名稱、狀態，點進設定頁。
class LinkCard extends StatelessWidget {
  const LinkCard({
    super.key,
    required this.icon,
    required this.title,
    required this.status,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String status;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: NexTakColors.text, size: 28),
        title: Text(title),
        subtitle: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(status, style: TextStyle(color: color)),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

/// 地圖中央的準星：四段短線留出中心，中心一個小點，標記放在這個位置。
class Crosshair extends StatelessWidget {
  const Crosshair({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Center(
        child: SizedBox.square(
          dimension: 44,
          child: CustomPaint(painter: _ReticlePainter()),
        ),
      ),
    );
  }
}

class _ReticlePainter extends CustomPainter {
  const _ReticlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const gap = 6.0;
    void ticks(Paint p) {
      for (final d in const [
        Offset(1, 0),
        Offset(-1, 0),
        Offset(0, 1),
        Offset(0, -1),
      ]) {
        canvas.drawLine(c + d * gap, c + d * r, p);
      }
      canvas.drawCircle(c, 1.6, p..style = PaintingStyle.fill);
    }

    // 深色外描邊讓準星在淺色與深色地圖上都看得清楚。
    ticks(
      Paint()
        ..color = const Color(0x99000000)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    ticks(
      Paint()
        ..color = NexTakColors.text
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ReticlePainter oldDelegate) => false;
}
