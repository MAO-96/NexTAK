import 'dart:convert';
import 'dart:io';

/// 上次連線的電台（App 啟動時自動重連）。
class MeshSavedRadio {
  const MeshSavedRadio({
    required this.id,
    required this.name,
    required this.autoConnect,
  });

  final String id;
  final String name;

  /// 使用者沒有手動中斷時，App 啟動後自動重連。
  final bool autoConnect;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'autoConnect': autoConnect,
  };

  static MeshSavedRadio? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    if (id is! String || id.isEmpty) return null;
    return MeshSavedRadio(
      id: id,
      name: j['name'] is String ? j['name'] as String : id,
      autoConnect: j['autoConnect'] == true,
    );
  }
}

/// Mesh 設定存在 App 私有資料夾（`ApplicationSupport/mesh/radio.json`）。
/// 頻道金鑰只存在電台上，App 不另外保存。
class MeshSettingsStore {
  MeshSettingsStore({required this.rootDir});

  final Directory rootDir;

  File get _file => File('${rootDir.path}/radio.json');

  Future<MeshSavedRadio?> load() async {
    try {
      return MeshSavedRadio.fromJson(jsonDecode(await _file.readAsString()));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(MeshSavedRadio r) async {
    await rootDir.create(recursive: true);
    await _file.writeAsString(jsonEncode(r.toJson()));
  }

  File get _prefsFile => File('${rootDir.path}/prefs.json');

  /// 使用者選的位置廣播間隔（秒）；沒設定時為 null。
  Future<int?> loadReportSeconds() async {
    try {
      final j = jsonDecode(await _prefsFile.readAsString());
      final v = j is Map ? j['reportSeconds'] : null;
      return v is int && v > 0 ? v : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveReportSeconds(int seconds) async {
    await rootDir.create(recursive: true);
    await _prefsFile.writeAsString(jsonEncode({'reportSeconds': seconds}));
  }
}
