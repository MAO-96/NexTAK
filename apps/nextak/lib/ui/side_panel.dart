import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'display_settings.dart';
import 'theme.dart';

/// 疊在地圖上的半屏面板（ROADMAP 0.14）：聊天、工具清單等不必蓋住整個地圖的畫面。
/// 橫式在右側、直式在下方；面板內有自己的頁面堆疊（例如聊天列表 → 對話），
/// 背景透明度可調（DisplaySettings.panelOpacity），文字保持清楚。
class SidePanel extends StatelessWidget {
  const SidePanel({
    super.key,
    required this.navigatorKey,
    required this.root,
    required this.onClose,
    this.onExpand,
    this.settings,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final WidgetBuilder root;
  final VoidCallback onClose;

  /// 改成全螢幕開啟；null 時不顯示按鈕。
  final VoidCallback? onExpand;
  final DisplaySettings? settings;

  Future<void> _pickOpacity(BuildContext context) async {
    final s = settings;
    if (s == null) return;
    final t = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.panelOpacity),
        content: ListenableBuilder(
          listenable: s,
          builder: (context, _) => Slider(
            key: const Key('panel-opacity-slider'),
            value: s.panelOpacity,
            min: DisplaySettings.minPanelOpacity,
            max: 1,
            divisions: 6,
            label: '${(s.panelOpacity * 100).round()}%',
            onChanged: s.setPanelOpacity,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(MaterialLocalizations.of(c).okButtonLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: settings ?? _never,
      builder: (context, _) {
        final alpha =
            settings?.panelOpacity ?? DisplaySettings.defaultPanelOpacity;
        final base = Theme.of(context);
        final bg = base.colorScheme.surface.withValues(alpha: alpha);
        final theme = base.copyWith(
          scaffoldBackgroundColor: Colors.transparent,
          canvasColor: Colors.transparent,
          appBarTheme: base.appBarTheme.copyWith(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
          ),
        );
        return Material(
          key: const Key('side-panel'),
          color: bg,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NexTakRadius.m),
            side: const BorderSide(color: NexTakColors.hudBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Icon(Icons.drag_handle, color: base.colorScheme.outline),
                    const Spacer(),
                    if (settings != null)
                      IconButton(
                        key: const Key('panel-opacity'),
                        tooltip: t.panelOpacity,
                        icon: const Icon(Icons.opacity, size: 20),
                        onPressed: () => _pickOpacity(context),
                      ),
                    if (onExpand != null)
                      IconButton(
                        key: const Key('panel-expand'),
                        tooltip: t.panelExpand,
                        icon: const Icon(Icons.open_in_full, size: 20),
                        onPressed: onExpand,
                      ),
                    IconButton(
                      key: const Key('panel-close'),
                      tooltip: t.panelClose,
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
              Expanded(
                // 外層已經避開鍵盤與系統列，面板內的頁面不要再扣一次。
                child: MediaQuery.removeViewInsets(
                  context: context,
                  removeLeft: true,
                  removeTop: true,
                  removeRight: true,
                  removeBottom: true,
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    removeTop: true,
                    removeRight: true,
                    removeBottom: true,
                    child: Theme(
                      data: theme,
                      child: Navigator(
                        key: navigatorKey,
                        onGenerateRoute: (_) =>
                            MaterialPageRoute<void>(builder: root),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

final _never = ChangeNotifier();
