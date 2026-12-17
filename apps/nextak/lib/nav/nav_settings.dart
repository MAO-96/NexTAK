import 'dart:convert';
import 'dart:io';

import 'route_bridge.dart';

/// 算路來源偏好。
enum RoutingSource {
  /// 有離線道路資料就用離線，沒有時用線上服務。
  auto,

  /// 只用離線道路資料（不連網）。
  offlineOnly,
}

/// 導航與分享設定（存在 App 私有資料夾的 `nav/settings.json`）。
class NavSettings {
  const NavSettings({
    this.mode = TravelModeDto.drive,
    this.arriveRadiusM = 50,
    this.autoRemoveOnArrival = true,
    this.shareWithTeam = true,
    this.voice = true,
    this.source = RoutingSource.auto,
    this.onlineDriveUrl = defaultOnlineDriveUrl,
    this.onlineWalkUrl = defaultOnlineWalkUrl,
    this.pointer = false,
  });

  /// 公益線上路線服務（FOSSGIS，OSRM 相容；條款：每秒最多 1 次、標示來源）。可改成自架的 OSRM。
  static const defaultOnlineDriveUrl =
      'https://routing.openstreetmap.de/routed-car/';
  static const defaultOnlineWalkUrl =
      'https://routing.openstreetmap.de/routed-foot/';

  /// 抵達距離可選值（公尺）。
  static const arriveRadiusChoices = [20, 50, 100, 200];

  final TravelModeDto mode;
  final int arriveRadiusM;

  /// 抵達（或手動結束導航）後，自動從隊友地圖撤除路線。
  final bool autoRemoveOnArrival;

  /// 導航時把路線與進度分享給隊友（TAK Server 與 Mesh）。
  final bool shareWithTeam;
  final bool voice;
  final RoutingSource source;
  final String onlineDriveUrl;
  final String onlineWalkUrl;

  /// 導航中在螢幕角落顯示指向下一個轉彎的方向箭頭（步行看方位用）。
  final bool pointer;

  NavSettings copyWith({
    TravelModeDto? mode,
    int? arriveRadiusM,
    bool? autoRemoveOnArrival,
    bool? shareWithTeam,
    bool? voice,
    RoutingSource? source,
    String? onlineDriveUrl,
    String? onlineWalkUrl,
    bool? pointer,
  }) => NavSettings(
    mode: mode ?? this.mode,
    arriveRadiusM: arriveRadiusM ?? this.arriveRadiusM,
    autoRemoveOnArrival: autoRemoveOnArrival ?? this.autoRemoveOnArrival,
    shareWithTeam: shareWithTeam ?? this.shareWithTeam,
    voice: voice ?? this.voice,
    source: source ?? this.source,
    onlineDriveUrl: onlineDriveUrl ?? this.onlineDriveUrl,
    onlineWalkUrl: onlineWalkUrl ?? this.onlineWalkUrl,
    pointer: pointer ?? this.pointer,
  );

  Map<String, Object> toJson() => {
    'mode': mode.name,
    'arriveRadiusM': arriveRadiusM,
    'autoRemoveOnArrival': autoRemoveOnArrival,
    'shareWithTeam': shareWithTeam,
    'voice': voice,
    'source': source.name,
    'onlineDriveUrl': onlineDriveUrl,
    'onlineWalkUrl': onlineWalkUrl,
    'pointer': pointer,
  };

  factory NavSettings.fromJson(Map<String, dynamic> j) {
    const d = NavSettings();
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    return NavSettings(
      mode: pick(TravelModeDto.values, j['mode'], d.mode),
      arriveRadiusM: (j['arriveRadiusM'] as num?)?.toInt() ?? d.arriveRadiusM,
      autoRemoveOnArrival:
          j['autoRemoveOnArrival'] as bool? ?? d.autoRemoveOnArrival,
      shareWithTeam: j['shareWithTeam'] as bool? ?? d.shareWithTeam,
      voice: j['voice'] as bool? ?? d.voice,
      source: pick(RoutingSource.values, j['source'], d.source),
      onlineDriveUrl: j['onlineDriveUrl'] as String? ?? d.onlineDriveUrl,
      onlineWalkUrl: j['onlineWalkUrl'] as String? ?? d.onlineWalkUrl,
      pointer: j['pointer'] as bool? ?? d.pointer,
    );
  }
}

/// 設定檔讀寫。
class NavSettingsStore {
  NavSettingsStore({required this.rootDir});

  final Directory rootDir;

  File get _file => File('${rootDir.path}/settings.json');

  Future<NavSettings> load() async {
    try {
      final f = _file;
      if (!await f.exists()) return const NavSettings();
      return NavSettings.fromJson(
        jsonDecode(await f.readAsString()) as Map<String, dynamic>,
      );
    } on FormatException {
      return const NavSettings();
    } on FileSystemException {
      return const NavSettings();
    }
  }

  Future<void> save(NavSettings s) async {
    await rootDir.create(recursive: true);
    await _file.writeAsString(jsonEncode(s.toJson()));
  }
}
