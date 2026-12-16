import 'dart:io';

import 'package:flutter/services.dart';

/// 目前安裝的 App。
class InstalledApp {
  const InstalledApp({
    required this.versionName,
    required this.versionCode,
    required this.abis,
  });

  final String versionName;
  final int versionCode;

  /// 裝置支援的 ABI，依偏好排序（例如 `arm64-v8a`、`armeabi-v7a`）。
  final List<String> abis;
}

/// 安裝結果（對應 UpdateInstaller.kt 的結果碼）。
enum InstallResult {
  /// 已開啟系統安裝畫面。
  started,

  /// 已開啟系統設定，請使用者允許 NexTAK 安裝 App，回來後再按一次。
  needsPermission,
  hashMismatch,
  notApk,
  wrongPackage,
  notNewer,
  signatureMismatch,
  installFailed,
}

/// 平台安裝端。只有 Android 支援 App 內更新（iOS、Windows 見 PLATFORM-GAPS IOS-15、WIN-14）。
abstract class UpdatePlatform {
  Future<InstalledApp?> installed();

  /// 驗證後交給系統安裝。[path] 必須在 App 快取資料夾的 `updates/` 內。
  Future<InstallResult> install(String path, String sha256);
}

/// 依平台取得安裝端；不支援的平台回傳 null。
UpdatePlatform? platformUpdater() =>
    Platform.isAndroid ? const AndroidUpdatePlatform() : null;

/// Android：MethodChannel `app.nextak/updater`（MainActivity.kt、UpdateInstaller.kt）。
class AndroidUpdatePlatform implements UpdatePlatform {
  const AndroidUpdatePlatform();

  static const _channel = MethodChannel('app.nextak/updater');

  @override
  Future<InstalledApp?> installed() async {
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('info');
      if (m == null) return null;
      return InstalledApp(
        versionName: m['versionName'] as String? ?? '',
        versionCode: (m['versionCode'] as num?)?.toInt() ?? 0,
        abis: [...?(m['abis'] as List?)?.whereType<String>()],
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<InstallResult> install(String path, String sha256) async {
    try {
      final r = await _channel.invokeMethod<String>('install', {
        'path': path,
        'sha256': sha256,
      });
      return InstallResult.values.firstWhere(
        (v) => v.name == r,
        orElse: () => InstallResult.installFailed,
      );
    } on PlatformException {
      return InstallResult.installFailed;
    } on MissingPluginException {
      return InstallResult.installFailed;
    }
  }
}
