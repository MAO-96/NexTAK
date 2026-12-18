import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 地圖上的浮動方形按鈕（圖層、定位）。至少 56×56，戴手套也按得到。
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
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: NexTakColors.hud,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: NexTakColors.hudBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: kNexTakTouch,
            height: label == null ? kNexTakTouch : kNexTakTouch + 10,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.rotate(
                  angle: iconAngle,
                  child: Icon(icon, size: 26, color: color),
                ),
                if (label case final l?)
                  Text(
                    l,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: color),
                  ),
              ],
            ),
          ),
        ),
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
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: NexTakColors.hudBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (teamColor != null) ...[
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: teamColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white54),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (callsign.isNotEmpty) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      callsign,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                // 晶片多時換行，不會溢出畫面。
                Flexible(
                  child: Wrap(
                    spacing: 10,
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
    final scheme = Theme.of(context).colorScheme;
    Widget cell(DockItem d) {
      if (!d.primary) return Expanded(child: _DockCell(item: d));
      return SizedBox(
        width: 88,
        child: Center(
          child: Tooltip(
            message: d.label,
            child: Material(
              key: d.key,
              color: scheme.primary,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              elevation: 4,
              child: InkWell(
                onTap: d.onTap,
                child: SizedBox.square(
                  dimension: 64,
                  child: Icon(d.icon, size: 32, color: scheme.onPrimary),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: scheme.surfaceContainerLow,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(children: [...items.map(cell), cell(more)]),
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
    final scheme = Theme.of(context).colorScheme;
    Widget cell(DockItem d) => SizedBox(
      width: 72,
      height: 64,
      child: Material(
        color: d.key == selected
            ? scheme.primary.withValues(alpha: 0.25)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: _DockCell(item: d),
      ),
    );
    return Material(
      color: NexTakColors.hud,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: NexTakColors.hudBorder),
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
  const _DockCell({required this.item});

  final DockItem item;

  @override
  Widget build(BuildContext context) {
    final d = item;
    final color = d.color ?? Theme.of(context).colorScheme.onSurface;
    return InkWell(
      key: d.key,
      onTap: d.onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Badge(
            isLabelVisible: d.badge > 0 || d.dot,
            smallSize: 8,
            label: d.badge > 0 ? Text('${d.badge}') : null,
            child: Icon(d.icon, size: 28, color: color),
          ),
          const SizedBox(height: 4),
          Text(
            d.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: color),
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
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: dot,
                smallSize: 8,
                child: Icon(icon, size: 32, color: color ?? scheme.primary),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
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
        leading: Icon(icon, color: color, size: 32),
        title: Text(title),
        subtitle: Text(status, style: TextStyle(color: color)),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

/// 地圖中央的十字準星：標記按鈕放在這個位置。
class Crosshair extends StatelessWidget {
  const Crosshair({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Center(
        child: Icon(
          Icons.add,
          size: 36,
          color: Color(0xCCFFFFFF),
          shadows: [Shadow(blurRadius: 3)],
        ),
      ),
    );
  }
}
