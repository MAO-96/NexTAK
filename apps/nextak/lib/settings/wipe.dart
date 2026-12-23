import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../tak/tak_settings.dart';

/// App 支援資料夾（getApplicationSupportDirectory）底下各功能的資料夾名稱。
/// main.dart 與清除本機資料都用這份清單，新增功能資料夾時加在這裡。
abstract final class AppDataDirs {
  static const ui = 'ui';
  static const tak = 'tak';
  static const mesh = 'mesh';
  static const markers = 'markers';
  static const exercise = 'exercise';
  static const emergency = 'emergency';
  static const nav = 'nav';
  static const update = 'update';
  static const tracks = 'tracks';
  static const geofences = 'geofences';
  static const casualty = 'casualty';
  static const shapes = 'shapes';

  /// 規劃路線（ROADMAP 1.18）。
  static const routes = 'routes';

  /// 行動後檢討記錄（ROADMAP 1.21）。
  static const aar = 'aar';

  /// 房間入場資料與場地帳號（ROADMAP 2.7）。
  static const room = 'room';

  /// 聊天紀錄與已下載的附件（ROADMAP 2.8）。
  static const chat = 'chat';

  /// 底圖、匯入圖資與離線地圖（MapServices）。
  static const maps = 'maps';

  /// 離線道路資料（導航）。
  static const routing = 'routing';

  /// 通視分析的高程圖磚快取（ROADMAP 1.24）。圖磚範圍透露自己與目標的位置，
  /// 所以清除本機資料時一定刪除（不算可保留的地圖）。
  static const terrain = 'terrain';

  /// 身分、憑證、設定與作戰資料：清除本機資料時一定刪除。
  static const personal = [
    tracks,
    geofences,
    casualty,
    shapes,
    routes,
    aar,
    terrain,
    ui,
    tak,
    mesh,
    markers,
    exercise,
    emergency,
    nav,
    room,
    chat,
    update,
  ];

  /// 地圖類資料：使用者可選擇保留。
  static const mapData = [maps, routing];
}

/// 清除本機資料（ROADMAP 1.6）：手機遺失或交出前，刪除身分、憑證、密碼與作戰資料。
abstract class DataWiper {
  /// 清除後 App 結束；[includeMaps] 為 true 時連離線地圖與道路資料一起刪除。
  Future<void> wipe({required bool includeMaps});
}

/// 平台的整機清除（Android：系統「清除儲存空間」，連同地圖與快取，App 隨即被結束）。
abstract class PlatformWipe {
  /// 成功時 App 會被系統結束；不支援或失敗時回傳 false，改由 Dart 逐一刪除。
  Future<bool> clearAll();
}

class AndroidPlatformWipe implements PlatformWipe {
  const AndroidPlatformWipe();

  static const _channel = MethodChannel('app.nextak/wipe');

  @override
  Future<bool> clearAll() async {
    try {
      return await _channel.invokeMethod<bool>('clearAll') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

PlatformWipe? platformWipe() =>
    !kIsWeb && Platform.isAndroid ? const AndroidPlatformWipe() : null;

class LocalDataWiper implements DataWiper {
  LocalDataWiper({
    required this.supportDir,
    required this.cacheDir,
    required this.secrets,
    this.tempDir,
    this.platform,
    this.beforeWipe,
    this.exitApp = _exit,
  });

  final Directory supportDir;
  final Directory cacheDir;

  /// 暫存資料夾（iOS 的 tmp/，檔案選擇器的複本放在這裡；Android 與快取資料夾相同）。
  final Directory? tempDir;
  final SecretStore secrets;
  final PlatformWipe? platform;

  /// 清除前先中斷 TAK Server 與 Mesh 連線，避免背景再寫回設定。
  final Future<void> Function()? beforeWipe;

  /// 清除後結束 App，記憶體中的資料一起消失，各功能也不會再寫回檔案。
  final void Function() exitApp;

  static void _exit() => exit(0);

  @override
  Future<void> wipe({required bool includeMaps}) async {
    if (beforeWipe case final f?) {
      try {
        await f().timeout(const Duration(seconds: 5));
      } catch (_) {
        // 中斷連線失敗也繼續清除。
      }
    }
    if (includeMaps && platform != null) {
      try {
        // 成功時系統正在清除並結束 App。
        if (await platform!.clearAll()) return;
      } catch (_) {
        // 改由下面逐一刪除。
      }
    }
    try {
      await secrets.clear();
    } catch (_) {
      // 安全儲存出錯也要繼續刪檔案。
    }
    // 刪檔與結束 App 之間不 await：其他功能的計時器或收到的事件不會在中間把檔案寫回去。
    _deleteChildren(supportDir, keepMaps: !includeMaps);
    _deleteChildren(cacheDir);
    if (tempDir case final t?) _deleteChildren(t);
    exitApp();
  }

  static void _deleteChildren(Directory dir, {bool keepMaps = false}) {
    final List<FileSystemEntity> items;
    try {
      if (!dir.existsSync()) return;
      items = dir.listSync(followLinks: false);
    } on FileSystemException {
      return;
    }
    for (final e in items) {
      final name = e.path.split(Platform.pathSeparator).last;
      if (keepMaps && _isMapData(name)) continue;
      try {
        e.deleteSync(recursive: true);
      } on FileSystemException {
        // 個別檔案刪不掉（例如被系統占用）時繼續刪其他的。
      }
    }
  }

  /// 保留地圖時不刪的項目：底圖與道路資料夾，以及地圖引擎的離線資料庫與快取。
  static bool _isMapData(String name) =>
      AppDataDirs.mapData.contains(name) ||
      name.startsWith('mbgl-') ||
      name == '.mapbox' ||
      name == '.maplibre';
}
