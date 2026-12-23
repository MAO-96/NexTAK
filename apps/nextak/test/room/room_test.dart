import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/room/room_controller.dart';
import 'package:nextak/room/room_page.dart';
import 'package:nextak/room/room_store.dart';
import 'package:nextak/room/venue_api.dart';
import 'package:nextak/tak/tak_bridge.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/tak/tak_settings.dart';
import 'package:material_ui/material_ui.dart';

import '../tak/fake_tak.dart';

const _code = 'abcdefghijklmnopqrstuvwxyz0123456789';
const _qr = 'https://venue.example.com/j#$_code';

class _FakeApi implements VenueApi {
  final calls = <(String, String, String)>[];
  String? fail;

  @override
  Future<RoomTicket> redeem(
    EntryCode code, {
    required String device,
    required String callsign,
  }) async {
    calls.add((code.code, device, callsign));
    if (fail case final f?) throw RoomApiException(f);
    return const RoomTicket(
      roomUrl: 'https://room.example.com',
      credential: 'secret-credential',
      session: '下午場',
      venue: '測試場地',
    );
  }
}

RoomStatusDto status({
  String uid = 'NXR-m1-0',
  String? faction = '紅隊',
  bool reset = true,
  String state = 'active',
  bool host = false,
  bool session = false,
}) => RoomStatusDto(
  name: '下午場',
  state: state,
  organizer: false,
  faction: faction,
  uid: uid,
  callsign: 'WOLF',
  reset: reset,
  host: host,
  session: session,
);

TakEventDto roomEvent(RoomStatusDto r) =>
    TakEventDto(isContact: false, kind: TakEventKind.room, room: r);

void main() {
  late Directory dir;
  late FakeTakBridge bridge;
  late MemorySecretStore secrets;
  late TakController tak;
  late _FakeApi api;
  late RoomStore store;
  late RoomController room;
  late int identityChanges;

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  void build() {
    dir = Directory.systemTemp.createTempSync('nextak-room');
    bridge = FakeTakBridge();
    secrets = MemorySecretStore();
    tak = TakController(
      bridge: bridge,
      settingsStore: TakSettingsStore(rootDir: dir, secrets: secrets),
      location: FakeLocation(),
    );
    identityChanges = 0;
    tak.onIdentityChanged = () => identityChanges++;
    api = _FakeApi();
    store = RoomStore(rootDir: Directory('${dir.path}/room'), secrets: secrets);
    room = RoomController(tak: tak, api: api, store: store);
  }

  group('入場碼', () {
    test('只接受 https 的入場網址，本機測試可用 http', () {
      final c = EntryCode.parse(' $_qr ')!;
      expect(c.server.toString(), 'https://venue.example.com');
      expect(c.code, _code);
      expect(
        EntryCode.parse('https://venue.example.com:8443/j#$_code')!.server.port,
        8443,
      );
      expect(EntryCode.parse('http://127.0.0.1:8480/j#$_code'), isNotNull);
      for (final bad in [
        'http://venue.example.com/j#$_code',
        'https://venue.example.com/x#$_code',
        'https://venue.example.com/j',
        'https://venue.example.com/j#short',
        'https://user@venue.example.com/j#$_code',
        'hello',
        '',
      ]) {
        expect(EntryCode.parse(bad), isNull, reason: bad);
      }
    });

    test('服務的錯誤碼與連線失敗都轉成穩定錯誤碼', () async {
      Future<String> failure(MockClientHandler h) async {
        try {
          await HttpVenueApi(client: MockClient(h))
              .redeem(EntryCode.parse(_qr)!, device: 'd', callsign: 'A');
          return 'none';
        } on RoomApiException catch (e) {
          return e.code;
        }
      }

      expect(
        await failure((_) async => http.Response('{"code":"CODE_USED"}', 409)),
        'CODE_USED',
      );
      expect(
        await failure((_) async => http.Response('<html>', 502)),
        'ROOM_SERVER',
      );
      expect(
        await failure((_) async => http.Response('{}', 200)),
        'ROOM_SERVER',
      );
      expect(
        await failure((_) async => throw const SocketException('x')),
        'NET_CONNECT',
      );
    });

    test('把入場碼、裝置秘密與呼號送到 QR Code 上的服務', () async {
      late http.Request sent;
      final t = await HttpVenueApi(
        client: MockClient((r) async {
          sent = r;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'room_url': 'https://r',
                'credential': 'c',
                'session': '早場',
                'venue': '場地',
              }),
            ),
            200,
          );
        }),
      ).redeem(EntryCode.parse(_qr)!, device: 'dev', callsign: 'WOLF');
      expect(sent.url.toString(), 'https://venue.example.com/v1/redeem');
      expect(jsonDecode(sent.body), {
        'code': _code,
        'device': 'dev',
        'callsign': 'WOLF',
      });
      expect(t.session, '早場');
    });
  });

  group('房間', () {
    setUp(() async {
      build();
      await tak.init();
      await room.init();
    });

    test('掃碼入場：沒有 TAK 設定也能連線，資格只存安全儲存區', () async {
      expect(await room.enter(_qr, ' WOLF '), isTrue);
      expect(api.calls.single.$3, 'WOLF');
      expect(api.calls.single.$2.length, 64);
      expect(bridge.lastRoom, (
        'https://room.example.com',
        'secret-credential',
      ));
      final saved = File('${dir.path}/room/room.json').readAsStringSync();
      expect(saved, contains('下午場'));
      expect(saved, isNot(contains('secret-credential')));

      // 收到自己的身分之前不算連上，也沒有 uid 可用。
      bridge.emit(
        const TakEventDto(isContact: false, kind: TakEventKind.connected),
      );
      await pump();
      expect(tak.status, TakStatus.connecting);
      expect(tak.uid, isNull);
      expect(tak.sendChat('hi'), isFalse);

      bridge.emit(roomEvent(status()));
      await pump();
      expect(tak.status, TakStatus.connected);
      expect(tak.uid, 'NXR-m1-0');
      expect(tak.callsign, 'WOLF');
      expect(await tak.ownUid(), 'NXR-m1-0');
      expect(tak.sendChat('hi'), isTrue);
      expect(bridge.chats.single.senderUid, 'NXR-m1-0');
      expect(bridge.chats.single.senderCallsign, 'WOLF');
    });

    test('換陣營會清掉先前的隊友與訊息；重新連線只重設隊友', () async {
      await room.enter(_qr, 'WOLF');
      bridge.emit(roomEvent(status()));
      await pump();
      tak.sendChat('red secret');
      expect(tak.messages, hasLength(1));
      identityChanges = 0;

      bridge.emit(roomEvent(status()));
      await pump();
      expect(tak.messages, hasLength(1));
      expect(identityChanges, 0);

      bridge.emit(roomEvent(status(uid: 'NXR-m1-1', faction: '藍隊')));
      await pump();
      expect(tak.messages, isEmpty);
      expect(tak.units, isEmpty);
      expect(identityChanges, 1);
      expect(tak.uid, 'NXR-m1-1');
    });

    test('重開 App 自動回到房間；離開後不再回去，但記得呼號', () async {
      await room.enter(_qr, 'WOLF');
      bridge.lastRoom = null;
      final again = RoomController(tak: tak, api: api, store: store);
      await again.init();
      expect(again.ticket!.session, '下午場');
      expect(bridge.lastRoom, isNotNull);

      await again.leave();
      expect(tak.inRoom, isFalse);
      expect(tak.uid, startsWith('NEXTAK-'));
      expect(await store.load(), isNull);
      expect(await store.loadCallsign(), 'WOLF');
    });

    test('被移出後丟棄資格並說明原因', () async {
      await room.enter(_qr, 'WOLF');
      bridge.emit(roomEvent(status()));
      bridge.emit(
        const TakEventDto(
          isContact: false,
          kind: TakEventKind.disconnected,
          code: 'REMOVED',
        ),
      );
      await pump();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(room.errorCode, 'REMOVED');
      expect(room.ticket, isNull);
      expect(tak.inRoom, isFalse);
      expect(await store.load(), isNull);
    });

    test('暫時斷線保留資格與聊天', () async {
      await room.enter(_qr, 'WOLF');
      bridge.emit(roomEvent(status()));
      await pump();
      tak.sendChat('hi');
      bridge.emit(
        TakEventDto(
          isContact: false,
          kind: TakEventKind.disconnected,
          code: 'NET_CLOSED',
          retryInMs: BigInt.from(1000),
        ),
      );
      await pump();
      expect(tak.status, TakStatus.retrying);
      expect(room.ticket, isNotNull);
      expect(tak.messages, hasLength(1));
    });

    test('在房間裡不會切到 TAK Server', () async {
      await room.enter(_qr, 'WOLF');
      await tak.connect();
      expect(tak.errorCode, 'TAK_IN_ROOM');
      expect(tak.inRoom, isTrue);
      expect(bridge.lastConfig, isNull);
    });

    test('入場失敗時不連線；同一支手機重試用同一個裝置秘密', () async {
      expect(await room.enter('hello', 'WOLF'), isFalse);
      expect(room.errorCode, 'ROOM_NOT_A_CODE');
      expect(api.calls, isEmpty);

      api.fail = 'CODE_USED';
      expect(await room.enter(_qr, 'WOLF'), isFalse);
      expect(room.errorCode, 'CODE_USED');
      expect(bridge.lastRoom, isNull);

      api.fail = null;
      expect(await room.enter(_qr, 'WOLF'), isTrue);
      expect(api.calls[0].$2, api.calls[1].$2);
    });
  });

  testWidgets('房間頁：輸入呼號、掃碼、顯示隊伍、離開', (tester) async {
    await tester.runAsync(() async {
      build();
      await tak.init();
      await room.init();
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: RoomPage(controller: room, scanner: (_) async => _qr),
      ),
    );
    FilledButton scan() => tester.widget(find.byKey(const Key('room-scan')));
    expect(scan().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('room-callsign')), 'WOLF');
    await tester.pump();
    expect(scan().onPressed, isNotNull);

    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
    }

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('room-scan')));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      bridge.emit(roomEvent(status()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settle();
    expect(find.text('紅隊'), findsOneWidget);
    expect(find.text('測試場地'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);

    await tester.runAsync(() async => room.leave());
    await settle();
    expect(find.byKey(const Key('room-scan')), findsOneWidget);
    await tester.runAsync(() async => tak.disconnect());
  });
}
