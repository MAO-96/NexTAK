import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nextak/room/device_status.dart';
import 'package:nextak/room/session_api.dart';
import 'package:nextak/room/venue_api.dart';

final inviteA = 'A' * 43;
final inviteB = 'B' * 43;
final sessionKey = 'K' * 43;

/// 不加密的假實作：密文是「sealed(金鑰):內容」，方便檢查送出了什麼。
class FakeCrypto implements SessionCrypto {
  @override
  String newKey() => sessionKey;
  @override
  String sealName(String key, String name) => 'sealed($key):$name';
  @override
  Future<(String, Uint8List)> sealBlob(Uint8List data) async =>
      (sessionKey, Uint8List.fromList(data.reversed.toList()));
  @override
  Future<Uint8List> openBlob(String key, Uint8List data) async =>
      Uint8List.fromList(data.reversed.toList());
  @override
  (String, String) requestKeys() => ('secret', 'public');
  @override
  String wrap(String publicKey, String plain) => 'for($publicKey):$plain';
  @override
  String unwrap(String secret, String sealed) {
    if (secret != 'secret' || !sealed.startsWith('for(public):')) {
      throw Exception('SEAL_INVALID');
    }
    return sealed.substring('for(public):'.length);
  }
}

/// 記憶體裡的房間伺服器自助場次介面。
class FakeSessionServer {
  final log = <(String, Object?)>[];
  final blobs = <String, Uint8List>{};
  String invite = inviteA;
  String? listing;
  String? fail;
  Object? answer;

  Object? body(String path) => log.lastWhere((e) => e.$1 == path).$2;

  late final api = SessionApi(
    http: JsonHttp(client: MockClient((r) async => _reply(r))),
  );

  http.Response _reply(http.Request r) {
    final path = '${r.method} ${r.url.path}';
    final blob = path.contains('/blobs');
    log.add((
      path,
      blob || r.body.isEmpty ? null : jsonDecode(r.body) as Object?,
    ));
    if (fail case final f?) return _json({'code': f}, 400);
    final open =
        path == 'POST /v1/play/sessions' ||
        path == 'POST /v1/play/join' ||
        path.contains('/requests/room');
    if (!open && r.headers['authorization'] != 'Bearer cred') {
      return _json({'code': 'UNAUTHORIZED'}, 401);
    }
    switch (path) {
      case 'POST /v1/play/sessions':
        return _json({'room': 'r', 'credential': 'cred', 'invite': invite});
      case 'POST /v1/play/join':
        return (jsonDecode(r.body) as Map)['invite'] == invite
            ? _json({'member': <String, Object?>{}, 'credential': 'cred'})
            : _json({'code': 'CODE_INVALID'}, 404);
      case 'PATCH /v1/play/session':
        if ((jsonDecode(r.body) as Map)['listed'] == false) listing = null;
        return _json({'id': 'r', 'listing': ?listing});
      case 'POST /v1/play/session/invite':
      case 'DELETE /v1/play/session/members/m2':
        invite = inviteB;
        return _json({'invite': invite});
      case 'POST /v1/play/session/listing':
        return _json({'code': 'once'});
      case 'POST /v1/play/requests/room':
        return _json({'token': 'poll'});
      case 'GET /v1/play/requests/room':
        return answer == 'denied'
            ? _json({'code': 'REQUEST_NOT_FOUND'}, 404)
            : _json({'sealed': answer});
      case 'POST /v1/play/blobs':
        final id = 'blob${blobs.length}'.padRight(22, '_');
        blobs[id] = r.bodyBytes;
        return _json({'id': id});
      default:
        if (blobs[r.url.pathSegments.last] case final b?) {
          return http.Response.bytes(b, 200);
        }
        return http.Response('', 204);
    }
  }

  static http.Response _json(Object j, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(j)), status);
}

class FakeDevice implements DeviceStatus {
  List<ReadinessItem> issues = [];
  final opened = <ReadinessItem>[];
  final shared = <String>[];

  @override
  Future<List<ReadinessItem>> problems() async => issues;
  @override
  Future<void> open(ReadinessItem item) async => opened.add(item);
  @override
  Future<int?> battery() async => 80;
  @override
  Future<bool> share(String text) async {
    shared.add(text);
    return true;
  }
}
