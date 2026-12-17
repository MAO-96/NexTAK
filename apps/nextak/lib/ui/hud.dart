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
  });

  final IconData icon;
  final String tooltip;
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
          child: SizedBox.square(
            dimension: kNexTakTouch,
            child: Icon(icon, size: 28, color: color),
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
      shape: const StadiumBorder(
        side: BorderSide(color: NexTakColors.hudBorder),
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
                for (final (i, c) in chips.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  c,
                ],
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
  });

  final Key key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 未讀數；0 不顯示。
  final int badge;

  /// 只顯示小紅點（例如有新版）。
  final bool dot;
  final Color? color;
}

/// 底部操作列：左右各兩格、中間一顆大的主要動作（標記）。拇指單手可及。
class BottomDock extends StatelessWidget {
  const BottomDock({
    super.key,
    required this.left,
    required this.right,
    this.primary,
  });

  final List<DockItem> left;
  final List<DockItem> right;

  /// 中間的大按鈕；null 時不留空位。
  final DockItem? primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget cell(DockItem d) => Expanded(child: _DockCell(item: d));
    return Material(
      color: scheme.surfaceContainerLow,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          // 左右兩組等寬，主要按鈕永遠在正中央。
          child: Row(
            children: [
              Expanded(child: Row(children: left.map(cell).toList())),
              if (primary case final p?)
                SizedBox(
                  width: 88,
                  child: Center(
                    child: Tooltip(
                      message: p.label,
                      child: Material(
                        key: p.key,
                        color: scheme.primary,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        elevation: 4,
                        child: InkWell(
                          onTap: p.onTap,
                          child: SizedBox.square(
                            dimension: 64,
                            child: Icon(
                              p.icon,
                              size: 32,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Expanded(child: Row(children: right.map(cell).toList())),
            ],
          ),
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
