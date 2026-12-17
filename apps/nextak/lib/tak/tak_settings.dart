import 'team.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 憑證密碼的儲存區。正式版用系統安全儲存（Android Keystore、iOS Keychain、
/// Windows DPAPI）；測試用記憶體版。
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);

  /// 刪除所有密碼（清除本機資料用）。
  Future<void> clear();
}

class SecureSecretStore implements SecretStore {
  const SecureSecretStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) => value == null
      ? _storage.delete(key: key)
      : _storage.write(key: key, value: value);

  @override
  Future<void> clear() => _storage.deleteAll();
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> clear() async => values.clear();
}

/// 一組 TAK Server 連線設定（不含密碼與憑證內容）。
class TakServerSettings {
  const TakServerSettings({
    required this.host,
    required this.port,
    required this.tls,
    required this.verifyHostname,
    required this.callsign,
    this.team = defaultTeam,
    this.role = defaultRole,
    this.description,
  });

  final String host;
  final int port;
  final bool tls;
  final bool verifyHostname;
  final String callsign;

  /// 自己的隊伍顏色與職務（TAK 名稱，見 `team.dart`），TAK Server 與 Mesh 共用。
  final String team;
  final String role;
  final String? description;

  static const defaultPort = 8089;

  Map<String, dynamic> toJson() => {
    'host': host,
    'port': port,
    'tls': tls,
    'verifyHostname': verifyHostname,
    'callsign': callsign,
    'team': team,
    'role': role,
    if (description != null) 'description': description,
  };

  factory TakServerSettings.fromJson(Map<String, dynamic> j) =>
      TakServerSettings(
        host: j['host'] as String? ?? '',
        port: j['port'] as int? ?? defaultPort,
        tls: j['tls'] as bool? ?? true,
        verifyHostname: j['verifyHostname'] as bool? ?? false,
        callsign: j['callsign'] as String? ?? '',
        team: teamColors.contains(j['team'])
            ? j['team'] as String
            : defaultTeam,
        role: teamRoles.contains(j['role']) ? j['role'] as String : defaultRole,
        description: j['description'] as String?,
      );
}

/// TAK 連線設定與憑證的保存：設定存 `tak/server.json`，憑證檔存 App 私有資料夾
/// `tak/client.p12`、`tak/ca.p12`，密碼存 [SecretStore]。
class TakSettingsStore {
  TakSettingsStore({required this.rootDir, required this.secrets});

  final Directory rootDir;
  final SecretStore secrets;

  static const _clientPassKey = 'tak.clientPassword';
  static const _caPassKey = 'tak.caPassword';

  File get _settingsFile => File('${rootDir.path}/server.json');
  File get clientCertFile => File('${rootDir.path}/client.p12');
  File get caFile => File('${rootDir.path}/ca.p12');
  File get _uidFile => File('${rootDir.path}/uid');

  Future<TakServerSettings?> load() async {
    if (!await _settingsFile.exists()) return null;
    try {
      final j = jsonDecode(await _settingsFile.readAsString()) as Map;
      return TakServerSettings.fromJson(j.cast<String, dynamic>());
    } on FormatException {
      return null;
    }
  }

  Future<void> save(TakServerSettings s) async {
    await rootDir.create(recursive: true);
    await _settingsFile.writeAsString(jsonEncode(s.toJson()));
  }

  /// 本機唯一識別碼（第一次使用時產生，之後固定，讓 ATAK 的私訊視窗沿用）。
  Future<String> uid() async {
    if (await _uidFile.exists()) {
      final v = (await _uidFile.readAsString()).trim();
      if (v.isNotEmpty) return v;
    }
    final r = Random.secure();
    final hex = List.generate(
      8,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final uid = 'NEXTAK-${hex.toUpperCase()}';
    await rootDir.create(recursive: true);
    await _uidFile.writeAsString(uid);
    return uid;
  }

  Future<Uint8List?> readClientCert() => _readOrNull(clientCertFile);
  Future<Uint8List?> readCa() => _readOrNull(caFile);
  Future<String> clientPassword() async =>
      await secrets.read(_clientPassKey) ?? '';
  Future<String> caPassword() async => await secrets.read(_caPassKey) ?? '';

  Future<void> saveClientCert(Uint8List data, String password) async {
    await rootDir.create(recursive: true);
    await clientCertFile.writeAsBytes(data, flush: true);
    await secrets.write(_clientPassKey, password);
  }

  Future<void> saveCa(Uint8List data, String password) async {
    await rootDir.create(recursive: true);
    await caFile.writeAsBytes(data, flush: true);
    await secrets.write(_caPassKey, password);
  }

  /// 刪除憑證與密碼（保留 uid）。
  Future<void> clearCertificates() async {
    for (final f in [clientCertFile, caFile]) {
      if (await f.exists()) await f.delete();
    }
    await secrets.write(_clientPassKey, null);
    await secrets.write(_caPassKey, null);
  }

  static Future<Uint8List?> _readOrNull(File f) async =>
      await f.exists() ? await f.readAsBytes() : null;
}
