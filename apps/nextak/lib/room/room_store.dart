import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../tak/tak_settings.dart' show SecretStore;
import 'venue_api.dart';

/// 房間資料的保存：場次名稱與呼號存 `room/room.json`，入場資格與裝置秘密存 [SecretStore]。
class RoomStore {
  RoomStore({required this.rootDir, required this.secrets});

  final Directory rootDir;
  final SecretStore secrets;

  static const _credentialKey = 'room.credential';
  static const _keyKey = 'room.key';
  static const _inviteKey = 'room.invite';
  static const _deviceKey = 'room.device';

  File get _file => File('${rootDir.path}/room.json');

  Future<Map<String, dynamic>> _read() async {
    try {
      final j = jsonDecode(await _file.readAsString());
      return j is Map<String, dynamic> ? j : {};
    } on FileSystemException {
      return {};
    } on FormatException {
      return {};
    }
  }

  Future<void> _write(Map<String, dynamic> j) async {
    await rootDir.create(recursive: true);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(j));
    await tmp.rename(_file.path);
  }

  /// 目前的入場資格；沒有在房間裡時為 null。
  Future<RoomTicket?> load() async {
    final j = await _read();
    final url = j['roomUrl'];
    final credential = await secrets.read(_credentialKey);
    if (url is! String || credential == null) return null;
    return RoomTicket(
      roomUrl: url,
      credential: credential,
      session: j['session'] as String? ?? '',
      venue: j['venue'] as String? ?? '',
      key: await secrets.read(_keyKey),
      invite: await secrets.read(_inviteKey),
    );
  }

  Future<void> save(RoomTicket t) async {
    // 先寫資格：中途失敗時最多是「沒有房間」，不會留下對不上的網址。
    await secrets.write(_credentialKey, t.credential);
    await secrets.write(_keyKey, t.key);
    await secrets.write(_inviteKey, t.invite);
    await _write({
      ...await _read(),
      'roomUrl': t.roomUrl,
      'session': t.session,
      'venue': t.venue,
    });
  }

  /// 清除入場資格，保留呼號與上次開場的伺服器。
  Future<void> clear() async {
    await secrets.write(_credentialKey, null);
    await secrets.write(_keyKey, null);
    await secrets.write(_inviteKey, null);
    final callsign = await loadCallsign();
    final server = await loadServer();
    await _write({'callsign': ?callsign, 'server': ?server});
  }

  Future<String?> loadCallsign() async {
    final v = (await _read())['callsign'];
    return v is String && v.isNotEmpty ? v : null;
  }

  Future<void> saveCallsign(String v) async =>
      _write({...await _read(), 'callsign': v});

  /// 上次開場使用的伺服器。
  Future<String?> loadServer() async {
    final v = (await _read())['server'];
    return v is String && v.isNotEmpty ? v : null;
  }

  Future<void> saveServer(String v) async =>
      _write({...await _read(), 'server': v});

  /// 這支手機的隨機秘密，只用來辨認同一支手機重試同一張入場碼。
  Future<String> device() => _device(_deviceKey);

  /// 自助場次用的裝置秘密。每個伺服器各一個：任何人都能架設伺服器並傳邀請連結，
  /// 不可讓它拿到在別的伺服器也有效的秘密。
  Future<String> deviceFor(Uri server) =>
      _device('$_deviceKey.${server.authority}');

  Future<String> _device(String key) async {
    final old = await secrets.read(key);
    if (old != null) return old;
    final r = Random.secure();
    final v = List.generate(
      32,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await secrets.write(key, v);
    return v;
  }
}
