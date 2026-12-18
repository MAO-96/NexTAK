import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/ui/radial_menu.dart';

const _items = [
  RadialItem(id: 'a', icon: Icons.star, label: 'A'),
  RadialItem(id: 'b', icon: Icons.star, label: 'B'),
  RadialItem(id: 'c', icon: Icons.star, label: 'C'),
  RadialItem(id: 'd', icon: Icons.star, label: 'D'),
];

void main() {
  test('按鈕平均分布在圓上，第一個在正上方', () {
    final l = radialLayout(const Offset(200, 400), 4, const Size(400, 800));
    expect(l.center, const Offset(200, 400));
    expect(l.buttons[0].dx, closeTo(200, 1e-9));
    expect(l.buttons[0].dy, closeTo(400 - kRadialRadius, 1e-9));
    expect(l.buttons[1].dx, closeTo(200 + kRadialRadius, 1e-9));
  });

  test('靠近邊緣時圓心往內推，整圈在畫面內', () {
    const size = Size(400, 800);
    final l = radialLayout(const Offset(5, 790), 6, size);
    for (final b in l.buttons) {
      expect(b.dx - 28, greaterThanOrEqualTo(0));
      expect(b.dx + 28, lessThanOrEqualTo(size.width));
      expect(b.dy - 28, greaterThanOrEqualTo(0));
      expect(b.dy + 28 + 24, lessThanOrEqualTo(size.height));
    }
  });

  testWidgets('點按鈕回傳 id；點中間開更多；點空白關閉', (tester) async {
    String? picked;
    var more = 0;
    var dismissed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RadialMenu(
            at: const Offset(400, 300),
            items: _items,
            moreLabel: 'More',
            title: '25.0, 121.5',
            onSelect: (id) => picked = id,
            onMore: () => more++,
            onDismiss: () => dismissed++,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('radial-title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('radial-c')));
    expect(picked, 'c');
    await tester.tap(find.byKey(const Key('radial-more')));
    expect(more, 1);
    await tester.tapAt(const Offset(20, 20));
    expect(dismissed, 1);
  });
}
