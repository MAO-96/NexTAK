import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'basemap.dart';
import 'geo.dart';
import 'map_data_bridge.dart';

/// App 自己產生的錯誤碼（核心錯誤碼見 core/nextak-mapdata/src/error.rs）。
class MapImportException implements Exception {
  const MapImportException(this.code);

  /// `MAP_VECTOR_PACKAGE_UNSUPPORTED`、`MAP_UNKNOWN_FILE_TYPE`。
  final String code;

  @override
  String toString() => code;
}

/// 底圖清單：內建＋匯入＋離線下載產生。存成 App 資料夾下的 `maps/basemaps.json`，
/// 匯入的檔案複製到 `maps/files/`。
class BasemapStore extends ChangeNotifier {
  BasemapStore({required this.rootDir, required this.mapData});

  /// App 私有資料夾（`getApplicationSupportDirectory()/maps`）。
  final Directory rootDir;
  final MapDataBridge mapData;

  final List<Basemap> _items = [Basemap.openFreeMap];
  String _selectedId = Basemap.openFreeMapId;

  List<Basemap> get items => List.unmodifiable(_items);
  Basemap get selected =>
      _items.firstWhere((b) => b.id == _selectedId, orElse: () => _items.first);

  File get _indexFile => File('${rootDir.path}/basemaps.json');
  Directory get filesDir => Directory('${rootDir.path}/files');

  Future<void> load() async {
    if (!await _indexFile.exists()) return;
    try {
      final j = jsonDecode(await _indexFile.readAsString()) as Map;
      final list = (j['basemaps'] as List? ?? const [])
          .map((e) => Basemap.fromJson((e as Map).cast<String, dynamic>()))
          // 本機檔案已被刪除的項目略過。
          .where((b) => b.filePath == null || File(b.filePath!).existsSync());
      _items
        ..removeWhere((b) => !b.builtIn)
        ..addAll(list);
      _selectedId = j['selected'] as String? ?? Basemap.openFreeMapId;
      notifyListeners();
    } on FormatException {
      // 檔案損壞時保留內建底圖，不讓 App 無法啟動。
    }
  }

  Future<void> _save() async {
    await rootDir.create(recursive: true);
    final tmp = File('${_indexFile.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'selected': _selectedId,
        'basemaps': _items
            .where((b) => !b.builtIn)
            .map((b) => b.toJson())
            .toList(),
      }),
    );
    await tmp.rename(_indexFile.path);
  }

  Future<void> select(String id) async {
    _selectedId = id;
    notifyListeners();
    await _save();
  }

  Basemap? byId(String id) {
    for (final b in _items) {
      if (b.id == id) return b;
    }
    return null;
  }

  Future<void> put(Basemap b) async {
    final i = _items.indexWhere((e) => e.id == b.id);
    if (i >= 0) {
      _items[i] = b;
    } else {
      _items.add(b);
    }
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    final b = byId(id);
    if (b == null || b.builtIn) return;
    _items.removeWhere((e) => e.id == id);
    if (_selectedId == id) _selectedId = Basemap.openFreeMapId;
    notifyListeners();
    await _save();
    if (b.filePath != null) {
      final f = File(b.filePath!);
      if (await f.exists()) await f.delete();
    }
  }

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  /// 匯入一個檔案：ATAK 地圖來源 XML、MBTiles、PMTiles 或 ZIP 地圖包。
  /// 回傳新增的底圖。檔名決定種類；錯誤以 [MapImportException] 或核心錯誤丟出。
  Future<List<Basemap>> importFile(String path, {String? displayName}) async {
    final name = displayName ?? path.split(Platform.pathSeparator).last;
    final lower = name.toLowerCase();
    await filesDir.create(recursive: true);
    final List<Basemap> added;
    if (lower.endsWith('.zip')) {
      final tmp = await Directory(
        '${rootDir.path}/tmp-${DateTime.now().microsecondsSinceEpoch}',
      ).create(recursive: true);
      try {
        final files = await mapData.extractMapPackage(path, tmp.path);
        added = [];
        for (final f in files) {
          added.addAll(await importFile(f.path));
        }
      } finally {
        await tmp.delete(recursive: true);
      }
      return added;
    } else if (lower.endsWith('.xml')) {
      added = [_fromSource(await File(path).readAsString())];
    } else if (lower.endsWith('.mbtiles') || lower.endsWith('.pmtiles')) {
      added = [
        await _fromPackage(path, name, pmtiles: lower.endsWith('.pmtiles')),
      ];
    } else {
      throw const MapImportException('MAP_UNKNOWN_FILE_TYPE');
    }
    for (final b in added) {
      await put(b);
    }
    return added;
  }

  Basemap _fromSource(String xml) {
    final s = mapData.parseAtakMapSource(xml);
    return Basemap(
      id: _newId('src'),
      name: s.name,
      kind: BasemapKind.rasterTiles,
      tileUrls: s.tileUrls,
      tms: s.tms,
      minZoom: s.minZoom,
      maxZoom: s.maxZoom,
      backgroundColor: s.backgroundColor,
      bounds: _bounds(s.bounds),
    );
  }

  Future<Basemap> _fromPackage(
    String path,
    String fileName, {
    required bool pmtiles,
  }) async {
    final info = pmtiles
        ? await mapData.readPmtilesInfo(path)
        : await mapData.readMbtilesInfo(path);
    if (info.format == TileFormat.pbf) {
      // 向量圖資包需要搭配樣式（圖層、字型、圖示），目前只支援點陣（ROADMAP 0.5 後續）。
      throw const MapImportException('MAP_VECTOR_PACKAGE_UNSUPPORTED');
    }
    final id = _newId(pmtiles ? 'pmtiles' : 'mbtiles');
    final ext = pmtiles ? 'pmtiles' : 'mbtiles';
    final target = '${filesDir.path}/$id.$ext';
    await File(path).copy(target);
    final base = fileName.replaceAll(
      RegExp(r'\.(mbtiles|pmtiles)$', caseSensitive: false),
      '',
    );
    return Basemap(
      id: id,
      name: info.name ?? base,
      kind: pmtiles ? BasemapKind.pmtiles : BasemapKind.mbtiles,
      filePath: target,
      minZoom: info.minZoom,
      maxZoom: info.maxZoom,
      attribution: info.attribution,
      bounds: _bounds(info.bounds),
    );
  }

  /// 為點陣圖源的離線下載建立 MBTiles 底圖（進度由 [RasterDownloader] 更新）。
  Future<Basemap> createDownload({
    required Basemap source,
    required String name,
    required GeoBounds bounds,
    required int minZoom,
    required int maxZoom,
    required int totalTiles,
  }) async {
    await filesDir.create(recursive: true);
    final id = _newId('dl');
    final b = Basemap(
      id: id,
      name: name,
      kind: BasemapKind.mbtiles,
      filePath: '${filesDir.path}/$id.mbtiles',
      minZoom: minZoom,
      maxZoom: maxZoom,
      backgroundColor: source.backgroundColor,
      attribution: source.attribution,
      bounds: bounds,
      download: RasterDownload(
        sourceId: source.id,
        bounds: bounds,
        minZoom: minZoom,
        maxZoom: maxZoom,
        totalTiles: totalTiles,
      ),
    );
    await put(b);
    return b;
  }

  static GeoBounds? _bounds(BoundsDto? b) => b == null
      ? null
      : GeoBounds(west: b.west, south: b.south, east: b.east, north: b.north);
}
