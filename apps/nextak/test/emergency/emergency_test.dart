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
  void send(EmergencyAlertDto alert) => sent.add(alert);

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

    c.handle(_alert('CAROL', stale: now.millisecondsSinceEpoch + 1000));
    expect(c.incoming, hasLength(1));
    now = now.add(const Duration(seconds: 2));
    await c.tick();
    expect(c.incoming, isEmpty);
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
        home: EmergencyPage(controller: c, connected: () => false),
      ),
    );
    expect(find.textContaining('Not connected'), findsOneWidget);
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
