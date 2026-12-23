import 'dart:typed_data';

import '../src/rust/api/session.dart' as rust;
import 'venue_api.dart';

/// 自助場次的邀請連結：`https://<伺服器>/s#<邀請碼>.<場次金鑰>`。
///
/// `#` 之後的內容瀏覽器不會送給伺服器，所以伺服器拿不到金鑰。
class SessionInvite {
  const SessionInvite({
    required this.server,
    required this.invite,
    required this.key,
  });

  final Uri server;
  final String invite;
  final String key;

  static final _secret = RegExp(r'^([A-Za-z0-9_-]{43})\.([A-Za-z0-9_-]{43})$');

  /// 接受邀請連結，或邀請頁開啟 App 用的 `nextak://join?s=…&k=…`。不是邀請時回傳 null。
  static SessionInvite? parse(String text) {
    // 從聊天軟體分享來的文字可能前後還有說明。
    final found = RegExp(r'(https?|nextak)://\S+').firstMatch(text)?.group(0);
    final u = found == null ? null : Uri.tryParse(found);
    if (u == null) return null;
    if (u.scheme == 'nextak') {
      if (u.host != 'join') return null;
      final server = Uri.tryParse(u.queryParameters['s'] ?? '');
      return server == null ? null : _of(server, u.queryParameters['k'] ?? '');
    }
    return u.path == '/s' ? _of(u, u.fragment) : null;
  }

  static SessionInvite? _of(Uri u, String secret) {
    final m = _secret.firstMatch(secret);
    if (m == null || u.host.isEmpty || u.userInfo != '') return null;
    if (!EntryCode.isSecure(u)) return null;
    return SessionInvite(
      server: Uri(scheme: u.scheme, host: u.host, port: u.port),
      invite: m.group(1)!,
      key: m.group(2)!,
    );
  }

  String get link => '$server/s#$invite.$key';
}

/// 端對端加密。測試時可替換，不需載入原生函式庫。
abstract class SessionCrypto {
  String newKey();
  String sealName(String key, String name);
  Future<(String key, Uint8List data)> sealBlob(Uint8List data);
  Future<Uint8List> openBlob(String key, Uint8List data);
  (String secret, String publicKey) requestKeys();
  String wrap(String publicKey, String plain);
  String unwrap(String secret, String sealed);
}

class RustSessionCrypto implements SessionCrypto {
  const RustSessionCrypto();

  @override
  String newKey() => rust.sessionNewKey();

  @override
  String sealName(String key, String name) =>
      rust.sessionSealName(key: key, name: name);

  @override
  Future<(String, Uint8List)> sealBlob(Uint8List data) async {
    final b = await rust.sessionSealBlob(data: data);
    return (b.key, b.data);
  }

  @override
  Future<Uint8List> openBlob(String key, Uint8List data) =>
      rust.sessionOpenBlob(key: key, data: data);

  @override
  (String, String) requestKeys() {
    final k = rust.sessionRequestKeys();
    return (k.secret, k.publicKey);
  }

  @override
  String wrap(String publicKey, String plain) =>
      rust.sessionWrap(publicKey: publicKey, plain: plain);

  @override
  String unwrap(String secret, String sealed) =>
      rust.sessionUnwrap(secret: secret, sealed: sealed);
}

/// 房間伺服器的自助場次介面（docs/ROOM-SERVER.md §8）。名稱與呼號由呼叫端先加密。
class SessionApi {
  SessionApi({JsonHttp? http}) : _http = http ?? JsonHttp();

  final JsonHttp _http;

  static T _expect<T>(T? v) =>
      v ?? (throw const RoomApiException('ROOM_SERVER'));

  static String _field(Object? j, String name) => _expect(switch (j) {
    final Map<String, dynamic> m when m[name] is String => m[name] as String,
    _ => null,
  });

  Uri _url(RoomTicket t, String path) =>
      Uri.parse(t.roomUrl).resolve('/v1/play/$path');

  /// 開場；回傳（入場資格、邀請碼）。
  Future<(String, String)> open(
    Uri server, {
    required String name,
    required String callsign,
    required String device,
  }) async {
    final j = await _http.send(
      'POST',
      server.resolve('/v1/play/sessions'),
      body: {'name': name, 'callsign': callsign, 'device': device},
    );
    return (_field(j, 'credential'), _field(j, 'invite'));
  }

  /// 以邀請加入，回傳入場資格。
  Future<String> join(
    SessionInvite invite, {
    required String callsign,
    required String device,
  }) async => _field(
    await _http.send(
      'POST',
      invite.server.resolve('/v1/play/join'),
      body: {'invite': invite.invite, 'callsign': callsign, 'device': device},
    ),
    'credential',
  );

  /// 改變狀態（`standby`、`active`、`ended`）或取消公開；都省略時只查詢。
  /// 回傳是否公開在大廳。
  Future<bool> update(RoomTicket t, {String? state, bool? listed}) async {
    final j = await _http.send(
      'PATCH',
      _url(t, 'session'),
      token: t.credential,
      body: {'state': ?state, 'listed': ?listed},
    );
    return j is Map<String, dynamic> && j['listing'] != null;
  }

  /// 換新邀請碼，舊的立即失效。
  Future<String> rotateInvite(RoomTicket t) async => _field(
    await _http.send('POST', _url(t, 'session/invite'), token: t.credential),
    'invite',
  );

  /// 移除成員並換新邀請碼。
  Future<String> kick(RoomTicket t, String member) async => _field(
    await _http.send(
      'DELETE',
      _url(t, 'session/members/${Uri.encodeComponent(member)}'),
      token: t.credential,
    ),
    'invite',
  );

  Future<void> handOver(RoomTicket t, String member) => _http.send(
    'POST',
    _url(t, 'session/host'),
    token: t.credential,
    body: {'member': member},
  );

  Future<void> leave(RoomTicket t) =>
      _http.send('POST', _url(t, 'session/leave'), token: t.credential);

  /// 取得把場次公開到大廳用的一次性代碼。
  Future<String> listingCode(RoomTicket t) async => _field(
    await _http.send('POST', _url(t, 'session/listing'), token: t.credential),
    'code',
  );

  /// 申請加入公開場次，回傳查詢結果用的權杖。
  Future<String> request(
    Uri server,
    String room, {
    required String name,
    required String publicKey,
  }) async => _field(
    await _http.send(
      'POST',
      _requests(server, room),
      body: {'name': name, 'public_key': publicKey},
    ),
    'token',
  );

  /// 查詢申請結果；還在等待時為 null，被拒絕時丟出 `REQUEST_NOT_FOUND`。
  Future<String?> pollRequest(Uri server, String room, String token) async {
    final j = await _http.send('GET', _requests(server, room), token: token);
    return switch (j) {
      {'sealed': final String s} => s,
      _ => null,
    };
  }

  static Uri _requests(Uri server, String room) =>
      server.resolve('/v1/play/requests/${Uri.encodeComponent(room)}');

  /// 同意（附上包好的邀請連結）或拒絕申請。
  Future<void> answer(RoomTicket t, String request, {String? sealed}) =>
      _http.send(
        'POST',
        _url(t, 'session/requests/${Uri.encodeComponent(request)}'),
        token: t.credential,
        body: {'sealed': sealed},
      );

  Future<String> upload(RoomTicket t, Uint8List sealed) async {
    final out = await _http.sendRaw(
      'POST',
      _url(t, 'blobs'),
      token: t.credential,
      contentType: 'application/octet-stream',
      body: sealed,
    );
    return blobId(out);
  }

  Future<Uint8List> download(RoomTicket t, String id) =>
      _http.sendRaw('GET', _url(t, 'blobs/$id'), token: t.credential);

  static String blobId(Uint8List response) {
    final m = RegExp(r'"id"\s*:\s*"([A-Za-z0-9_-]{22})"')
        .firstMatch(String.fromCharCodes(response));
    return _expect(m?.group(1));
  }
}
