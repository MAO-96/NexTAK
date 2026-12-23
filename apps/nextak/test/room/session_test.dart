import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/chat/chat_archive.dart';
import 'package:nextak/chat/chat_extra.dart';
import 'package:nextak/chat/chat_tools.dart';
import 'package:nextak/chat/room_chat.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/l10n/app_localizations_en.dart';
import 'package:nextak/room/device_status.dart';
import 'package:nextak/room/room_controller.dart';
import 'package:nextak/room/room_page.dart';
import 'package:nextak/room/room_store.dart';
import 'package:nextak/room/session_api.dart';
import 'package:nextak/room/venue_api.dart';
import 'package:nextak/tak/chat_page.dart';
import 'package:nextak/tak/tak_bridge.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/tak/tak_settings.dart';

import '../tak/fake_tak.dart';
import 'fake_session.dart';

class _NoVenue implements VenueApi {
  @override
  Future<RoomTicket> redeem(
    EntryCode code, {
    required String device,
    required String callsign,
  }) => throw const RoomApiException('CODE_INVALID');
}

class _Photos implements ChatPhotos {
  @override
  bool get canTakePhoto => true;
  @override
  Future<Uint8List?> pick({required bool camera}) async => Uint8List.fromList([
    0xFF, 0xD8, 0xFF, 0xDA, 0, 2, 1, 0xFF, 0xD9, //
  ]);
}

class _Recorder implements VoiceRecorder {
  bool allowed = true;
  int cancelled = 0;
  @override
  Future<bool> start() async => allowed;
  @override
  Future<Uint8List?> stop() async => Uint8List.fromList([1, 2, 3]);
  @override
  Future<void> cancel() async => cancelled++;
}

const _server = 'https://play.example.com';
String get _link => '$_server/s#$inviteA.$sessionKey';

void main() {
  late Directory dir;
  late FakeTakBridge bridge;
  late MemorySecretStore secrets;
  late TakController tak;
  late FakeSessionServer server;
  late RoomStore store;
  late RoomController room;
  late DateTime now;

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  RoomController controller() => RoomController(
    tak: tak,
    api: _NoVenue(),
    store: store,
    sessions: server.api,
    crypto: FakeCrypto(),
    mediaDir: Directory('${dir.path}/chat/media'),
    pollEvery: const Duration(milliseconds: 5),
  );

  Future<void> build() async {
    dir = Directory.systemTemp.createTempSync('nextak-session');
    addTearDown(() => dir.deleteSync(recursive: true));
    bridge = FakeTakBridge();
    secrets = MemorySecretStore();
    now = DateTime.utc(2026, 12, 23, 12);
    tak = TakController(
      bridge: bridge,
      settingsStore: TakSettingsStore(rootDir: dir, secrets: secrets),
      location: FakeLocation(),
      clock: () => now,
      archive: ChatArchive(Directory('${dir.path}/chat')),
    );
    server = FakeSessionServer();
    store = RoomStore(rootDir: Directory('${dir.path}/room'), secrets: secrets);
    await tak.init();
    room = controller();
    await room.init();
  }

  void emitRoom({
    bool host = false,
    String state = 'standby',
    bool reset = true,
  }) => bridge.emit(
    TakEventDto(
      isContact: false,
      kind: TakEventKind.room,
      room: RoomStatusDto(
        name: '週末練習',
        state: state,
        organizer: false,
        uid: 'NXR-m1-0',
        callsign: 'WOLF',
        reset: reset,
        host: host,
        session: true,
      ),
    ),
  );

  void emitMembers() => bridge.emit(
    const TakEventDto(
      isContact: false,
      kind: TakEventKind.roomMembers,
      members: [
        RoomMemberDto(
          id: 'm2',
          uid: 'NXR-m2-0',
          name: 'FOX',
          organizer: false,
          host: false,
          online: true,
        ),
      ],
    ),
  );

  TakEventDto chat(String id, String text, {String? group, String? ext}) => ev(
    TakEventKind.chat,
    message: ChatDto(
      messageId: id,
      senderUid: 'NXR-m2-0',
      senderCallsign: 'FOX',
      groupId: group,
      groupName: group == null ? null : 'Alpha',
      groupMembers: group == null ? null : ['NXR-m1-0', 'NXR-m2-0'],
      text: text,
      timestampMs: now.millisecondsSinceEpoch,
      ext: ext,
    ),
  );

  TakEventDto signal(
    Map<String, Object?> j, {
    String? key,
    bool trusted = false,
  }) => TakEventDto(
    kind: TakEventKind.chatSignal,
    isContact: false,
    ok: trusted,
    signal: ChatSignalDto(
      id: 's',
      senderUid: 'NXR-m2-0',
      key: key,
      json: jsonEncode(j),
      timestampMs: now.millisecondsSinceEpoch,
    ),
  );

  test('邀請連結：網址與開啟 App 的連結相同；拒絕不安全或不完整的', () {
    final a = SessionInvite.parse('加入我的場次：$_link 快來')!;
    expect(a.link, _link);
    final b = SessionInvite.parse(
      'nextak://join?s=${Uri.encodeQueryComponent(_server)}'
      '&k=$inviteA.$sessionKey',
    )!;
    expect(b.link, _link);
    expect(
      SessionInvite.parse('http://127.0.0.1:8470/s#$inviteA.$sessionKey')!.link,
      'http://127.0.0.1:8470/s#$inviteA.$sessionKey',
    );
    for (final bad in [
      'http://play.example.com/s#$inviteA.$sessionKey',
      '$_server/x#$inviteA.$sessionKey',
      '$_server/s#$inviteA',
      'https://u@play.example.com/s#$inviteA.$sessionKey',
      'nextak://other?s=$_server&k=$inviteA.$sessionKey',
      'nextak://join?s=ftp://x&k=$inviteA.$sessionKey',
      '',
    ]) {
      expect(SessionInvite.parse(bad), isNull, reason: bad);
    }
  });

  group('場次', () {
    setUp(build);

    test('開場：名稱與呼號先加密，金鑰不送到伺服器也不寫進檔案', () async {
      expect(await room.open(Uri.parse(_server), ' 週末練習 ', 'WOLF'), isTrue);
      final sent = server.body('POST /v1/play/sessions')! as Map;
      expect(sent['name'], 'sealed($sessionKey):週末練習');
      expect(sent['callsign'], 'sealed($sessionKey):WOLF');
      expect(bridge.lastRoom, (_server, 'cred'));
      expect(bridge.lastRoomKey, sessionKey);
      expect(room.invite!.link, _link);
      final saved = File('${dir.path}/room/room.json').readAsStringSync();
      for (final secret in [sessionKey, inviteA, 'cred']) {
        expect(saved, isNot(contains(secret)));
      }
      // 重開 App 仍是開場者，也還有邀請連結。
      final again = controller();
      await again.init();
      expect(again.invite!.link, _link);
      expect(again.server, _server);
    });

    test('加入：裝置秘密依伺服器不同；失效的邀請說明原因', () async {
      expect(await room.enter(_link, 'FOX'), isTrue);
      final device = (server.body('POST /v1/play/join')! as Map)['device'];
      expect(device, isNot(await store.device()));
      expect(
        await store.deviceFor(Uri.parse('https://other.example.com')),
        isNot(device),
      );
      expect(room.invite, isNull);
      await room.leave();
      expect(server.log.last.$1, 'POST /v1/play/session/leave');
      expect(room.inside, isFalse);

      server.invite = inviteB;
      expect(await room.enter(_link, 'FOX'), isFalse);
      expect(room.errorCode, 'CODE_INVALID');
    });

    test('離線也能離開', () async {
      await room.enter(_link, 'FOX');
      server.fail = 'INTERNAL';
      await room.leave();
      expect(room.inside, isFalse);
      expect(room.errorCode, isNull);
    });

    test('開場者：移除成員後邀請換新；失敗時保留原狀', () async {
      await room.open(Uri.parse(_server), 'x', 'WOLF');
      expect(await room.kick('m2'), isTrue);
      expect(room.invite!.invite, inviteB);
      expect((await store.load())!.invite, inviteB);
      server.fail = 'NOT_ALLOWED';
      expect(await room.renewInvite(), isFalse);
      expect(room.errorCode, 'NOT_ALLOWED');
      expect(room.invite!.invite, inviteB);
    });

    test('公開：代碼交給大廳後才算公開，可以取消', () async {
      await room.open(Uri.parse(_server), 'x', 'WOLF');
      String? got;
      await room.list((c) async => got = c);
      expect((got, room.listed), ('once', true));
      expect(await room.unlist(), isTrue);
      expect(room.listed, isFalse);
      await room.list((_) => throw const RoomApiException('UNAUTHORIZED'));
      expect(room.listed, isFalse);
    });

    test('同意加入申請：把邀請包給申請者', () async {
      await room.open(Uri.parse(_server), 'x', 'WOLF');
      emitRoom(host: true);
      final asked = <String>[];
      tak.onJoinRequest = (r) => asked.add(r.name);
      const r = JoinRequestDto(id: 'q1', name: 'BEAR', publicKey: 'public');
      bridge.emit(
        const TakEventDto(
          kind: TakEventKind.joinRequest,
          isContact: false,
          request: r,
        ),
      );
      await pump();
      expect(asked, ['BEAR']);
      expect(tak.joinRequests, hasLength(1));
      await room.answer(r, accept: true);
      expect(server.body('POST /v1/play/session/requests/q1'), {
        'sealed': 'for(public):$_link',
      });
      await room.answer(r, accept: false);
      expect(server.body('POST /v1/play/session/requests/q1'), {
        'sealed': null,
      });
    });

    test('申請加入公開場次：同意後自動加入；拒絕與取消', () async {
      final uri = Uri.parse(_server);
      final done = room.requestJoin(uri, 'room', 'FOX');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(room.waiting, isTrue);
      server.answer = 'for(public):$_link';
      expect(await done, isTrue);
      expect(bridge.lastRoomKey, sessionKey);
      await room.leave();

      server.answer = 'denied';
      expect(await room.requestJoin(uri, 'room', 'FOX'), isFalse);
      expect(room.errorCode, 'REQUEST_NOT_FOUND');

      // 指向別的伺服器的邀請不接受。
      server.answer =
          'for(public):https://evil.example.com/s#$inviteA.$sessionKey';
      expect(await room.requestJoin(uri, 'room', 'FOX'), isFalse);
      expect(room.errorCode, 'CODE_INVALID');

      server.answer = null;
      final wait = room.requestJoin(uri, 'room', 'FOX');
      room.cancelRequest();
      expect(await wait, isFalse);
      expect(room.errorCode, isNull);
    });

    test('示範場：有隊友、會回話；Mesh 連線時不能進入；不留紀錄', () async {
      final t = AppLocalizationsEn();
      final busy = RoomController(
        tak: tak,
        api: _NoVenue(),
        store: store,
        meshActive: () => true,
      );
      await busy.startDemo('WOLF', () => t);
      expect(busy.inside, isFalse);
      expect(busy.errorCode, 'DEMO_MESH_ACTIVE');

      await room.startDemo('WOLF', () => t);
      await pump();
      expect(tak.roomMembers, hasLength(3));
      expect(tak.messages.single.text, t.demoHello);
      expect(tak.sendChat('hi'), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      expect(tak.messages.map((m) => m.text), contains(t.demoReply));
      final mine = tak.messages.firstWhere((m) => m.senderUid == tak.uid);
      expect(tak.roomChat!.stateOf(mine.messageId), ChatSendState.sent);
      expect(tak.roomChat!.reactionsOf(mine.messageId), {'👍': 1});
      expect(bridge.lastRoom, isNull);
      await room.leave();
      expect(tak.messages, isEmpty);
      expect(tak.inRoom, isFalse);
      expect(Directory('${dir.path}/chat').existsSync(), isFalse);
    });
  });

  group('房間聊天', () {
    setUp(() async {
      await build();
      await room.enter(_link, 'WOLF');
      emitRoom();
      emitMembers();
      await pump();
    });

    test('送出、收到回覆、失敗重送；重開 App 後補送', () async {
      tak.sendChat('one');
      final id = bridge.chats.single.messageId;
      final c = tak.roomChat!;
      expect(c.stateOf(id), ChatSendState.pending);
      now = now.add(const Duration(seconds: 5));
      c.resend();
      expect(bridge.chats, hasLength(1));
      now = now.add(const Duration(seconds: 6));
      c.resend();
      expect(bridge.chats.map((m) => m.messageId), [id, id]);

      bridge.emit(ev(TakEventKind.chatSent, uid: id));
      await pump();
      expect(c.stateOf(id), ChatSendState.failed);
      c.retry(tak.messages.first);
      expect(c.stateOf(id), ChatSendState.pending);

      // App 重開：聊天還在，未送出的繼續送。
      await tak.disconnect();
      bridge.chats.clear();
      await room.init();
      emitRoom();
      await pump();
      expect(tak.messages.single.text, 'one');
      tak.roomChat!.resend();
      expect(bridge.chats.single.messageId, id);
      expect(tak.messages, hasLength(1));

      // 離開後聊天與附件都刪除。
      await room.leave();
      expect(
        Directory('${dir.path}/chat')
            .listSync()
            .map((f) => f.path)
            .where((p) => p.contains('NXR')),
        isEmpty,
      );
    });

    test('群組：送給成員；收到別人的群組訊息後可以回覆', () async {
      final c = tak.roomChat!;
      final g = c.createGroup('Bravo', ['NXR-m2-0'])!;
      expect(c.send('go', conversation: 'group:${g.id}'), isTrue);
      expect(bridge.chats.last.groupMembers, ['NXR-m1-0', 'NXR-m2-0']);
      expect(tak.conversation(null), isEmpty);
      expect(tak.conversation('group:${g.id}'), hasLength(1));

      bridge.emit(chat('x', 'hi', group: 'g9'));
      await pump();
      expect(tak.unread('group:g9'), 1);
      expect(c.groups['g9']!.name, 'Alpha');
      expect(c.send('ok', conversation: 'group:unknown'), isFalse);
    });

    test('置頂與限制發言只接受開場者', () async {
      final c = tak.roomChat!;
      const pin = {
        'pin': {'id': 'x', 'name': 'FOX', 'text': 'meet'},
      };
      bridge.emit(signal(pin, key: 'chat.pin'));
      bridge.emit(signal({'hostOnly': true}, key: 'chat.policy'));
      await pump();
      expect((c.pinned, c.hostOnly), (null, false));
      bridge.emit(signal(pin, key: 'chat.pin', trusted: true));
      bridge.emit(
        signal({'hostOnly': true}, key: 'chat.policy', trusted: true),
      );
      await pump();
      expect(c.pinned!.text, 'meet');
      expect(tak.sendChat('no'), isFalse);
      expect(c.canPost('NXR-m2-0'), isTrue);

      // 自己成為開場者後沿用目前的設定。
      emitRoom(host: true, reset: false);
      await pump();
      expect(c.canPost(null), isTrue);
      expect(bridge.signals.map((s) => s.key), ['chat.pin', 'chat.policy']);
    });

    test('表情每人一個，再按一次取消；不接受其他內容', () async {
      bridge.emit(chat('x', 'hi'));
      bridge.emit(
        signal({
          'react': {'id': 'x', 'emoji': '👍'},
        }),
      );
      bridge.emit(
        signal({
          'react': {'id': 'x', 'emoji': '<script>'},
        }),
      );
      await pump();
      final c = tak.roomChat!;
      c.react(tak.messages.last, '👍');
      expect(c.reactionsOf('x'), {'👍': 2});
      c.react(tak.messages.last, '👌');
      expect(c.reactionsOf('x'), {'👍': 1, '👌': 1});
      c.react(tak.messages.last, '👌');
      expect(c.reactionsOf('x'), {'👍': 1});
    });

    test('附件：上傳密文，另一端以訊息裡的金鑰解開', () async {
      final c = tak.roomChat!;
      final data = Uint8List.fromList([1, 2, 3]);
      final m = await c.media!.upload(ChatMediaKind.photo, data);
      expect(server.blobs[m.id], [3, 2, 1]);
      final f = File('${dir.path}/chat/media/${m.id}.img');
      expect(f.readAsBytesSync(), data);
      f.deleteSync();
      expect((await c.media!.fetch(m)).readAsBytesSync(), data);
      final before = server.log.length;
      await c.media!.fetch(m);
      expect(server.log, hasLength(before));
      await expectLater(
        c.media!.upload(ChatMediaKind.photo, Uint8List(3 * 1024 * 1024)),
        throwsA(isA<RoomApiException>()),
      );
    });

    test('新標記自動出現在聊天，移動不重複', () async {
      TakEventDto marker(double lat) => ev(
        TakEventKind.unit,
        cotType: 'b-m-p-s-m',
        position: PositionDto(
          uid: 'mk',
          callsign: 'RP',
          lat: lat,
          lon: 121,
          timestampMs: now.millisecondsSinceEpoch,
          staleMs: now.millisecondsSinceEpoch + 60000,
        ),
      );
      bridge
        ..emit(marker(25))
        ..emit(marker(26));
      await pump();
      final m = tak.messages.single;
      expect(m.text, 'RP');
      expect(ChatExtra.parse(m.ext).marker, (25.0, 121.0));
      expect(tak.unreadTotal, 0);
    });
  });

  // ---- 畫面 ----

  Future<void> show(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: home,
      ),
    );
    await tester.pump();
  }

  /// 點選後讓真正的檔案與網路動作完成。
  Future<void> act(WidgetTester tester, Future<void> Function() f) async {
    await tester.runAsync(() async {
      await f();
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Finder key(String k) => find.byKey(Key(k));

  testWidgets('開場到開始：檢查手機、開場、分享、開始', (tester) async {
    await tester.runAsync(build);
    final device = FakeDevice()..issues = [ReadinessItem.battery];
    await show(
      tester,
      RoomPage(
        controller: room,
        device: device,
        qrView: (d) => Text(d, key: const Key('qr')),
      ),
    );
    await act(tester, () => tester.tap(key('ready-battery')));
    expect(device.opened, [ReadinessItem.battery]);

    await tester.enterText(key('room-callsign'), 'WOLF');
    await tester.pump();
    await tester.tap(key('session-new'));
    await tester.pump();
    await tester.enterText(key('session-name'), '週末練習');
    await tester.enterText(key('session-server'), 'play.example.com');
    await tester.pump();
    await act(tester, () => tester.tap(key('session-open')));
    await act(tester, () async {
      emitRoom(host: true);
      emitMembers();
    });
    expect(tester.widget<Text>(key('qr')).data, _link);
    await act(tester, () => tester.tap(key('session-share')));
    expect(device.shared.single, contains(_link));
    await act(tester, () => tester.tap(key('session-start')));
    expect(server.body('PATCH /v1/play/session'), {'state': 'active'});

    await tester.tap(key('member-menu-m2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await act(tester, () => tester.tap(key('confirm')));
    expect(tester.widget<Text>(key('qr')).data, contains(inviteB));
    await tester.runAsync(tak.disconnect);
  });

  testWidgets('從邀請連結加入；已在房間裡時提醒先離開', (tester) async {
    await tester.runAsync(build);
    final invite = SessionInvite.parse(_link);
    await show(tester, RoomPage(controller: room, invite: invite));
    expect(key('session-invited'), findsOneWidget);
    await tester.enterText(key('room-callsign'), 'FOX');
    await tester.pump();
    await act(tester, () => tester.tap(key('session-join')));
    await act(tester, () async => emitRoom());
    expect(key('room-name'), findsOneWidget);
    expect(key('session-inside'), findsNothing);
    expect(key('session-start'), findsNothing);
    await show(tester, const SizedBox());
    await show(tester, RoomPage(controller: room, invite: invite));
    expect(key('session-inside'), findsOneWidget);
    await tester.runAsync(tak.disconnect);
  });

  testWidgets('聊天頁：回覆、表情、提及、照片與語音', (tester) async {
    await tester.runAsync(build);
    final recorder = _Recorder();
    await tester.runAsync(() async {
      await room.enter(_link, 'WOLF');
      emitRoom(host: true);
      emitMembers();
      bridge.emit(chat('x', 'where are you @wolf'));
      await pump();
    });
    await show(
      tester,
      ConversationPage(
        controller: tak,
        conversation: null,
        title: 'All',
        tools: ChatTools(photos: _Photos(), recorder: recorder),
      ),
    );
    Future<void> menu(String action) async {
      await tester.longPress(key('chat-message-x'));
      await tester.pumpAndSettle();
      await tester.tap(key(action));
      await tester.pumpAndSettle();
    }

    await menu('chat-react-👍');
    expect(find.text('👍 1'), findsOneWidget);
    await menu('chat-action-pin');
    expect(key('chat-pin'), findsOneWidget);

    await menu('chat-action-reply');
    await tester.enterText(key('chat-input'), 'here @fo');
    await tester.pump();
    await tester.tap(key('chat-mention-FOX'));
    await tester.pump();
    await tester.tap(key('chat-send'));
    await tester.pump();
    final sent = bridge.chats.single;
    expect(sent.text, 'here @FOX');
    expect(ChatExtra.parse(sent.ext).quote!.id, 'x');
    expect(key('chat-reply'), findsNothing);
    expect(key('chat-state-pending'), findsOneWidget);

    await act(tester, () => tester.tap(key('chat-attach')));
    await act(tester, () => tester.tap(key('chat-gallery')));
    await act(tester, () async {});
    expect(
      ChatExtra.parse(bridge.chats.last.ext).media!.kind,
      ChatMediaKind.photo,
    );

    await tester.tap(key('chat-record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(key('chat-voice-cancel'));
    await tester.pump();
    expect(recorder.cancelled, 1);
    await tester.tap(key('chat-record'));
    await tester.pump();
    await act(tester, () => tester.tap(key('chat-voice-send')));
    await act(tester, () async {});
    expect(
      ChatExtra.parse(bridge.chats.last.ext).media!.kind,
      ChatMediaKind.voice,
    );
    expect(key('chat-voice-cancel'), findsNothing);
    await show(tester, const SizedBox());
    await tester.runAsync(tak.disconnect);
  });

  testWidgets('限制發言時說明原因；建立群組', (tester) async {
    await tester.runAsync(build);
    await tester.runAsync(() async {
      await room.enter(_link, 'WOLF');
      emitRoom();
      emitMembers();
      bridge.emit(
        signal({'hostOnly': true}, key: 'chat.policy', trusted: true),
      );
      await pump();
    });
    await show(tester, ChatListPage(controller: tak));
    await tester.tap(key('chat-new-group'));
    await tester.pumpAndSettle();
    await tester.enterText(key('group-name'), 'Bravo');
    await tester.tap(key('group-member-NXR-m2-0'));
    await tester.pump();
    await tester.tap(key('group-create'));
    await tester.pumpAndSettle();
    await tester.enterText(key('chat-input'), 'go');
    await tester.pump();
    await tester.tap(key('chat-send'));
    await tester.pump();
    expect(bridge.chats.single.groupName, 'Bravo');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2 members'), findsOneWidget);
    await tester.tap(key('chat-all'));
    await tester.pumpAndSettle();
    expect(key('chat-host-only'), findsOneWidget);
    expect(key('chat-input'), findsNothing);
    await show(tester, const SizedBox());
    await tester.runAsync(tak.disconnect);
  });
}
