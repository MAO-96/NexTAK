import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/tracks/track_controller.dart';
import 'package:nextak/tracks/tracks_page.dart';

void main() {
  test('過濾原地飄移、超過保留時間刪除、自己的軌跡存檔讀回', () async {
    final dir = await Directory.systemTemp.createTemp('tracks');
    addTearDown(() => dir.delete(recursive: true));
    var now = DateTime.utc(2026, 12, 17, 8);
    final c = TrackController(rootDir: dir, clock: () => now);
    await c.init();
    c.addOwn(25.0, 121.0);
    c.addOwn(25.00002, 121.0); // 約 2 公尺：不記錄
    final t0 = now.millisecondsSinceEpoch;
    c.observeAll([
      (
        uid: 'ANDROID-1',
        callsign: 'Alpha',
        lat: 24.0,
        lon: 120.0,
        receivedMs: t0,
      ),
    ]);
    // 同一次收到的位置重複傳入不記錄。
    c.observeAll([
      (
        uid: 'ANDROID-1',
        callsign: 'Alpha',
        lat: 24.0,
        lon: 120.0,
        receivedMs: t0,
      ),
    ]);
    c.observeAll([
      (
        uid: 'ANDROID-1',
        callsign: 'Alpha',
        lat: 24.001,
        lon: 120.0,
        receivedMs: t0 + 1000,
      ),
    ]);
    now = now.add(const Duration(minutes: 1));
    c.addOwn(25.001, 121.0); // 約 111 公尺
    c.addOwn(0, 0); // 無定位：不記錄
    expect(c.byUid(TrackController.selfId)!.points, hasLength(2));
    expect(c.tracks, hasLength(2));
    expect(c.byUid(TrackController.selfId)!.lengthM, closeTo(111, 2));

    await c.flush();
    final again = TrackController(rootDir: dir, clock: () => now);
    await again.init();
    expect(again.byUid(TrackController.selfId)!.points, hasLength(2));
    expect(again.byUid('ANDROID-1'), isNull, reason: '隊友軌跡不存檔');

    // 超過 2 小時（預設）：舊點刪除，隊友整條移除。
    now = DateTime.utc(2026, 12, 17, 10, 0, 30);
    c.tick();
    expect(c.byUid(TrackController.selfId)!.points, hasLength(1));
    expect(c.byUid('ANDROID-1'), isNull);
    // 很久沒回報的隊友：舊位置不會以現在時間重新記錄。
    c.observeAll([
      (
        uid: 'ANDROID-1',
        callsign: 'Alpha',
        lat: 24.001,
        lon: 120.0,
        receivedMs: t0 + 1000,
      ),
    ]);
    expect(c.byUid('ANDROID-1'), isNull);

    await c.setRetention(const Duration(hours: 24));
    await c.setVisible(false);
    final prefs = TrackController(rootDir: dir, clock: () => now);
    await prefs.init();
    expect(prefs.retention, const Duration(hours: 24));
    expect(prefs.visible, isFalse);
    c.dispose();
  });

  test('GPX：名稱跳脫、時間為 UTC', () {
    final t = Track('x', 'A&B')
      ..points.addAll([
        const TrackPoint(25.0, 121.0, 0),
        const TrackPoint(25.001, 121.0, 60000),
      ]);
    final gpx = trackToGpx(t, name: 'A&B <1>');
    expect(gpx, contains('<name>A&amp;B &lt;1&gt;</name>'));
    expect(gpx, contains('<trkpt lat="25.0010000" lon="121.0000000">'));
    expect(gpx, contains('<time>1970-01-01T00:01:00.000Z</time>'));
  });

  testWidgets('軌跡頁：列出軌跡、匯出 GPX、清除', (tester) async {
    final c = TrackController();
    final t0 = DateTime.now().toUtc().millisecondsSinceEpoch;
    c.observeAll([
      (
        uid: 'ANDROID-1',
        callsign: 'Alpha',
        lat: 24.0,
        lon: 120.0,
        receivedMs: t0,
      ),
      (
        uid: 'ANDROID-1',
        callsign: 'Alpha',
        lat: 24.001,
        lon: 120.0,
        receivedMs: t0 + 1,
      ),
    ]);
    String? savedName;
    String? savedGpx;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TracksPage(
          controller: c,
          saver: (name, gpx) async {
            savedName = name;
            savedGpx = gpx;
            return true;
          },
        ),
      ),
    );
    expect(find.text('Alpha'), findsOneWidget);
    await tester.tap(find.byKey(const Key('track-export-ANDROID-1')));
    await tester.pumpAndSettle();
    expect(savedName, startsWith('nextak-Alpha-'));
    expect(savedGpx, contains('<trkpt'));
    expect(find.text('Track exported'), findsOneWidget);
    await tester.tap(find.byKey(const Key('track-clear-ANDROID-1')));
    await tester.pump();
    expect(find.text('Alpha'), findsNothing);
  });

  testWidgets('自己的軌跡有「沿軌跡返回」', (tester) async {
    final c = TrackController();
    c.addOwn(24.0, 120.0);
    c.addOwn(24.001, 120.0);
    Track? back;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TracksPage(controller: c, onBacktrack: (t) => back = t),
      ),
    );
    await tester.tap(find.byKey(const Key('track-backtrack')));
    expect(back?.uid, TrackController.selfId);
    // 讓存檔計時器跑完。
    await tester.pump(const Duration(minutes: 2));
  });
}
