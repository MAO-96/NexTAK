import 'dart:convert';
import 'dart:io';

/// 聊天紀錄存檔：每個來源一個 JSON 檔（TAK Server 為 `tak.json`，房間以自己在該陣營的
/// uid 命名）。附件解密後的內容存 `media/`。
///
/// 內容小而且必須在處理下一則收到的訊息之前就緒，所以同步讀寫。
class ChatArchive {
  ChatArchive(this.dir);

  final Directory dir;

  static const takScope = 'tak';
  static final _safe = RegExp(r'^[A-Za-z0-9_-]{1,100}$');

  Directory get media => Directory('${dir.path}/media');

  File? _file(String scope) =>
      _safe.hasMatch(scope) ? File('${dir.path}/$scope.json') : null;

  Map<String, dynamic>? load(String scope) {
    try {
      final j = jsonDecode(_file(scope)?.readAsStringSync() ?? '');
      return j is Map<String, dynamic> ? j : null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  void save(String scope, Map<String, Object?> j) {
    final f = _file(scope);
    if (f == null) return;
    try {
      dir.createSync(recursive: true);
      File('${f.path}.tmp')
        ..writeAsStringSync(jsonEncode(j))
        ..renameSync(f.path);
    } on FileSystemException {
      // 空間不足等：聊天照常，只是重開 App 後看不到。
    }
  }

  void delete(String scope) {
    try {
      _file(scope)?.deleteSync();
    } on FileSystemException {
      // 本來就沒有。
    }
  }

  /// 刪除所有房間的聊天與附件，保留 TAK Server 的紀錄。
  void deleteRooms() {
    try {
      for (final e in dir.listSync()) {
        if (e.path.split(Platform.pathSeparator).last != '$takScope.json') {
          e.deleteSync(recursive: true);
        }
      }
    } on FileSystemException {
      // 還沒有任何紀錄。
    }
  }
}
