import '../room/venue_api.dart';

/// 場地。介紹文字由業者填寫。
class Venue {
  const Venue({
    required this.id,
    required this.name,
    this.area = '',
    this.intro = '',
    this.fee = '',
    this.rules = '',
    this.lat,
    this.lon,
    this.verified = false,
  });

  factory Venue.fromJson(Map<String, dynamic> j) => Venue(
    id: j['id'] as String,
    name: j['name'] as String,
    area: j['area'] as String? ?? '',
    intro: j['intro'] as String? ?? '',
    fee: j['fee'] as String? ?? '',
    rules: j['rules'] as String? ?? '',
    lat: (j['lat'] as num?)?.toDouble(),
    lon: (j['lon'] as num?)?.toDouble(),
    verified: j['verified'] as bool? ?? false,
  );

  final String id;
  final String name;
  final String area;
  final String intro;
  final String fee;
  final String rules;
  final double? lat;
  final double? lon;

  /// 通過驗證後才會出現在大廳並能開房。
  final bool verified;

  /// 建立或修改時送出的內容（驗證狀態由服務決定）。
  Map<String, Object?> toInput() => {
    'name': name,
    'area': area,
    'intro': intro,
    'fee': fee,
    'rules': rules,
    'lat': lat,
    'lon': lon,
  };
}

/// 大廳裡的一個房間：只有狀態與人數。
class LobbyRoom {
  const LobbyRoom({
    required this.name,
    required this.state,
    required this.players,
    required this.capacity,
  });

  factory LobbyRoom.fromJson(Map<String, dynamic> j) => LobbyRoom(
    name: j['name'] as String,
    state: j['state'] as String,
    players: j['players'] as int,
    capacity: j['capacity'] as int,
  );

  final String name;
  final String state;
  final int players;
  final int capacity;
}

/// 玩家自行開的公開場次：只有名稱、狀態與人數。
class PlayerSession {
  const PlayerSession({
    required this.room,
    required this.server,
    required this.info,
  });

  factory PlayerSession.fromJson(Map<String, dynamic> j) => PlayerSession(
    room: j['room'] as String,
    server: j['room_url'] as String,
    info: LobbyRoom.fromJson(j),
  );

  final String room;

  /// 房間伺服器的網址，申請加入時使用。
  final String server;
  final LobbyRoom info;
}

class LobbyVenue {
  const LobbyVenue(this.venue, this.rooms);

  factory LobbyVenue.fromJson(Map<String, dynamic> j) => LobbyVenue(
    Venue.fromJson(j['venue'] as Map<String, dynamic>),
    [for (final r in _list(j['rooms'])) LobbyRoom.fromJson(r)],
  );

  final Venue venue;
  final List<LobbyRoom> rooms;
}

/// 自己管理的場地。
class ManagedVenue {
  const ManagedVenue(this.venue, {required this.owner});

  final Venue venue;

  /// 業者；否則是工作人員。
  final bool owner;
}

class Account {
  const Account({
    required this.id,
    required this.login,
    required this.callsign,
  });

  factory Account.fromJson(Map<String, dynamic> j) => Account(
    id: j['id'] as String,
    login: j['login'] as String,
    callsign: j['callsign'] as String,
  );

  final String id;
  final String login;
  final String callsign;
}

class StaffMember {
  const StaffMember(this.account, {required this.owner});

  final Account account;
  final bool owner;
}

/// 對帳數字：發出 = 入場 + 作廢 + 未使用。
class SessionCounts {
  const SessionCounts({
    required this.issued,
    required this.entered,
    required this.voided,
    required this.waiting,
  });

  factory SessionCounts.fromJson(Map<String, dynamic> j) => SessionCounts(
    issued: j['issued'] as int,
    entered: j['entered'] as int,
    voided: j['voided'] as int,
    waiting: j['waiting'] as int,
  );

  final int issued;
  final int entered;
  final int voided;
  final int waiting;
}

class VenueSession {
  const VenueSession({
    required this.id,
    required this.name,
    required this.capacity,
    required this.createdAt,
    required this.ended,
    required this.counts,
  });

  factory VenueSession.fromJson(Map<String, dynamic> j) {
    final s = j['session'] as Map<String, dynamic>;
    return VenueSession(
      id: s['id'] as String,
      name: s['name'] as String,
      capacity: s['capacity'] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (s['created_at'] as int) * 1000,
        isUtc: true,
      ),
      ended: s['ended'] as bool,
      counts: SessionCounts.fromJson(j['counts'] as Map<String, dynamic>),
    );
  }

  final String id;
  final String name;
  final int capacity;
  final DateTime createdAt;
  final bool ended;
  final SessionCounts counts;
}

class RoomSide {
  const RoomSide(this.id, this.name);

  final String id;
  final String name;
}

/// 單一場次的即時狀態。
class SessionDetail {
  const SessionDetail({
    required this.state,
    required this.players,
    required this.online,
    required this.sides,
  });

  factory SessionDetail.fromJson(Map<String, dynamic> j) {
    final r = j['room'];
    if (r is! Map<String, dynamic>) {
      return const SessionDetail(
        state: 'ended',
        players: 0,
        online: 0,
        sides: [],
      );
    }
    return SessionDetail(
      state: r['state'] as String,
      players: r['players'] as int,
      online: r['players_online'] as int,
      sides: [
        for (final f in _list(r['factions']))
          RoomSide(f['id'] as String, f['name'] as String),
      ],
    );
  }

  final String state;
  final int players;
  final int online;
  final List<RoomSide> sides;
}

class RoomPlayer {
  const RoomPlayer({
    required this.id,
    required this.name,
    required this.side,
    required this.online,
    required this.organizer,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> j) => RoomPlayer(
    id: j['id'] as String,
    name: j['name'] as String,
    side: j['faction'] as String?,
    online: j['online'] as bool,
    organizer: j['role'] == 'organizer',
  );

  final String id;
  final String name;

  /// 所屬隊伍代碼；等待分隊為 null。
  final String? side;
  final bool online;
  final bool organizer;
}

/// 發出的入場碼。
class IssuedCode {
  const IssuedCode(this.id, this.url);

  final String id;

  /// QR Code 內容。
  final String url;
}

List<Map<String, dynamic>> _list(Object? j) =>
    (j! as List).cast<Map<String, dynamic>>();

/// 場地服務的用戶端。每個方法失敗時丟出 [RoomApiException]。
class LobbyApi {
  LobbyApi(this.server, {this.token, JsonHttp? http})
    : _http = http ?? JsonHttp();

  final Uri server;
  final String? token;
  final JsonHttp _http;

  LobbyApi withToken(String? token) =>
      LobbyApi(server, token: token, http: _http);

  Future<T> _call<T>(
    String method,
    String path,
    T Function(dynamic) read, [
    Object? body,
  ]) async {
    final j = await _http.send(
      method,
      server.resolve(path),
      token: token,
      body: body,
    );
    try {
      return read(j);
    } on TypeError {
      // 伺服器回應的格式和 App 不同（例如版本較舊）。
      throw const RoomApiException('ROOM_SERVER');
    }
  }

  static void _none(dynamic _) {}

  /// 註冊或登入，回傳登入權杖。
  Future<String> register(String login, String password, String callsign) =>
      _call('POST', '/v1/accounts', (j) => j['token'] as String, {
        'login': login,
        'password': password,
        'callsign': callsign,
      });

  Future<String> login(String login, String password) => _call(
    'POST',
    '/v1/login',
    (j) => j['token'] as String,
    {'login': login, 'password': password},
  );

  Future<void> logout() => _call('DELETE', '/v1/login', _none);

  Future<void> deleteAccount() => _call('DELETE', '/v1/me', _none);

  Future<(Account, List<ManagedVenue>)> me() => _call(
    'GET',
    '/v1/me',
    (j) => (
      Account.fromJson(j['account'] as Map<String, dynamic>),
      [
        for (final v in _list(j['venues']))
          ManagedVenue(
            Venue.fromJson(v['venue'] as Map<String, dynamic>),
            owner: v['role'] == 'owner',
          ),
      ],
    ),
  );

  Future<List<LobbyVenue>> lobby() => _call(
    'GET',
    '/v1/lobby',
    (j) => [for (final v in _list(j)) LobbyVenue.fromJson(v)],
  );

  /// 玩家自辦的公開場次。
  Future<List<PlayerSession>> playerSessions() => _call(
    'GET',
    '/v1/player-sessions',
    (j) => [for (final s in _list(j)) PlayerSession.fromJson(s)],
  );

  /// 把自己開的場次公開到大廳。[code] 由房間伺服器發給開場者，只能用一次。
  Future<void> publishSession(String code, String title) => _call(
    'POST',
    '/v1/player-sessions',
    _none,
    {'code': code, 'title': title},
  );

  /// 建立（[Venue.id] 為空）或修改場地。
  Future<void> saveVenue(Venue v) => v.id.isEmpty
      ? _call('POST', '/v1/venues', _none, v.toInput())
      : _call('PUT', '/v1/venues/${v.id}', _none, v.toInput());

  Future<List<StaffMember>> staff(String venue) => _call(
    'GET',
    '/v1/venues/$venue/staff',
    (j) => [
      for (final s in _list(j))
        StaffMember(
          Account.fromJson(s['account'] as Map<String, dynamic>),
          owner: s['role'] == 'owner',
        ),
    ],
  );

  Future<void> addStaff(String venue, String login) => _call(
    'PUT',
    '/v1/venues/$venue/staff',
    _none,
    {'login': login, 'role': 'staff'},
  );

  Future<void> removeStaff(String venue, String account) =>
      _call('DELETE', '/v1/venues/$venue/staff/$account', _none);

  Future<List<VenueSession>> sessions(String venue) => _call(
    'GET',
    '/v1/venues/$venue/sessions',
    (j) => [for (final s in _list(j)) VenueSession.fromJson(s)],
  );

  Future<void> createSession(
    String venue, {
    required String name,
    required int capacity,
    required List<String> sides,
  }) => _call('POST', '/v1/venues/$venue/sessions', _none, {
    'name': name,
    'capacity': capacity,
    'factions': [
      for (final (i, s) in sides.indexed) {'id': 'side${i + 1}', 'name': s},
    ],
  });

  Future<SessionDetail> session(String id) => _call(
    'GET',
    '/v1/sessions/$id',
    (j) => SessionDetail.fromJson(j as Map<String, dynamic>),
  );

  /// `standby`、`active` 或 `ended`。
  Future<void> setState(String id, String state) =>
      _call('PATCH', '/v1/sessions/$id', _none, {'state': state});

  static IssuedCode _code(dynamic j) =>
      IssuedCode(j['id'] as String, j['url'] as String);

  Future<IssuedCode> issue(String session) =>
      _call('POST', '/v1/sessions/$session/codes', _code);

  Future<bool> codeUsed(String session, String code) => _call(
    'GET',
    '/v1/sessions/$session/codes/$code',
    (j) => j['used'] as bool,
  );

  Future<void> voidCode(String session, String code) =>
      _call('DELETE', '/v1/sessions/$session/codes/$code', _none);

  Future<List<RoomPlayer>> players(String session) => _call(
    'GET',
    '/v1/sessions/$session/players',
    (j) => [for (final p in _list(j)) RoomPlayer.fromJson(p)],
  );

  Future<void> removePlayer(String session, String player) =>
      _call('DELETE', '/v1/sessions/$session/players/$player', _none);

  /// 換手機：為同一名玩家發新碼。
  Future<IssuedCode> reissue(String session, String player) =>
      _call('POST', '/v1/sessions/$session/players/$player/reissue', _code);

  /// 分隊建議：玩家代碼 → 隊伍代碼。
  Future<Map<String, String?>> suggestion(String session) => _call(
    'GET',
    '/v1/sessions/$session/suggestion',
    (j) => {
      for (final a in _list(j)) a['member'] as String: a['faction'] as String?,
    },
  );

  Future<void> assign(String session, Map<String, String?> sides) =>
      _call('POST', '/v1/sessions/$session/assign', _none, [
        for (final e in sides.entries) {'member': e.key, 'faction': e.value},
      ]);

  /// 以主辦方身分進入房間的資格。
  Future<RoomTicket> organize(String session, String venue) => _call(
    'POST',
    '/v1/sessions/$session/organize',
    (j) => roomTicketFromJson(j, venue: venue),
  );
}
