import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/emergency/emergency_controller.dart';
import 'package:nextak/emergency/emergency_page.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/main.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

class FakeEmergencyLink extends ChangeNotifier implements EmergencyLink {
  bool up = true;
  final sent = <EmergencyAlertDto>[];
  final incoming = StreamController<EmergencyAlertDto>.broadcast();

  @override
  bool get active => up;
  @override
  Listenable get changes => this;
  @override
  Stream<EmergencyAlertDto> get alerts => incoming.stream;
  @override
  Future<bool> send(EmergencyAlertDto alert) async {
    sent.add(alert);
    return true;
  }

  void setUp(bool v) {
    up = v;
    notifyListeners();
  }
}

EmergencyAlertDto _alert(
  String author, {
  bool cancelled = false,
  EmergencyKindDto kind = EmergencyKindDto.alert911,
  int stale = 1 << 50,
  double lat = 25,
}) => EmergencyAlertDto(
  uid: '$author-9-1-1',
  authorUid: author,
  callsign: author,
  kind: kind,
  cancelled: cancelled,
  lat: lat,
  lon: 121,
  timestampMs: 0,
  staleMs: stale,
);

void main() {
  late DateTime now;
  late FakeEmergencyLink link;
  late Directory dir;

  setUp(() {
    now = DateTime.utc(2026, 12, 17, 9);
    link = FakeEmergencyLink();
    dir = Directory.systemTemp.createTempSync('nextak-emergency');
  });

  EmergencyController make({void Function(EmergencyAlertDto)? onIncoming}) =>
      EmergencyController(
        rootDir: dir,
        identity: () async => (uid: 'ME', callsign: 'ALPHA'),
        position: () => (lat: 25.03, lon: 121.56),
        links: [link],
        onIncoming: onIncoming,
        clock: () => now,
      );

  test('圍籬警報：送一次 b-a-g，不變成持續求救', () async {
    final c = make();
    await c.init();
    expect(
      await c.sendGeofenceAlert(fenceId: 'gf-1', lat: 25.1, lon: 121.2),
      isTrue,
    );
    final a = link.sent.single;
    expect(a.uid, startsWith('ME-geofence-gf-1-'));
    expect(a.kind, EmergencyKindDto.geoFenceBreached);
    expect((a.lat, a.lon), (25.1, 121.2));
    expect(c.active, isNull);
    now = now.add(EmergencyController.resendInterval * 2);
    await c.tick();
    expect(link.sent, hasLength(1));
  });

  test('發出、重送、重開仍持續、取消（補送一次）', () async {
    final c = make();
    await c.init();
    await c.raise(EmergencyKindDto.inContact);
    expect(c.active, EmergencyKindDto.inContact);
    final first = link.sent.single;
    expect(first.uid, 'ME-9-1-1');
    expect(first.kind, EmergencyKindDto.inContact);
    expect(first.cancelled, isFalse);
    expect(first.lat, 25.03);

    now = now.add(const Duration(seconds: 10));
    await c.tick();
    expect(link.sent, hasLength(1));
    now = now.add(EmergencyController.resendInterval);
    await c.tick();
    expect(link.sent, hasLength(2));

    // 重開 App 仍在發送，並立刻送一次。
    final again = make();
    await again.init();
    expect(again.active, EmergencyKindDto.inContact);
    expect(link.sent, hasLength(3));

    // 連線恢復時立刻重送。
    link.setUp(false);
    link.setUp(true);
    await Future<void>.delayed(Duration.zero);
    expect(link.sent.length, greaterThanOrEqualTo(4));

    await c.cancel();
    expect(c.active, isNull);
    expect(link.sent.last.cancelled, isTrue);
    final n = link.sent.length;
    now = now.add(EmergencyController.resendInterval);
    await c.tick();
    expect(link.sent, hasLength(n + 1), reason: '取消補送一次');
    expect(link.sent.last.cancelled, isTrue);
    now = now.add(EmergencyController.resendInterval);
    await c.tick();
    expect(link.sent, hasLength(n + 1));

    again.dispose();
    c.dispose();
  });

  test('斷線時取消，連上後補送；重送進行中取消不會再送出警報', () async {
    final c = make();
    await c.init();
    await c.raise(EmergencyKindDto.alert911);
    link.setUp(false);
    await c.cancel();
    expect(c.delivered, isFalse);
    final n = link.sent.length;
    link.setUp(true);
    await Future<void>.delayed(Duration.zero);
    expect(link.sent, hasLength(n + 1));
    expect(link.sent.last.cancelled, isTrue);
    c.dispose();

    // 身分查詢較慢時：重送與取消交錯，最後送出的一定是取消。
    final gate = Completer<void>();
    var slow = false;
    final d = EmergencyController(
      rootDir: Directory.systemTemp.createTempSync('nextak-emergency'),
      identity: () async {
        if (slow) await gate.future;
        return (uid: 'ME', callsign: 'ALPHA');
      },
      position: () => (lat: 1.0, lon: 2.0),
      links: [link],
      clock: () => now,
    );
    await d.init();
    final m = link.sent.length;
    await d.raise(EmergencyKindDto.alert911);
    slow = true;
    now = now.add(EmergencyController.resendInterval);
    final pending = d.tick();
    final cancelling = d.cancel();
    gate.complete();
    await pending;
    await cancelling;
    expect(link.sent.last.cancelled, isTrue);
    expect(link.sent.skip(m).where((a) => !a.cancelled), hasLength(1));
    d.dispose();
  });

  test('收到隊友警報、重送不重複提醒、取消與過期移除、忽略自己的', () async {
    final seen = <EmergencyAlertDto>[];
    final c = make(onIncoming: seen.add);
    await c.init();
    await c.raise(EmergencyKindDto.alert911); // 取得自己的 uid
    c.handle(_alert('BOB'));
    c.handle(_alert('BOB'));
    expect(c.incoming.map((a) => a.callsign), ['BOB']);
    expect(seen, hasLength(1));

    // 沒有位置的重送沿用上一筆位置。
    c.handle(_alert('BOB', lat: 0).copyWithLon0());
    expect(c.incoming.single.lat, 25);

    c.handle(_alert('ME'));
    expect(c.incoming, hasLength(1));

    c.handle(_alert('BOB', cancelled: true));
    expect(c.incoming, isEmpty);

    // 過期以收到時間計（對方 stale 很短或時鐘不準也不會閃爍）。
    c.handle(_alert('CAROL', stale: now.millisecondsSinceEpoch + 1000));
    expect(c.incoming, hasLength(1));
    now = now.add(const Duration(seconds: 20));
    await c.tick();
    expect(c.incoming, hasLength(1));
    now = now.add(EmergencyController.alertLifetime);
    await c.tick();
    expect(c.incoming, isEmpty);

    // 關閉後同種類重送不再出現、不再震動；改種類才再出現。
    seen.clear();
    c.handle(_alert('DAVE'));
    c.dismiss('DAVE-9-1-1');
    c.handle(_alert('DAVE'));
    expect(c.incoming, isEmpty);
    expect(seen, hasLength(1));
    c.handle(_alert('DAVE', kind: EmergencyKindDto.inContact));
    expect(c.incoming, hasLength(1));
    expect(seen, hasLength(2));
    c.dispose();
  });

  testWidgets('長按送出、取消', (tester) async {
    final c = EmergencyController(
      identity: () async => (uid: 'ME', callsign: 'ALPHA'),
      position: () => null,
      links: [link],
    );
    await tester.runAsync(c.init);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: EmergencyPage(controller: c),
      ),
    );
    link.setUp(false);
    await tester.pump();
    expect(find.textContaining('Not connected'), findsOneWidget);
    link.setUp(true);
    await tester.pump();
    await tester.tap(find.byKey(const Key('emergency-alert911')));
    await tester.pump();
    expect(c.active, isNull, reason: '點一下不會送出');
    await tester.longPress(find.byKey(const Key('emergency-alert911')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(c.active, EmergencyKindDto.alert911);
    expect(find.byKey(const Key('emergency-active')), findsOneWidget);
    await tester.tap(find.byKey(const Key('emergency-cancel')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(c.active, isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('主畫面：更多面板有緊急求救、啟動中顯示在狀態列、收到警報顯示橫幅', (tester) async {
    final c = EmergencyController(
      identity: () async => (uid: 'ME', callsign: 'ALPHA'),
      position: () => (lat: 25.0, lon: 121.0),
      links: [link],
    );
    await tester.runAsync(c.init);
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), emergency: c),
    );
    expect(find.byKey(const Key('status-emergency')), findsNothing);
    expect(find.byKey(const Key('emergency-banner')), findsNothing);
    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-emergency')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('emergency-inContact')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(link.sent.single.kind, EmergencyKindDto.inContact);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('status-emergency')), findsOneWidget);

    link.incoming.add(_alert('BRAVO'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.byKey(const Key('emergency-banner')), findsOneWidget);
    expect(find.textContaining('BRAVO'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}

extension on EmergencyAlertDto {
  EmergencyAlertDto copyWithLon0() => EmergencyAlertDto(
    uid: uid,
    authorUid: authorUid,
    callsign: callsign,
    kind: kind,
    cancelled: cancelled,
    lat: 0,
    lon: 0,
    timestampMs: timestampMs,
    staleMs: staleMs,
  );
}
