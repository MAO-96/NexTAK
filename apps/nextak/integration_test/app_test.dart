import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nextak/core/core_bridge.dart';
import 'package:nextak/main.dart';
import 'package:nextak/map/map_services.dart';
import 'package:nextak/src/rust/frb_generated.dart';

/// 在實機或模擬器上執行：flutter test integration_test
/// 驗證 App 啟動、Rust 核心載入、CoT 往返。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('App 啟動並完成 CoT 往返', (tester) async {
    final maps = await MapServices.create();
    await tester.pumpWidget(NexTakApp(core: RustCoreBridge(), maps: maps));
    await tester.pump(const Duration(seconds: 2));
    // CoT 測試在「更多 → 設定 → 開發者工具」（ADR-026）。
    for (final key in ['open-more', 'open-settings', 'open-devtools']) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('nextak-core '), findsOneWidget);

    await tester.tap(find.byKey(const Key('cot-test')));
    await tester.pump(const Duration(seconds: 2));
    final result = tester.widget<SelectableText>(
      find.byKey(const Key('cot-result')),
    );
    expect(
      result.data,
      anyOf(contains('CoT 往返成功'), contains('CoT round trip succeeded')),
    );
  });
}
