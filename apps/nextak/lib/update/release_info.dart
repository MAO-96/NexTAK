/// GitHub Releases 的版本資訊解析（ADR-024）。
library;

/// 發佈新版的倉庫；App 內更新只從這裡取得 APK。
const updateRepo = 'MAO-96/NexTAK';

/// 最新正式版（不含 draft、prerelease）的 API 位址。
final latestReleaseUri = Uri.https(
  'api.github.com',
  '/repos/$updateRepo/releases/latest',
);

/// 使用者自行下載時的頁面。
const releasesPageUrl = 'https://github.com/$updateRepo/releases/latest';

/// `主.次.修` 版本號。tag 為 `v0.2.0`，App 內為 `0.2.0`；`-` 或 `+` 之後的部分忽略。
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static AppVersion? tryParse(String text) {
    var s = text.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    s = s.split(RegExp(r'[-+]')).first;
    final parts = s.split('.');
    if (parts.length != 3) return null;
    final n = parts.map(int.tryParse).toList();
    if (n.any((x) => x == null || x < 0)) return null;
    return AppVersion(n[0]!, n[1]!, n[2]!);
  }

  /// Android versionCode：主×1,000,000＋次×1,000＋修（CI 依此設定，保證新版一定比較大）。
  int get versionCode => major * 1000000 + minor * 1000 + patch;

  @override
  int compareTo(AppVersion other) => versionCode.compareTo(other.versionCode);

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && other.versionCode == versionCode;

  @override
  int get hashCode => versionCode;

  @override
  String toString() => '$major.$minor.$patch';
}

/// 發佈頁上的一個檔案。
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.url,
    required this.size,
    this.sha256,
  });

  final String name;
  final Uri url;
  final int size;

  /// GitHub 提供的 `sha256:` 摘要（小寫十六進位）；舊的發佈可能沒有。
  final String? sha256;
}

/// 一個正式版發佈。
class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.tag,
    required this.notes,
    required this.assets,
    this.publishedAt,
  });

  final AppVersion version;
  final String tag;

  /// 發佈說明（Markdown 原文）。
  final String notes;
  final List<ReleaseAsset> assets;
  final DateTime? publishedAt;

  /// 解析 GitHub `releases/latest` 回應；tag 不是版本號時回傳 null。
  static ReleaseInfo? fromGitHub(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tag = json['tag_name'];
    if (tag is! String) return null;
    final version = AppVersion.tryParse(tag);
    if (version == null) return null;
    final assets = <ReleaseAsset>[];
    for (final a in (json['assets'] as List? ?? const [])) {
      if (a is! Map) continue;
      final name = a['name'];
      final url = a['browser_download_url'];
      if (name is! String || url is! String) continue;
      final uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https') continue;
      final digest = a['digest'];
      assets.add(
        ReleaseAsset(
          name: name,
          url: uri,
          size: (a['size'] as num?)?.toInt() ?? 0,
          sha256: digest is String && digest.startsWith('sha256:')
              ? digest.substring(7).toLowerCase()
              : null,
        ),
      );
    }
    return ReleaseInfo(
      version: version,
      tag: tag,
      notes: (json['body'] as String?) ?? '',
      assets: assets,
      publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
    );
  }

  /// 依裝置支援的 ABI（偏好順序）挑 APK：`nextak-<版本>-<abi>.apk`，沒有對應時用不分 ABI 的 `nextak-<版本>.apk`。
  ReleaseAsset? apkFor(List<String> abis) {
    final apks = assets.where((a) => a.name.endsWith('.apk')).toList();
    for (final abi in abis) {
      for (final a in apks) {
        if (a.name.endsWith('-$abi.apk')) return a;
      }
    }
    for (final a in apks) {
      if (a.name == 'nextak-$version.apk') return a;
    }
    return null;
  }

  /// 與 APK 同名、副檔名加 `.sha256` 的校驗檔（沒有 GitHub 摘要時使用）。
  ReleaseAsset? checksumFor(ReleaseAsset apk) {
    for (final a in assets) {
      if (a.name == '${apk.name}.sha256') return a;
    }
    return null;
  }
}
