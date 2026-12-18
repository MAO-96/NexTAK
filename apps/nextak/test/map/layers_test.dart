import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/main.dart';
import 'package:nextak/ui/display_settings.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

void main() {
  test('隱藏的圖層存檔後保留', () async {
    final dir = Directory.systemTemp.createTempSync('nextak-layers');
    final d = DisplaySettings(rootDir: dir);
    await d.init();
    expect(d.hiddenLayers, isEmpty);
    await d.setLayerVisible(MapLayer.markers, false);
    await d.setLayerVisible(MapLayer.routes, false);
    await d.setLayerVisible(MapLayer.routes, true);
    final again = DisplaySettings(rootDir: dir);
    await again.init();
    expect(again.hiddenLayers, {MapLayer.markers});
    expect(again.layerVisible(MapLayer.teammates), isTrue);
  });

  testWidgets('圖層面板的開關改設定，圖層按鈕變色提醒', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final ds = DisplaySettings();
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), displaySettings: ds),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-basemaps')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('layer-teammates')));
    await tester.pumpAndSettle();
    expect(ds.layerVisible(MapLayer.teammates), isFalse);
    final chip = tester.widget<FilterChip>(
      find.byKey(const Key('layer-teammates')),
    );
    expect(chip.selected, isFalse);
  });
}
