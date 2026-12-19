import 'dart:convert';

import 'geo.dart';

/// 底圖種類。
enum BasemapKind {
  /// 線上 MapLibre 樣式網址（OpenFreeMap 等）。離線下載交給 MapLibre 離線區域。
  styleUrl,

  /// 線上點陣圖磚 URL 樣板（ATAK 地圖來源 XML 匯入）。離線下載由 NexTAK 寫成 MBTiles。
  rasterTiles,

  /// 本機 MBTiles（匯入或離線下載產生）。
  mbtiles,

  /// 本機 PMTiles。
  pmtiles,
}

/// 離線下載政策。
enum OfflinePolicy {
  /// 可下載，NexTAK 只限制單次上限。
  allowed,

  /// OpenFreeMap：每次最多 3,000 張圖磚、50 MB、4 條連線（openfreemap.org/tos）。
  openFreeMapLimited,

  /// 來源條款禁止離線（tile.openstreetmap.org、Google，AGENTS.md §4）。
  forbidden,

  /// 已是本機檔案，不需要下載。
  localFile,
}

/// 一個底圖。只描述圖源，不含 MapLibre 型別；樣式 JSON 由 [styleString] 產生。
class Basemap {
  const Basemap({
    required this.id,
    required this.name,
    required this.kind,
    this.styleUrl,
    this.tileUrls = const [],
    this.tms = false,
    this.minZoom = 0,
    this.maxZoom = 22,
    this.vector = false,
    this.filePath,
    this.backgroundColor,
    this.attribution,
    this.bounds,
    this.builtIn = false,
    this.download,
    this.sourceXml,
  });

  final String id;
  final String name;
  final BasemapKind kind;
  final String? styleUrl;
  final List<String> tileUrls;
  final bool tms;
  final int minZoom;
  final int maxZoom;

  /// 是否為向量圖磚（目前只有樣式網址底圖會是向量）。
  final bool vector;
  final String? filePath;
  final String? backgroundColor;
  final String? attribution;
  final GeoBounds? bounds;
  final bool builtIn;

  /// 由 NexTAK 離線下載產生的 MBTiles 才有。
  final RasterDownload? download;

  /// 由地圖來源 XML 匯入時保留原文，可原樣分享給隊友（QR code、複製）。
  final String? sourceXml;

  static const openFreeMapId = 'openfreemap-liberty';

  /// 內建預設底圖：OpenFreeMap Liberty（OSM 資料，免金鑰）。
  static const openFreeMap = Basemap(
    id: openFreeMapId,
    name: 'OpenFreeMap Liberty',
    kind: BasemapKind.styleUrl,
    styleUrl: 'https://tiles.openfreemap.org/styles/liberty',
    maxZoom: 14,
    vector: true,
    attribution: '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors',
    builtIn: true,
  );

  /// 內建深色底圖：OpenFreeMap Dark（同一份 OSM 向量圖磚與條款），
  /// 低亮度、配色收斂，夜間與戰術介面搭配用（ROADMAP 0.16）。沒有 3D 建物。
  static const openFreeMapDark = Basemap(
    id: 'openfreemap-dark',
    name: 'OpenFreeMap Dark',
    kind: BasemapKind.styleUrl,
    styleUrl: 'https://tiles.openfreemap.org/styles/dark',
    maxZoom: 14,
    vector: true,
    attribution: '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors',
    builtIn: true,
  );

  /// 所有內建底圖（第一個是預設）。
  static const builtIns = [openFreeMap, openFreeMapDark];

  OfflinePolicy get offlinePolicy {
    switch (kind) {
      case BasemapKind.mbtiles:
      case BasemapKind.pmtiles:
        return OfflinePolicy.localFile;
      case BasemapKind.styleUrl:
        final host = Uri.tryParse(styleUrl ?? '')?.host ?? '';
        if (host.endsWith('openfreemap.org')) {
          return OfflinePolicy.openFreeMapLimited;
        }
        return _forbiddenHost(host)
            ? OfflinePolicy.forbidden
            : OfflinePolicy.allowed;
      case BasemapKind.rasterTiles:
        final forbidden = tileUrls.any(
          (u) => _forbiddenHost(Uri.tryParse(u)?.host ?? ''),
        );
        return forbidden ? OfflinePolicy.forbidden : OfflinePolicy.allowed;
    }
  }

  /// 官方政策禁止批次下載的圖源（AGENTS.md §4）。
  static bool _forbiddenHost(String host) {
    final h = host.toLowerCase();
    return h == 'tile.openstreetmap.org' ||
        h.endsWith('.tile.openstreetmap.org') ||
        h == 'google.com' ||
        h.endsWith('.google.com') ||
        h.endsWith('.googleapis.com') ||
        h.endsWith('.gstatic.com');
  }

  /// MapLibre 可接受的樣式字串：網址或樣式 JSON。
  String styleString() {
    if (kind == BasemapKind.styleUrl) return styleUrl!;
    final Map<String, Object?> source;
    switch (kind) {
      case BasemapKind.rasterTiles:
        source = {
          'type': 'raster',
          'tiles': tileUrls,
          'tileSize': 256,
          'minzoom': minZoom,
          'maxzoom': maxZoom,
          if (tms) 'scheme': 'tms',
          if (bounds != null)
            'bounds': [
              bounds!.west,
              bounds!.south,
              bounds!.east,
              bounds!.north,
            ],
          if (attribution != null) 'attribution': attribution,
        };
      case BasemapKind.mbtiles:
        // MapLibre Native 的 mbtiles:// 協定讀取 TileJSON 中繼資料。
        source = {
          'type': 'raster',
          'url': 'mbtiles://$filePath',
          'tileSize': 256,
        };
      case BasemapKind.pmtiles:
        source = {
          'type': 'raster',
          'url': 'pmtiles://file://$filePath',
          'tileSize': 256,
        };
      case BasemapKind.styleUrl:
        throw StateError('unreachable');
    }
    return jsonEncode({
      'version': 8,
      'name': name,
      'sources': {'basemap': source},
      'layers': [
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': backgroundColor ?? '#1B1B1B'},
        },
        {'id': 'basemap', 'type': 'raster', 'source': 'basemap'},
      ],
    });
  }

  Basemap copyWith({String? name, RasterDownload? download}) => Basemap(
    id: id,
    name: name ?? this.name,
    kind: kind,
    styleUrl: styleUrl,
    tileUrls: tileUrls,
    tms: tms,
    minZoom: minZoom,
    maxZoom: maxZoom,
    vector: vector,
    filePath: filePath,
    backgroundColor: backgroundColor,
    attribution: attribution,
    bounds: bounds,
    builtIn: builtIn,
    download: download ?? this.download,
    sourceXml: sourceXml,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'styleUrl': styleUrl,
    'tileUrls': tileUrls,
    'tms': tms,
    'minZoom': minZoom,
    'maxZoom': maxZoom,
    'vector': vector,
    'filePath': filePath,
    'backgroundColor': backgroundColor,
    'attribution': attribution,
    'bounds': bounds?.toJson(),
    'download': download?.toJson(),
    'sourceXml': ?sourceXml,
  };

  factory Basemap.fromJson(Map<String, dynamic> j) => Basemap(
    id: j['id'] as String,
    name: j['name'] as String,
    kind: BasemapKind.values.byName(j['kind'] as String),
    styleUrl: j['styleUrl'] as String?,
    tileUrls: (j['tileUrls'] as List? ?? const []).cast<String>(),
    tms: j['tms'] as bool? ?? false,
    minZoom: j['minZoom'] as int? ?? 0,
    maxZoom: j['maxZoom'] as int? ?? 22,
    vector: j['vector'] as bool? ?? false,
    filePath: j['filePath'] as String?,
    backgroundColor: j['backgroundColor'] as String?,
    attribution: j['attribution'] as String?,
    bounds: j['bounds'] == null
        ? null
        : GeoBounds.fromJson((j['bounds'] as Map).cast<String, dynamic>()),
    download: j['download'] == null
        ? null
        : RasterDownload.fromJson(
            (j['download'] as Map).cast<String, dynamic>(),
          ),
    sourceXml: j['sourceXml'] as String?,
  );
}

enum DownloadState { downloading, paused, complete, failed }

/// 點陣圖源離線下載的設定與進度（存成 MBTiles 底圖的一部分，重開 App 可續傳）。
class RasterDownload {
  const RasterDownload({
    required this.sourceId,
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
    required this.totalTiles,
    this.doneTiles = 0,
    this.bytes = 0,
    this.failedTiles = 0,
    this.state = DownloadState.paused,
  });

  final String sourceId;
  final GeoBounds bounds;
  final int minZoom;
  final int maxZoom;
  final int totalTiles;
  final int doneTiles;
  final int bytes;
  final int failedTiles;
  final DownloadState state;

  RasterDownload copyWith({
    int? doneTiles,
    int? bytes,
    int? failedTiles,
    DownloadState? state,
  }) => RasterDownload(
    sourceId: sourceId,
    bounds: bounds,
    minZoom: minZoom,
    maxZoom: maxZoom,
    totalTiles: totalTiles,
    doneTiles: doneTiles ?? this.doneTiles,
    bytes: bytes ?? this.bytes,
    failedTiles: failedTiles ?? this.failedTiles,
    state: state ?? this.state,
  );

  Map<String, Object?> toJson() => {
    'sourceId': sourceId,
    'bounds': bounds.toJson(),
    'minZoom': minZoom,
    'maxZoom': maxZoom,
    'totalTiles': totalTiles,
    'doneTiles': doneTiles,
    'bytes': bytes,
    'failedTiles': failedTiles,
    'state': state.name,
  };

  factory RasterDownload.fromJson(Map<String, dynamic> j) => RasterDownload(
    sourceId: j['sourceId'] as String,
    bounds: GeoBounds.fromJson((j['bounds'] as Map).cast<String, dynamic>()),
    minZoom: j['minZoom'] as int,
    maxZoom: j['maxZoom'] as int,
    totalTiles: j['totalTiles'] as int,
    doneTiles: j['doneTiles'] as int? ?? 0,
    bytes: j['bytes'] as int? ?? 0,
    failedTiles: j['failedTiles'] as int? ?? 0,
    state: DownloadState.values.byName(j['state'] as String? ?? 'paused'),
  );
}
