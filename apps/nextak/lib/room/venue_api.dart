import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 服務回傳或本機產生的穩定錯誤碼。
class RoomApiException implements Exception {
  const RoomApiException(this.code);

  final String code;

  @override
  String toString() => code;
}

/// 入場 QR Code 的內容：`https://<服務>/j#<入場碼>`。
class EntryCode {
  const EntryCode({required this.server, required this.code});

  final Uri server;
  final String code;

  /// 不是入場碼時回傳 null。只接受 https；http 僅限本機測試。
  static EntryCode? parse(String text) {
    final u = Uri.tryParse(text.trim());
    if (u == null || u.host.isEmpty || u.path != '/j' || u.userInfo != '') {
      return null;
    }
    if (!isSecure(u)) return null;
    final code = u.fragment;
    if (!RegExp(r'^[A-Za-z0-9_-]{20,128}$').hasMatch(code)) return null;
    return EntryCode(
      server: Uri(scheme: u.scheme, host: u.host, port: u.port),
      code: code,
    );
  }

  static bool isSecure(Uri u) =>
      u.scheme == 'https' ||
      (u.scheme == 'http' && (u.host == 'localhost' || u.host == '127.0.0.1'));
}

/// 掃碼換得的入場資格。
class RoomTicket {
  const RoomTicket({
    required this.roomUrl,
    required this.credential,
    required this.session,
    required this.venue,
  });

  final String roomUrl;

  /// 秘密，只存系統安全儲存區。
  final String credential;
  final String session;
  final String venue;
}

/// 場地服務。測試時可替換。
abstract class VenueApi {
  /// 以入場碼換取入場資格。同一支手機（[device] 相同）可以重試。
  Future<RoomTicket> redeem(
    EntryCode code, {
    required String device,
    required String callsign,
  });
}

class HttpVenueApi implements VenueApi {
  HttpVenueApi({http.Client? client}) : _http = JsonHttp(client: client);

  final JsonHttp _http;

  @override
  Future<RoomTicket> redeem(
    EntryCode code, {
    required String device,
    required String callsign,
  }) async => roomTicketFromJson(
    await _http.send(
      'POST',
      code.server.resolve('/v1/redeem'),
      body: {'code': code.code, 'device': device, 'callsign': callsign},
    ),
  );
}

RoomTicket roomTicketFromJson(Object? j, {String venue = ''}) {
  if (j case {'room_url': final String url, 'credential': final String c}) {
    return RoomTicket(
      roomUrl: url,
      credential: c,
      session: j['session'] as String? ?? '',
      venue: j['venue'] as String? ?? venue,
    );
  }
  throw const RoomApiException('ROOM_SERVER');
}

/// JSON 請求；所有失敗都轉成 [RoomApiException]。
class JsonHttp {
  JsonHttp({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 15);

  /// 回傳解析後的 JSON；沒有內容時為 null。
  Future<Object?> send(
    String method,
    Uri url, {
    String? token,
    Object? body,
  }) async {
    final request = http.Request(method, url);
    // 登入權杖與入場碼不能跟著轉址送到別的網站。
    request.followRedirects = false;
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response r;
    try {
      r = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
    } on TimeoutException {
      throw const RoomApiException('NET_TIMEOUT');
    } on Exception {
      throw const RoomApiException('NET_CONNECT');
    }
    final ok = r.statusCode >= 200 && r.statusCode < 300;
    if (ok && r.bodyBytes.isEmpty) return null;
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (ok) return j;
      if (j case {'code': final String code}) throw RoomApiException(code);
    } on FormatException {
      // 不是這個服務的回應（例如代理的錯誤頁）。
    }
    throw const RoomApiException('ROOM_SERVER');
  }
}
