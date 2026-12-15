import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/core/core_bridge.dart';
import 'package:nextak/main.dart';

/// 不載入原生函式庫的假核心，只驗證 UI 流程。
class FakeCore implements CoreBridge {
  PositionDto? last;

  @override
  String coreVersion() => 'nextak-core fake';

  @override
  String encodePositionCot(PositionDto position) {
    last = position;
    return '<event uid="${position.uid}"/>';
  }

  @override
  PositionDto decodePositionCot(String xml) => last!;
}

void main() {
  testWidgets('主畫面顯示核心版本，CoT 測試按鈕可往返', (tester) async {
    await tester.pumpWidget(NexTakApp(core: FakeCore()));

    expect(find.text('nextak-core fake'), findsOneWidget);
    // 測試環境（桌面主機）不支援 MapLibre，應顯示替代畫面而非當機。
    expect(find.byKey(const Key('map-unsupported')), findsOneWidget);

    await tester.tap(find.byKey(const Key('cot-test')));
    await tester.pumpAndSettle();

    final result = tester.widget<SelectableText>(
      find.byKey(const Key('cot-result')),
    );
    expect(result.data, contains('CoT 往返成功'));
    expect(result.data, contains('NEXTAK-PHASE0-DEMO'));
  });
}
