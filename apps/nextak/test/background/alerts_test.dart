import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/background/alerts.dart';
import 'package:nextak/chat/chat_hub.dart';
import 'package:nextak/emergency/emergency_controller.dart';
import 'package:nextak/geofence/geofence_controller.dart';
import 'package:nextak/l10n/app_localizations.dart';

class FakeNotifier implements AlertNotifier {
  final shown = <(AlertKind, int, String, String)>[];
  final cancelled = <int>[];

  @override
  Future<void> show(AlertKind kind, int id, String title, String body) async =>
      shown.add((kind, id, title, body));

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

EmergencyAlertDto _alert(String author, {bool cancelled = false}) =>
    EmergencyAlertDto(
      uid: '$author-9-1-1',
      authorUid: author,
      callsign: author,
      kind: EmergencyKindDto.alert911,
      cancelled: cancelled,
      lat: 25,
      lon: 121,
      timestampMs: 0,
      staleMs: 1 << 50,
    );

ChatDto _chat(String id, {String? to, String from = 'B'}) => ChatDto(
  messageId: id,
  senderUid: from,
  senderCallsign: 'BRAVO',
  toUid: to,
  text: 'hello $id',
  timestampMs: 0,
);

void main() {
  final t = lookupAppLocalizations(const Locale('en'));
  late FakeNotifier n;
  late bool foreground;

  setUp(() {
    n = FakeNotifier();
    foreground = false;
  });

  AlertCenter make({EmergencyController? emergency}) => AlertCenter(
    notifier: n,
    strings: () => t,
    emergency: emergency,
    inForeground: () => foreground,
  );

  test('通知 id 穩定且避開常駐通知', () {
    expect(alertId('sos:A'), alertId('sos:A'));
    expect(alertId('sos:A'), isNot(alertId('sos:B')));
    expect(alertId('x'), greaterThanOrEqualTo(0));
    expect(alertId('x'), isNot(1001));
  });

  test('前景不發通知；背景發緊急通知，取消後收回', () {
    AlertCenter? center;
    final e = EmergencyController(
      identity: () async => (uid: 'ME', callsign: 'ME'),
      position: () => null,
      onIncoming: (a) => center?.onEmergency(a),
    );
    center = make(emergency: e);
    foreground = true;
    e.handle(_alert('A'));
    expect(n.shown, isEmpty);
    foreground = false;
    e.handle(_alert('B'));
    expect(n.shown.single.$1, AlertKind.emergency);
    expect(n.shown.single.$3, contains('B'));
    e.handle(_alert('B', cancelled: true));
    expect(n.cancelled, [n.shown.single.$2]);
  });

  test('聊天：同一則只通知一次，同一對話累計則數，回前景收回', () {
    final c = make();
    c.onChat(_chat('1'));
    c.onChat(_chat('1'));
    expect(n.shown, hasLength(1));
    c.onChat(_chat('2'));
    expect(n.shown, hasLength(2));
    expect(n.shown[1].$2, n.shown[0].$2);
    expect(n.shown[1].$3, contains('2'));
    c.onChat(_chat('3', to: 'ME', from: 'C'));
    expect(n.shown[2].$2, isNot(n.shown[0].$2));
    c.onShow();
    expect(n.cancelled.toSet(), {n.shown[0].$2, n.shown[2].$2});
    // 回前景後計數歸零。
    c.onChat(_chat('4'));
    expect(n.shown.last.$3, isNot(contains('(')));
  });

  test('前景收到的聊天不通知，也不會在背景時重複通知', () {
    final c = make();
    foreground = true;
    c.onChat(_chat('1'));
    foreground = false;
    c.onChat(_chat('1'));
    expect(n.shown, isEmpty);
  });

  test('圍籬事件發圍籬通知', () {
    final c = make();
    const g = Geofence(id: 'gf-1', name: 'Base', points: [(25.0, 121.0)]);
    c.onFence(
      const FenceEvent(
        fence: g,
        uid: GeofenceController.selfUid,
        name: '',
        entered: true,
        lat: 25,
        lon: 121,
      ),
    );
    expect(n.shown.single.$1, AlertKind.geofence);
    expect(n.shown.single.$4, t.fenceEntered(t.fenceYou, 'Base'));
  });

  test('隊友圍籬警報用圍籬文字，與本機圍籬事件不重複通知', () {
    final c = make();
    const g = Geofence(id: 'gf-1', name: 'Base', points: [(25.0, 121.0)]);
    c.onFence(
      const FenceEvent(
        fence: g,
        uid: 'B',
        name: 'BRAVO',
        entered: true,
        lat: 25,
        lon: 121,
      ),
    );
    c.onEmergency(
      EmergencyAlertDto(
        uid: 'B-geofence-gf-9-1',
        authorUid: 'B',
        callsign: 'BRAVO',
        kind: EmergencyKindDto.geoFenceBreached,
        cancelled: false,
        lat: 25,
        lon: 121,
        timestampMs: 0,
        staleMs: 1 << 50,
      ),
    );
    expect(n.shown, hasLength(1));
    final c2 = AlertCenter(
      notifier: n,
      strings: () => t,
      inForeground: () => false,
    );
    c2.onEmergency(
      EmergencyAlertDto(
        uid: 'C-geofence-gf-9-1',
        authorUid: 'C',
        callsign: 'CHARLIE',
        kind: EmergencyKindDto.geoFenceBreached,
        cancelled: false,
        lat: 25,
        lon: 121,
        timestampMs: 0,
        staleMs: 1 << 50,
      ),
    );
    expect(n.shown.last.$1, AlertKind.geofence);
    expect(n.shown.last.$4, t.alertGeofenceBody('CHARLIE'));
  });

  test('前景時警報變更會收回背景時的舊通知', () {
    final c = make();
    c.onEmergency(_alert('A'));
    foreground = true;
    c.onEmergency(_alert('A'));
    expect(n.cancelled, [n.shown.single.$2]);
  });
}
