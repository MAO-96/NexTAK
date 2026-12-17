import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/geofence/geofence_controller.dart';
import 'package:nextak/geofence/geofence_page.dart';
import 'package:nextak/l10n/app_localizations.dart';

FenceSubject me(double lat, double lon) =>
    (uid: GeofenceController.selfUid, name: 'ME', lat: lat, lon: lon);
FenceSubject mate(double lat, double lon) =>
    (uid: 'ANDROID-1', name: 'Alpha', lat: lat, lon: lon);

void main() {
  const square = [
    (25.0, 121.0),
    (25.0, 121.01),
    (25.01, 121.01),
    (25.01, 121.0),
  ];

  test('圓形與多邊形範圍判斷、外框閉合', () {
    const circle = Geofence(
      id: 'c',
      name: 'C',
      points: [(25.0, 121.0)],
      radiusM: 100,
    );
    expect(circle.contains(25.0005, 121.0), isTrue); // 約 55 公尺
    expect(circle.contains(25.002, 121.0), isFalse); // 約 222 公尺
    final o = circle.outline();
    expect(o.first, o.last);
    expect(o, hasLength(49));
    const poly = Geofence(id: 'p', name: 'P', points: square);
    expect(poly.contains(25.005, 121.005), isTrue);
    expect(poly.contains(25.02, 121.005), isFalse);
    expect(poly.outline().last, square.first);
    expect(isValidPolygon(square), isTrue);
    expect(
      isValidPolygon([(25.0, 121.0), (25.0, 121.01), (25.0, 121.01)]),
      isFalse,
    );
    expect(isValidPolygon([(25.0, 121.0), (25.0, 121.01)]), isFalse);
  });

  test('第一次只記狀態；新狀態持續 10 秒才觸發；依觸發條件與監看對象產生事件', () async {
    var now = DateTime.utc(2026, 12, 17, 9);
    final c = GeofenceController(clock: () => now);
    List<FenceEvent> after(List<FenceSubject> s) {
      // 第一次看到新狀態只開始計時；持續 10 秒後才觸發。
      expect(c.evaluate(s), isEmpty);
      now = now.add(GeofenceController.confirmAfter);
      return c.evaluate(s);
    }

    await c.put(const Geofence(id: 'a', name: 'A', points: square));
    await c.put(
      const Geofence(
        id: 'b',
        name: 'B',
        points: square,
        trigger: FenceTrigger.exit,
        monitor: FenceMonitor.everyone,
      ),
    );
    expect(c.evaluate([me(25.02, 121.005), mate(25.005, 121.005)]), isEmpty);
    // 自己進入：A（進出都提醒、只看自己）觸發；B 只在離開時觸發。
    // 邊界附近跳動：進去又馬上出來不觸發。
    expect(c.evaluate([me(25.005, 121.005), mate(25.005, 121.005)]), isEmpty);
    now = now.add(const Duration(seconds: 3));
    expect(c.evaluate([me(25.02, 121.005), mate(25.005, 121.005)]), isEmpty);
    now = now.add(const Duration(seconds: 30));
    expect(c.evaluate([me(25.02, 121.005), mate(25.005, 121.005)]), isEmpty);
    var e = after([me(25.005, 121.005), mate(25.005, 121.005)]);
    expect(e.map((x) => (x.fence.id, x.uid, x.entered)), [
      ('a', GeofenceController.selfUid, true),
    ]);
    // 隊友離開：只有 B（監看所有人）觸發。
    e = after([me(25.005, 121.005), mate(25.02, 121.005)]);
    expect(e.map((x) => (x.fence.id, x.uid, x.entered)), [
      ('b', 'ANDROID-1', false),
    ]);
    // 停用的圍籬不觸發。
    await c.put(c.byId('a')!.copyWith(enabled: false));
    expect(after([me(25.02, 121.005)]).map((x) => x.fence.id), ['b']);
  });

  test('存檔讀回', () async {
    final dir = await Directory.systemTemp.createTemp('fences');
    addTearDown(() => dir.delete(recursive: true));
    final c = GeofenceController(rootDir: dir);
    await c.init();
    await c.put(
      const Geofence(
        id: 'c',
        name: 'Gate',
        points: [(25.0, 121.0)],
        radiusM: 250,
        trigger: FenceTrigger.enter,
        monitor: FenceMonitor.everyone,
        notifyTeam: true,
      ),
    );
    final again = GeofenceController(rootDir: dir);
    await again.init();
    final g = again.fences.single;
    expect(
      (g.name, g.radiusM, g.trigger, g.monitor, g.notifyTeam),
      ('Gate', 250.0, FenceTrigger.enter, FenceMonitor.everyone, true),
    );
    await again.remove('c');
    final empty = GeofenceController(rootDir: dir);
    await empty.init();
    expect(empty.fences, isEmpty);
  });

  testWidgets('編輯對話框：改名稱與通知隊友後儲存', (tester) async {
    Geofence? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await FenceEditDialog.show(
                context,
                const Geofence(
                  id: 'x',
                  name: 'Fence 1',
                  points: [(25.0, 121.0)],
                  radiusM: 100,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('fence-name')), 'Gate');
    await tester.tap(find.byKey(const Key('fence-notify')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('fence-save')));
    await tester.pumpAndSettle();
    expect(result!.name, 'Gate');
    expect(result!.notifyTeam, isTrue);
    expect(result!.radiusM, 100);
  });
}
