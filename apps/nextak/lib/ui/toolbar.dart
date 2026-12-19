import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'display_settings.dart';

/// 「更多」裡的分類（依用途分段顯示，比較好找）。
enum ToolGroup { comms, map, ops, system }

String toolGroupLabel(AppLocalizations t, ToolGroup g) => switch (g) {
  ToolGroup.comms => t.toolGroupComms,
  ToolGroup.map => t.toolGroupMap,
  ToolGroup.ops => t.toolGroupOps,
  ToolGroup.system => t.toolGroupSystem,
};

/// 一個工具（ROADMAP 0.14）：可以放在常駐工具列，或收在「更多」裡。
/// `id` 是存檔用的穩定名稱，`key` 是畫面與測試用的 Key。
class ToolDef {
  const ToolDef({
    required this.id,
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.dot = false,
    this.color,
    this.primary = false,
    this.group = ToolGroup.system,
  });

  final String id;
  final Key key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final bool dot;
  final Color? color;

  /// 直式時畫成中間的大圓鈕（在地圖準星放標記）。
  final bool primary;

  /// 在「更多」裡顯示在哪一段。
  final ToolGroup group;
}

/// 依使用者設定把工具分成常駐（依順序）與其他。設定裡有、但這台裝置
/// 沒有的工具（例如沒開導航）略過。
({List<ToolDef> pinned, List<ToolDef> rest}) splitTools(
  List<ToolDef> all,
  List<String> pinnedIds,
) {
  final byId = {for (final t in all) t.id: t};
  final pinned = [for (final id in pinnedIds) ?byId[id]];
  final rest = [
    for (final t in all)
      if (!pinnedIds.contains(t.id)) t,
  ];
  return (pinned: pinned, rest: rest);
}

/// 「編輯工具列」：選哪些工具常駐（拖曳排序），其他收在「更多」。
class ToolbarEditPage extends StatelessWidget {
  const ToolbarEditPage({
    super.key,
    required this.settings,
    required this.tools,
  });

  final DisplaySettings settings;

  /// 這台裝置可用的所有工具（只用 id、圖示、名稱）。
  final List<ToolDef> tools;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.toolbarEdit),
        actions: [
          TextButton(
            key: const Key('toolbar-reset'),
            onPressed: () =>
                settings.setToolbar(DisplaySettings.defaultToolbar),
            child: Text(t.toolbarReset),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final split = splitTools(tools, settings.toolbar);
          final full = split.pinned.length >= DisplaySettings.maxToolbar;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SwitchListTile(
                  key: const Key('toolbar-at-bottom'),
                  title: Text(t.toolbarAtBottom),
                  subtitle: Text(t.toolbarAtBottomHint),
                  value: settings.toolbarAtBottom,
                  onChanged: settings.setToolbarAtBottom,
                ),
              ),
              SliverToBoxAdapter(
                child: ListTile(
                  title: Text(
                    t.toolbarPinned(
                      split.pinned.length,
                      DisplaySettings.maxToolbar,
                    ),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: Text(t.toolbarPinnedHint),
                ),
              ),
              SliverReorderableList(
                itemCount: split.pinned.length,
                onReorderItem: (from, to) {
                  final ids = [for (final p in split.pinned) p.id];
                  ids.insert(to, ids.removeAt(from));
                  settings.setToolbar(ids);
                },
                itemBuilder: (context, i) {
                  final tool = split.pinned[i];
                  return Material(
                    key: ValueKey('pinned-${tool.id}'),
                    child: ListTile(
                      leading: Icon(tool.icon),
                      title: Text(tool.label),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: Key('toolbar-unpin-${tool.id}'),
                            tooltip: t.toolbarUnpin,
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => settings.setToolbar([
                              for (final p in split.pinned)
                                if (p.id != tool.id) p.id,
                            ]),
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const Padding(
                              padding: EdgeInsets.all(8),
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SliverToBoxAdapter(child: Divider()),
              SliverToBoxAdapter(
                child: ListTile(
                  title: Text(
                    t.toolbarInMore,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: full ? Text(t.toolbarFull) : null,
                ),
              ),
              SliverList.list(
                children: [
                  for (final tool in split.rest)
                    ListTile(
                      leading: Icon(tool.icon),
                      title: Text(tool.label),
                      trailing: IconButton(
                        key: Key('toolbar-pin-${tool.id}'),
                        tooltip: t.toolbarPin,
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: full
                            ? null
                            : () => settings.setToolbar([
                                for (final p in split.pinned) p.id,
                                tool.id,
                              ]),
                      ),
                    ),
                ],
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }
}
