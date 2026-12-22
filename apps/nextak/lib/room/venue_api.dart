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
  HttpVenueApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 15);

  @override
  Future<RoomTicket> redeem(
    EntryCode code, {
    required String device,
    required String callsign,
  }) async {
    final j = await _post(code.server.resolve('/v1/redeem'), {
      'code': code.code,
      'device': device,
      'callsign': callsign,
    });
    final url = j['room_url'], credential = j['credential'];
    if (url is! String || credential is! String) {
      throw const RoomApiException('ROOM_SERVER');
    }
    return RoomTicket(
      roomUrl: url,
      credential: credential,
      session: j['session'] as String? ?? '',
      venue: j['venue'] as String? ?? '',
    );
  }

  Future<Map<String, dynamic>> _post(Uri url, Object body) async {
    final http.Response r;
    try {
      r = await _client
          .post(
            url,
            headers: {'content-type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const RoomApiException('NET_TIMEOUT');
    } on Exception {
      throw const RoomApiException('NET_CONNECT');
    }
    Object? j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      j = null;
    }
    final map = j is Map<String, dynamic> ? j : const <String, dynamic>{};
    if (r.statusCode >= 200 && r.statusCode < 300) return map;
    final code = map['code'];
    throw RoomApiException(code is String ? code : 'ROOM_SERVER');
  }
}
