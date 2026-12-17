import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/chat/chat_hub.dart' show ReceiptState;
import 'package:nextak/tak/location_source.dart';
import 'package:nextak/tak/tak_bridge.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/tak/tak_settings.dart';
import 'package:nextak/tak/team.dart';

import 'fake_tak.dart';

void main() {
  late FakeTakBridge bridge;
  late FakeLocation location;
  late TakController c;
  late MemorySecretStore secrets;
  var now = DateTime.utc(2026, 12, 15, 12);

  setUp(() async {
    bridge = FakeTakBridge();
    location = FakeLocation();
    secrets = MemorySecretStore();
    c = TakController(
      bridge: bridge,
      settingsStore: TakSettingsStore(
        rootDir: Directory.systemTemp.createTempSync('nextak-tak'),
        secrets: secrets,
      ),
      location: location,
      clock: () => now,
    );
    await c.init();
  });

  test('uid 固定且格式正確', () async {
    expect(c.uid, matches(RegExp(r'^NEXTAK-[0-9A-F]{16}$')));
    expect(await c.settingsStore.uid(), c.uid);
  });

  test('TLS 沒有憑證時回報錯誤碼，不連線', () async {
    await c.saveSettings(
      const TakServerSettings(
        host: 'tak.example.com',
        port: 8089,
        tls: true,
        verifyHostname: false,
        callsign: 'ALPHA',
      ),
    );
    await c.connect();
    expect(c.errorCode, 'TAK_NO_CLIENT_CERT');
    expect(bridge.lastConfig, isNull);
  });

  test('匯入憑證：密碼錯誤丟出錯誤碼，正確時儲存並帶入連線設定', () async {
    final data = Uint8List.fromList([1, 2, 3]);
    expect(
      () => c.importClientCert(data, 'wrong'),
      throwsA(
        predicate((e) => takErrorCode(e!) == 'TLS_CLIENT_CERT_UNREADABLE'),
      ),
    );
    expect(await c.importClientCert(data, 'atakatak'), 'CN=test-user');
    expect(await c.importCa(data, 'atakatak'), 1);
    expect(secrets.values.values, everyElement('atakatak'));

    await c.saveSettings(
      const TakServerSettings(
        host: ' 203.0.113.10 ',
        port: 8089,
        tls: true,
        verifyHostname: false,
        callsign: 'ALPHA',
      ),
    );
    await c.connect();
    final cfg = bridge.lastConfig!;
    expect(cfg.host, '203.0.113.10');
    expect(cfg.tls, isTrue);
    expect(cfg.clientP12, data);
    expect(cfg.clientPassword, 'atakatak');
    expect(cfg.uid, c.uid);
    await c.disconnect();
  });

  Future<void> connectPlain() async {
    await c.saveSettings(
      const TakServerSettings(
        host: '127.0.0.1',
        port: 8087,
        tls: false,
        verifyHostname: false,
        callsign: 'ALPHA',
        team: 'Red',
        role: 'Medic',
      ),
    );
    await c.connect();
    bridge.emit(ev(TakEventKind.connected));
    await Future<void>.delayed(Duration.zero);
  }

  test('連線後送出位置、收到單位、過期移除、刪除事件', () async {
    await connectPlain();
    expect(c.status, TakStatus.connected);
    location.fixesController.add(
      const LocationFix(lat: 25, lon: 121.5, accuracyM: 5),
    );
    await Future<void>.delayed(Duration.zero);
    expect(bridge.positions, hasLength(1));
    final p = bridge.positions.single;
    expect(p.callsign, 'ALPHA');
    expect(bridge.groups.single, ('Red', 'Medic'));
    expect(p.staleMs - p.timestampMs, TakController.selfStale.inMilliseconds);

    final ms = now.millisecondsSinceEpoch;
    bridge.emit(
      ev(
        TakEventKind.unit,
        isContact: true,
        team: 'Green',
        role: 'Team Lead',
        position: PositionDto(
          uid: 'ANDROID-1',
          callsign: 'BRAVO',
          lat: 25.01,
          lon: 121.5,
          timestampMs: ms,
          staleMs: ms + 60000,
        ),
      ),
    );
    bridge.emit(ev(TakEventKind.serverVersion, version: '5.7-TEST'));
    await Future<void>.delayed(Duration.zero);
    expect(c.units.single.callsign, 'BRAVO');
    expect(c.units.single.team, 'Green');
    expect(c.units.single.role, 'Team Lead');
    expect(c.directPeers, {'ANDROID-1': 'BRAVO'});
    expect(c.serverVersion, '5.7-TEST');

    bridge.emit(ev(TakEventKind.unitRemoved, uid: 'ANDROID-1'));
    await Future<void>.delayed(Duration.zero);
    expect(c.units, isEmpty);

    bridge.emit(
      ev(
        TakEventKind.disconnected,
        code: 'NET_CLOSED',
        retryInMs: BigInt.from(2000),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.status, TakStatus.retrying);
    expect(c.errorCode, 'NET_CLOSED');

    await c.disconnect();
    expect(c.status, TakStatus.idle);
  });

  test('聊天：送出、收到、私訊歸到對方、未讀數與去重', () async {
    await connectPlain();
    expect(c.sendChat('  hello  '), isTrue);
    expect(bridge.chats.single.text, 'hello');
    expect(bridge.chats.single.toUid, isNull);
    expect(bridge.chats.single.messageId, matches(RegExp(r'^[0-9a-f-]{36}$')));

    final incoming = ChatDto(
      messageId: 'm1',
      senderUid: 'ANDROID-1',
      senderCallsign: 'BRAVO',
      toUid: c.uid,
      toCallsign: 'ALPHA',
      text: '私訊',
      timestampMs: now.millisecondsSinceEpoch,
    );
    bridge.emit(ev(TakEventKind.chat, message: incoming));
    bridge.emit(ev(TakEventKind.chat, message: incoming));
    await Future<void>.delayed(Duration.zero);
    expect(c.conversation('ANDROID-1'), hasLength(1));
    expect(c.unread('ANDROID-1'), 1);
    expect(c.unreadTotal, 1);
    expect(c.conversation(null), hasLength(1));
    expect(c.directPeers['ANDROID-1'], 'BRAVO');

    c.markRead('ANDROID-1');
    expect(c.unreadTotal, 0);

    expect(c.sendChat('回覆', toUid: 'ANDROID-1', toCallsign: 'BRAVO'), isTrue);
    expect(c.conversation('ANDROID-1'), hasLength(2));
    await c.disconnect();
    expect(c.sendChat('offline'), isFalse);
  });

  test('私訊回條：收到私訊回送達、看過回已讀；自己私訊顯示回條', () async {
    await connectPlain();
    ChatDto msg(String id, {String? to}) => ChatDto(
      messageId: id,
      senderUid: 'ANDROID-1',
      senderCallsign: 'BRAVO',
      toUid: to,
      toCallsign: to == null ? null : 'ALPHA',
      text: 'x',
      timestampMs: now.millisecondsSinceEpoch,
    );
    bridge.emit(ev(TakEventKind.chat, message: msg('d1', to: c.uid)));
    bridge.emit(ev(TakEventKind.chat, message: msg('g1')));
    await Future<void>.delayed(Duration.zero);
    expect(bridge.receipts, [('d1', false)], reason: '公開聊天室不回條');

    c.markRead('ANDROID-1');
    c.markRead('ANDROID-1');
    expect(bridge.receipts, [('d1', false), ('d1', true)], reason: '已讀只回一次');

    expect(c.sendChat('hi', toUid: 'ANDROID-1', toCallsign: 'BRAVO'), isTrue);
    final mine = bridge.chats.last.messageId;
    expect(c.receiptOf(mine), isNull);
    bridge.emit(ev(TakEventKind.chatReceipt, uid: mine, cotType: 'b-t-f-d'));
    await Future<void>.delayed(Duration.zero);
    expect(c.receiptOf(mine), ReceiptState.delivered);
    bridge.emit(ev(TakEventKind.chatReceipt, uid: mine, cotType: 'b-t-f-r'));
    bridge.emit(ev(TakEventKind.chatReceipt, uid: mine, cotType: 'b-t-f-d'));
    await Future<void>.delayed(Duration.zero);
    expect(c.receiptOf(mine), ReceiptState.read, reason: '已讀不被送達蓋掉');

    // 別人的訊息或不認得的 id 不記錄。
    bridge.emit(ev(TakEventKind.chatReceipt, uid: 'd1', cotType: 'b-t-f-r'));
    bridge.emit(ev(TakEventKind.chatReceipt, uid: 'nope', cotType: 'b-t-f-r'));
    await Future<void>.delayed(Duration.zero);
    expect(c.receiptOf('d1'), isNull);
    expect(c.receiptOf('nope'), isNull);
  });

  test('定位被拒時仍可連線，但不送位置', () async {
    location.access = LocationAccess.denied;
    await connectPlain();
    expect(c.locationAccess, LocationAccess.denied);
    expect(bridge.positions, isEmpty);
    await c.disconnect();
  });

  test('過期單位在寬限後移除', () async {
    await connectPlain();
    final ms = now.millisecondsSinceEpoch;
    bridge.emit(
      ev(
        TakEventKind.unit,
        position: PositionDto(
          uid: 'M-1',
          callsign: 'MARK',
          lat: 1,
          lon: 2,
          timestampMs: ms,
          staleMs: ms + 1000,
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.units, hasLength(1));
    now = now.add(const Duration(minutes: 1));
    // 等一個回報週期。
    await Future<void>.delayed(
      TakController.reportInterval + const Duration(milliseconds: 100),
    );
    expect(c.units, isEmpty);
    await c.disconnect();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('隊伍顏色與職務存檔；不認得的值回到預設', () {
    const s = TakServerSettings(
      host: 'h',
      port: 1,
      tls: true,
      verifyHostname: false,
      callsign: 'A',
      team: 'Dark Blue',
      role: 'RTO',
    );
    final back = TakServerSettings.fromJson(s.toJson());
    expect(back.team, 'Dark Blue');
    expect(back.role, 'RTO');
    final old = TakServerSettings.fromJson({'host': 'h', 'team': 'Pink'});
    expect(old.team, defaultTeam);
    expect(old.role, defaultRole);
  });
}
