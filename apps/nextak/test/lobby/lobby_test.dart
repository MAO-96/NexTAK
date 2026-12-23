import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/lobby/lobby_api.dart';
import 'package:nextak/lobby/lobby_controller.dart';
import 'package:nextak/lobby/lobby_page.dart';
import 'package:nextak/lobby/venue_admin_page.dart';
import 'package:nextak/lobby/venue_edit_page.dart';
import 'package:nextak/room/room_controller.dart';
import 'package:nextak/room/room_store.dart';
import 'package:nextak/room/venue_api.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/tak/tak_settings.dart';

import '../tak/fake_tak.dart';

/// 記憶體裡的場地服務，只實作畫面會用到的行為。
class FakeVenueServer {
  final log = <String>[];
  final used = <String>{};
  final voided = <String>[];
  Object? assigned;
  Object? created;
  int codes = 0;
  int capacity = 10;
  String state = 'standby';
  String? fail;
  bool owner = true;

  static const venue = {
    'id': 'v1',
    'name': '測試場地',
    'area': '桃園',
    'intro': '室內場',
    'fee': '400',
    'rules': '全程戴護目鏡',
    'lat': 25.0,
    'lon': 121.5,
    'verified': true,
  };

  Map<String, Object?> get session => {
    'session': {
      'id': 's1',
      'venue_id': 'v1',
      'room_id': 'r1',
      'name': '早場',
      'capacity': capacity,
      'created_at': 1700000000,
      'ended': false,
    },
    'counts': {
      'issued': codes,
      'entered': used.length,
      'voided': voided.length,
      'waiting': codes - used.length - voided.length,
    },
  };

  JsonHttp get client => JsonHttp(
    client: MockClient((r) async {
      final path = '${r.method} ${r.url.path}';
      log.add(path);
      if (fail case final f?) return _json({'code': f}, 400);
      final signedIn = r.headers['authorization'] == 'Bearer tok';
      if (path == 'POST /v1/login') {
        final b = jsonDecode(r.body) as Map;
        return b['password'] == 'right-password'
            ? _json({'token': 'tok'})
            : _json({'code': 'LOGIN_FAILED'}, 401);
      }
      if (!signedIn) return _json({'code': 'UNAUTHORIZED'}, 401);
      return _reply(path, r.body);
    }),
  );

  http.Response _reply(String path, String body) {
    if (path.startsWith('DELETE /v1/sessions/s1/codes/')) {
      voided.add(path.split('/').last);
      return http.Response('', 204);
    }
    if (path.startsWith('GET /v1/sessions/s1/codes/')) {
      return _json({'used': used.contains(path.split('/').last)});
    }
    switch (path) {
      case 'GET /v1/me':
        return _json({
          'account': {'id': 'a1', 'login': 'boss', 'callsign': 'BOSS'},
          'venues': [
            {'venue': venue, 'role': owner ? 'owner' : 'staff'},
          ],
        });
      case 'GET /v1/lobby':
        return _json([
          {
            'venue': venue,
            'rooms': [
              {
                'session': 's1',
                'name': '早場',
                'state': state,
                'players': 7,
                'capacity': capacity,
              },
            ],
          },
        ]);
      case 'GET /v1/player-sessions':
        return _json([
          {
            'room': 'p1',
            'room_url': 'https://room.example.com',
            'name': '週末練習',
            'state': 'standby',
            'players': 3,
            'capacity': 40,
          },
        ]);
      case 'GET /v1/venues/v1/sessions':
        return _json([session]);
      case 'POST /v1/venues/v1/sessions':
        created = jsonDecode(body);
        return _json(session);
      case 'GET /v1/sessions/s1':
        return _json({...session, 'room': _room});
      case 'PATCH /v1/sessions/s1':
        state = (jsonDecode(body) as Map)['state'] as String;
        return _json({...session, 'room': _room});
      case 'POST /v1/sessions/s1/codes':
        if (codes - voided.length >= capacity) {
          return _json({'code': 'ROOM_FULL'}, 409);
        }
        codes++;
        return _json({
          'id': 'c$codes',
          'url': 'https://v.example.com/j#$codes',
        });
      case 'GET /v1/sessions/s1/players':
        return _json([
          _player('p1', 'WOLF', null),
          _player('p2', 'FOX', null),
          _player('p3', 'BEAR', 'side1'),
          {..._player('o1', 'BOSS', null), 'role': 'organizer'},
        ]);
      case 'GET /v1/sessions/s1/suggestion':
        return _json([
          {'member': 'p1', 'faction': 'side2'},
          {'member': 'p2', 'faction': 'side1'},
        ]);
      case 'POST /v1/sessions/s1/assign':
        assigned = jsonDecode(body);
        return _json([]);
      case 'POST /v1/sessions/s1/organize':
        return _json({
          'room_url': 'https://room.example.com',
          'credential': 'organizer-secret',
          'session': '早場',
        });
    }
    return _json({'code': 'NOT_FOUND'}, 404);
  }

  Map<String, Object?> get _room => {
    'id': 'r1',
    'name': '早場',
    'state': state,
    'capacity': capacity,
    'factions': [
      {'id': 'side1', 'name': '紅隊'},
      {'id': 'side2', 'name': '藍隊'},
    ],
    'players': 3,
    'players_online': 2,
  };

  static Map<String, Object?> _player(String id, String name, String? side) => {
    'id': id,
    'name': name,
    'role': 'player',
    'faction': side,
    'online': true,
  };

  static http.Response _json(Object? j, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(j)), status);
}

void main() {
  late FakeVenueServer server;
  late MemorySecretStore secrets;
  late Directory dir;
  late LobbyController lobby;
  late RoomController room;
  late FakeTakBridge bridge;

  LobbyController make() => LobbyController(
    rootDir: Directory('${dir.path}/room'),
    secrets: secrets,
    connect: (u) => LobbyApi(u, http: server.client),
  );

  Future<bool> signIn() =>
      lobby.signIn('venue.example.com', 'boss', 'right-password');

  void build() {
    server = FakeVenueServer();
    secrets = MemorySecretStore();
    dir = Directory.systemTemp.createTempSync('nextak-lobby');
    lobby = make();
    bridge = FakeTakBridge();
    final tak = TakController(
      bridge: bridge,
      settingsStore: TakSettingsStore(rootDir: dir, secrets: secrets),
      location: FakeLocation(),
    );
    room = RoomController(
      tak: tak,
      api: HttpVenueApi(),
      store: RoomStore(
        rootDir: Directory('${dir.path}/room'),
        secrets: secrets,
      ),
    );
  }

  test('大廳位址：自動補 https，拒絕不安全或無效的位址', () {
    String? p(String s) => LobbyController.parseServer(s)?.toString();
    expect(p('venue.example.com'), 'https://venue.example.com');
    expect(p('https://venue.example.com/x?y'), 'https://venue.example.com');
    expect(p('http://127.0.0.1:8480'), 'http://127.0.0.1:8480');
    for (final bad in ['', 'http://venue.example.com', 'https://a@b.example']) {
      expect(p(bad), isNull, reason: bad);
    }
  });

  test('場地位置的格式', () {
    expect(VenueEditPage.parsePosition(' '), (null, null));
    expect(VenueEditPage.parsePosition('25.03, 121.56'), (25.03, 121.56));
    for (final bad in ['25', '91, 0', '0, 181', 'a, b', '1,2,3']) {
      expect(VenueEditPage.parsePosition(bad), isNull, reason: bad);
    }
  });

  group('登入', () {
    setUp(build);

    test('登入後讀取大廳；重開仍登入；權杖不寫進檔案', () async {
      expect(await lobby.signIn('v.example.com', 'boss', 'x'), isFalse);
      expect(lobby.errorCode, 'LOGIN_FAILED');
      expect(lobby.api, isNull);

      expect(await signIn(), isTrue);
      expect(lobby.account!.callsign, 'BOSS');
      expect(lobby.venues.single.rooms.single.players, 7);
      expect(lobby.managed.single.owner, isTrue);
      final saved = File('${dir.path}/room/lobby.json').readAsStringSync();
      expect(saved, isNot(contains('tok')));

      final again = make();
      await again.init();
      expect(again.api, isNotNull);
      expect(await again.refresh(), isTrue);
    });

    test('登入過期回到登入畫面；連線失敗保留登入', () async {
      await signIn();
      server.fail = 'ROOM_SERVER';
      expect(await lobby.refresh(), isFalse);
      expect(lobby.errorCode, 'ROOM_SERVER');
      expect(lobby.api, isNotNull);

      server.fail = 'UNAUTHORIZED';
      expect(await lobby.refresh(), isFalse);
      expect(lobby.api, isNull);
      expect(lobby.server.toString(), 'https://venue.example.com');
    });

    test('回應格式不符時回報錯誤碼', () async {
      final api = LobbyApi(
        Uri.parse('https://v.example.com'),
        token: 'tok',
        http: JsonHttp(
          client: MockClient((_) async => http.Response('{}', 200)),
        ),
      );
      await expectLater(
        api.lobby(),
        throwsA(
          isA<RoomApiException>().having((e) => e.code, 'code', 'ROOM_SERVER'),
        ),
      );
    });
  });

  group('畫面', () {
    Future<void> show(WidgetTester tester, Widget Function() page) async {
      await tester.runAsync(() async {
        build();
        await room.tak.init();
        await signIn();
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: page(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Widget admin() => VenueAdminPage(
      lobby: lobby,
      venueId: 'v1',
      room: room,
      qrView: (d) => Text('QR $d'),
    );

    testWidgets('大廳列出場地與人數；場地頁有介紹與導航', (tester) async {
      (double, double)? target;
      await show(
        tester,
        () => LobbyPage(
          controller: lobby,
          room: room,
          mapStyle: '',
          onNavigate: (lat, lon) => target = (lat, lon),
        ),
      );
      expect(find.text('7 / 10'), findsOneWidget);
      await tester.tap(find.byKey(const Key('venue-v1')));
      await tester.pumpAndSettle();
      expect(find.text('全程戴護目鏡'), findsOneWidget);
      await tester.tap(find.byKey(const Key('venue-navigate')));
      await tester.pumpAndSettle();
      expect(target, (25.0, 121.5));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('發碼：用掉後自動換下一張，離開時作廢未使用的碼', (tester) async {
      await show(tester, admin);
      await tester.tap(find.byKey(const Key('code-start')));
      await tester.pumpAndSettle();
      expect(find.text('QR https://v.example.com/j#1'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('QR https://v.example.com/j#1'), findsOneWidget);

      server.used.add('c1');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('QR https://v.example.com/j#2'), findsOneWidget);
      expect(server.voided, isEmpty);

      await tester.tap(find.byKey(const Key('code-replace')));
      await tester.pumpAndSettle();
      expect(server.voided, ['c2']);
      expect(find.text('QR https://v.example.com/j#3'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(server.voided, ['c2', 'c3']);
    });

    testWidgets('名額用完時收起舊碼並說明', (tester) async {
      await show(tester, admin);
      server.capacity = 1;
      await tester.tap(find.byKey(const Key('code-start')));
      await tester.pumpAndSettle();
      server.used.add('c1');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.textContaining('QR '), findsNothing);
      expect(find.text('The room is full'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('建議分隊要確認才套用，可先調整', (tester) async {
      await show(tester, admin);
      await tester.tap(find.text('Players'));
      await tester.pumpAndSettle();
      // 主辦方不列在玩家裡。
      expect(find.text('BOSS'), findsNothing);
      await tester.tap(find.byKey(const Key('player-split')));
      await tester.pumpAndSettle();
      expect(server.assigned, isNull);
      expect(find.text('紅隊 2'), findsOneWidget);
      expect(find.text('藍隊 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('split-p2')));
      await tester.pump();
      expect(find.text('藍隊 2'), findsOneWidget);
      await tester.tap(find.byKey(const Key('split-apply')));
      await tester.pumpAndSettle();
      expect(server.assigned, [
        {'member': 'p1', 'faction': 'side2'},
        {'member': 'p2', 'faction': 'side2'},
      ]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('房間：開始、開新房間、以主辦方進入', (tester) async {
      await show(tester, admin);
      await tester.tap(find.text('Rooms'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-state')));
      await tester.pumpAndSettle();
      expect(server.state, 'active');
      expect(find.text('Back to standby'), findsOneWidget);

      await tester.tap(find.byKey(const Key('session-new')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('session-name')), '晚場');
      await tester.enterText(find.byKey(const Key('session-sides')), 'A、B，C');
      await tester.pump();
      await tester.tap(find.byKey(const Key('session-create')));
      await tester.pumpAndSettle();
      expect(server.created, {
        'name': '晚場',
        'capacity': 40,
        'factions': [
          {'id': 'side1', 'name': 'A'},
          {'id': 'side2', 'name': 'B'},
          {'id': 'side3', 'name': 'C'},
        ],
      });

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('session-organize')));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pump();
      expect(bridge.lastRoom, ('https://room.example.com', 'organizer-secret'));
      expect(room.ticket!.venue, '測試場地');
      await tester.runAsync(room.leave);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
