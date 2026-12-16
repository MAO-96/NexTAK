import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../map/offline/raster_downloader.dart' show nextakUserAgent;
import 'release_info.dart';
import 'update_platform.dart';

enum UpdatePhase {
  /// 尚未檢查，或不支援。
  idle,
  checking,

  /// 已是最新版。
  upToDate,

  /// 有新版，尚未下載。
  available,
  downloading,

  /// 已下載，等待安裝（或使用者剛從系統設定回來）。
  downloaded,

  /// 已開啟系統安裝畫面。
  installing,
  error,
}

/// 錯誤碼；介面文字在 ARB（`updErr*`）。
enum UpdateError {
  /// 連不到 GitHub（離線時很常見，自動檢查時不提示）。
  network,

  /// 還沒有正式版發佈。
  noRelease,

  /// 最新版沒有這台裝置可用的 APK。
  noCompatibleBuild,

  /// 最新版沒有提供校驗值，不安裝。
  noChecksum,
  download,
  hashMismatch,
  notApk,
  wrongPackage,
  notNewer,

  /// 目前安裝的 App 不是用正式發佈金鑰簽的（例如從 Actions 下載的測試版），要手動解除安裝一次。
  signatureMismatch,
  installFailed,
}

/// App 內更新：查詢 GitHub Releases、下載 APK、交給 Android 驗證與安裝（ADR-024）。
class UpdateController extends ChangeNotifier {
  UpdateController({
    required this.platform,
    required Directory settingsDir,
    required Directory cacheDir,
    http.Client? client,
    DateTime Function()? now,
  }) : _settingsFile = File('${settingsDir.path}/settings.json'),
       _downloadDir = Directory('${cacheDir.path}/updates'),
       _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  /// null 表示此平台不支援 App 內更新。
  final UpdatePlatform? platform;
  final File _settingsFile;
  final Directory _downloadDir;
  final http.Client _client;
  final DateTime Function() _now;

  InstalledApp? _installed;
  bool _autoCheck = true;
  UpdatePhase _phase = UpdatePhase.idle;
  UpdateError? _error;
  ReleaseInfo? _latest;
  ReleaseAsset? _apk;
  String? _sha256;
  File? _file;
  int _received = 0;
  DateTime? _lastChecked;
  bool _needsPermission = false;
  bool _disposed = false;

  bool get supported => platform != null && _installed != null;
  InstalledApp? get installed => _installed;
  AppVersion? get currentVersion =>
      AppVersion.tryParse(_installed?.versionName ?? '');
  bool get autoCheck => _autoCheck;
  UpdatePhase get phase => _phase;
  UpdateError? get error => _error;
  ReleaseInfo? get latest => _latest;
  DateTime? get lastChecked => _lastChecked;

  /// 上次按安裝時被導到系統設定（允許安裝 App），回來後要再按一次。
  bool get needsPermission => _needsPermission;

  /// 下載進度 0–1；大小未知時為 null。
  double? get progress {
    final total = _apk?.size ?? 0;
    if (_phase != UpdatePhase.downloading || total <= 0) return null;
    return (_received / total).clamp(0.0, 1.0);
  }

  /// 有新版可下載或安裝。
  bool get hasUpdate =>
      _phase == UpdatePhase.available ||
      _phase == UpdatePhase.downloading ||
      _phase == UpdatePhase.downloaded ||
      _phase == UpdatePhase.installing;

  Future<void> init() async {
    _installed = await platform?.installed();
    try {
      final m = jsonDecode(await _settingsFile.readAsString());
      if (m is Map && m['autoCheck'] is bool) _autoCheck = m['autoCheck'];
    } on Object {
      // 沒有設定檔：用預設值。
    }
    // 上次的下載檔留著也沒用（版本可能已裝好），每次啟動清掉。
    try {
      if (await _downloadDir.exists()) {
        await _downloadDir.delete(recursive: true);
      }
    } on FileSystemException {
      // 清不掉不影響功能。
    }
    _notify();
  }

  Future<void> setAutoCheck(bool value) async {
    _autoCheck = value;
    _notify();
    await _settingsFile.parent.create(recursive: true);
    await _settingsFile.writeAsString(jsonEncode({'autoCheck': value}));
  }

  /// App 啟動時呼叫：設定允許時檢查一次；失敗不打擾使用者（回傳 false）。回傳 true 表示有新版。
  Future<bool> checkOnLaunch() async {
    if (!supported || !_autoCheck) return false;
    await check();
    return _phase == UpdatePhase.available;
  }

  /// 查詢最新正式版。
  Future<void> check() async {
    if (!supported) return;
    if (_phase == UpdatePhase.checking || _phase == UpdatePhase.downloading) {
      return;
    }
    _set(UpdatePhase.checking);
    final http.Response r;
    try {
      r = await _client
          .get(
            latestReleaseUri,
            headers: {
              'Accept': 'application/vnd.github+json',
              'User-Agent': nextakUserAgent,
            },
          )
          .timeout(const Duration(seconds: 20));
    } on Object {
      return _fail(UpdateError.network);
    }
    _lastChecked = _now();
    if (r.statusCode == 404) return _fail(UpdateError.noRelease);
    if (r.statusCode != 200) return _fail(UpdateError.network);
    final ReleaseInfo? release;
    try {
      final body = jsonDecode(utf8.decode(r.bodyBytes));
      release = body is Map<String, dynamic>
          ? ReleaseInfo.fromGitHub(body)
          : null;
    } on FormatException {
      return _fail(UpdateError.network);
    }
    if (release == null) return _fail(UpdateError.noRelease);
    _latest = release;
    final current = currentVersion;
    if (current != null && !(release.version > current)) {
      _apk = null;
      return _set(UpdatePhase.upToDate);
    }
    final apk = release.apkFor(_installed!.abis);
    if (apk == null) {
      return _fail(UpdateError.noCompatibleBuild, keepRelease: true);
    }
    _apk = apk;
    _sha256 = null;
    _file = null;
    _set(UpdatePhase.available);
  }

  /// 下載新版 APK 並取得校驗值；完成後自動開始安裝。
  Future<void> downloadAndInstall() async {
    final release = _latest;
    final apk = _apk;
    if (release == null || apk == null) return;
    if (_phase == UpdatePhase.downloading) return;
    if (_file != null && _sha256 != null) return install();

    _received = 0;
    _set(UpdatePhase.downloading);
    final sha = apk.sha256 ?? await _fetchChecksum(release, apk);
    if (sha == null) return _fail(UpdateError.noChecksum, keepRelease: true);

    final file = File('${_downloadDir.path}/${apk.name}');
    final part = File('${file.path}.part');
    try {
      await _downloadDir.create(recursive: true);
      final req = http.Request('GET', apk.url)
        ..headers['User-Agent'] = nextakUserAgent;
      final res = await _client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        return _fail(UpdateError.download, keepRelease: true);
      }
      final sink = part.openWrite();
      try {
        await for (final chunk in res.stream.timeout(
          const Duration(seconds: 60),
        )) {
          sink.add(chunk);
          _received += chunk.length;
          _notify();
        }
      } finally {
        await sink.close();
      }
      if (apk.size > 0 && _received != apk.size) {
        await part.delete();
        return _fail(UpdateError.download, keepRelease: true);
      }
      await part.rename(file.path);
    } on Object {
      try {
        if (await part.exists()) await part.delete();
      } on FileSystemException {
        // 下次下載會覆蓋。
      }
      return _fail(UpdateError.download, keepRelease: true);
    }
    _file = file;
    _sha256 = sha;
    _set(UpdatePhase.downloaded);
    await install();
  }

  /// 把已下載的 APK 交給 Android：驗證校驗值、套件名稱、版本與簽章後開啟系統安裝畫面。
  Future<void> install() async {
    final file = _file;
    final sha = _sha256;
    final p = platform;
    if (file == null || sha == null || p == null) return;
    _needsPermission = false;
    final result = await p.install(file.path, sha);
    switch (result) {
      case InstallResult.started:
        _set(UpdatePhase.installing);
      case InstallResult.needsPermission:
        _needsPermission = true;
        _set(UpdatePhase.downloaded);
      case InstallResult.hashMismatch:
        _discardDownload();
        _fail(UpdateError.hashMismatch, keepRelease: true);
      case InstallResult.notApk:
        _discardDownload();
        _fail(UpdateError.notApk, keepRelease: true);
      case InstallResult.wrongPackage:
        _discardDownload();
        _fail(UpdateError.wrongPackage, keepRelease: true);
      case InstallResult.notNewer:
        _fail(UpdateError.notNewer, keepRelease: true);
      case InstallResult.signatureMismatch:
        _fail(UpdateError.signatureMismatch, keepRelease: true);
      case InstallResult.installFailed:
        _fail(UpdateError.installFailed, keepRelease: true);
    }
  }

  Future<String?> _fetchChecksum(ReleaseInfo release, ReleaseAsset apk) async {
    final asset = release.checksumFor(apk);
    if (asset == null) return null;
    try {
      final r = await _client
          .get(asset.url, headers: {'User-Agent': nextakUserAgent})
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return null;
      // sha256sum 格式：「<64 位十六進位>  <檔名>」。
      final hex = r.body.trim().split(RegExp(r'\s+')).first.toLowerCase();
      return RegExp(r'^[0-9a-f]{64}$').hasMatch(hex) ? hex : null;
    } on Object {
      return null;
    }
  }

  void _discardDownload() {
    final f = _file;
    _file = null;
    _sha256 = null;
    if (f != null) unawaited(f.delete().then((_) {}, onError: (_) {}));
  }

  void _fail(UpdateError e, {bool keepRelease = false}) {
    _error = e;
    if (!keepRelease) {
      _latest = null;
      _apk = null;
    }
    _phase = UpdatePhase.error;
    _notify();
  }

  void _set(UpdatePhase p) {
    _phase = p;
    if (p != UpdatePhase.error) _error = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _client.close();
    super.dispose();
  }
}
