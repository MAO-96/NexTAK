import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/main.dart';
import 'package:nextak/ui/display_settings.dart';
import 'package:nextak/ui/hud.dart';
import 'package:nextak/ui/toolbar.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

ToolDef tool(String id) =>
    ToolDef(id: id, key: Key(id), icon: Icons.star, label: id, onTap: () {});

void main() {
  test('依設定分成常駐與更多：照設定順序，裝置沒有的工具略過', () {
    final all = [tool('a'), tool('b'), tool('c'), tool('d')];
    final s = splitTools(all, ['c', 'x', 'a']);
    expect(s.pinned.map((t) => t.id), ['c', 'a']);
    expect(s.rest.map((t) => t.id), ['b', 'd']);
  });

  test('工具列與面板透明度存檔；上限與範圍', () async {
    final dir = Directory.systemTemp.createTempSync('nextak-toolbar');
    final d = DisplaySettings(rootDir: dir);
    await d.init();
    expect(d.toolbar, DisplaySettings.defaultToolbar);
    await d.setToolbar(['a', 'b', 'a', 'c', 'd', 'e', 'f']);
    expect(d.toolbar, ['a', 'b', 'c', 'd', 'e']);
    await d.setPanelOpacity(0.1);
    expect(d.panelOpacity, DisplaySettings.minPanelOpacity);
    final again = DisplaySettings(rootDir: dir);
    await again.init();
    expect(again.toolbar, ['a', 'b', 'c', 'd', 'e']);
    expect(again.panelOpacity, DisplaySettings.minPanelOpacity);
  });

  testWidgets('自訂工具列：把離線地圖加到底部列，再移回更多', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final ds = DisplaySettings();
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), displaySettings: ds),
    );
    await tester.pumpAndSettle();
    // 預設工具列在右上（ATAK 位置，ROADMAP 0.17）。
    Finder inDock(String key) => find.descendant(
      of: find.byKey(const Key('top-toolbar')),
      matching: find.byKey(Key(key)),
    );
    expect(inDock('open-offline'), findsNothing);

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toolbar-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toolbar-pin-offline')));
    await tester.pumpAndSettle();
    expect(ds.toolbar.last, 'offline');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(inDock('open-offline'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toolbar-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toolbar-unpin-offline')));
    await tester.pumpAndSettle();
    expect(ds.toolbar, isNot(contains('offline')));

    // 直式可改放底部（單手），橫式仍在右上。
    await tester.tap(find.byKey(const Key('toolbar-at-bottom')));
    await tester.pumpAndSettle();
    expect(ds.toolbarAtBottom, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(BottomDock), findsOneWidget);
    expect(find.byKey(const Key('top-toolbar')), findsNothing);
  });

  testWidgets('更多依用途分段；地圖按鈕有文字標示', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      NexTakApp(
        core: FakeCore(),
        maps: fakeMaps(),
        displaySettings: DisplaySettings(),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('locate-me')),
        matching: find.byType(Text),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('toggle-3d')),
        matching: find.text('3D'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tool-group-map')), findsOneWidget);
    expect(find.byKey(const Key('tool-group-system')), findsOneWidget);
    // 離線地圖在「地圖」段，設定在「系統」段（標題在前）。
    final mapY = tester.getTopLeft(find.byKey(const Key('tool-group-map'))).dy;
    final sysY = tester
        .getTopLeft(find.byKey(const Key('tool-group-system')))
        .dy;
    expect(
      tester.getTopLeft(find.byKey(const Key('open-offline'))).dy,
      allOf(greaterThan(mapY), lessThan(sysY)),
    );
    await tester.ensureVisible(find.byKey(const Key('open-settings')));
    expect(
      tester.getTopLeft(find.byKey(const Key('open-settings'))).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const Key('tool-group-system'))).dy,
      ),
    );
  });

  testWidgets('手機橫拿：工具列在右上，更多開在右側面板，可調透明度與關閉', (tester) async {
    tester.view.physicalSize = const Size(2340, 1080);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final ds = DisplaySettings();
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), displaySettings: ds),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('top-toolbar')), findsOneWidget);
    expect(find.byType(BottomDock), findsNothing);

    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('side-panel')), findsOneWidget);
    expect(find.byKey(const Key('open-settings')), findsOneWidget);

    await tester.tap(find.byKey(const Key('panel-opacity')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('panel-opacity-slider')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(ds.panelOpacity, DisplaySettings.minPanelOpacity);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('panel-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('side-panel')), findsNothing);

    // 再按一次「更多」開啟，再按一次關閉（像切換鈕）。
    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('side-panel')), findsNothing);
  });
}
