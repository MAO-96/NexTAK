import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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
  BasemapStore({
    required this.rootDir,
    required this.mapData,
    http.Client Function()? httpClient,
  }) : httpClient = httpClient ?? http.Client.new;

  /// 網址匯入用（測試可換掉）。
  final http.Client Function() httpClient;

  /// App 私有資料夾（`getApplicationSupportDirectory()/maps`）。
  final Directory rootDir;
  final MapDataBridge mapData;

  final List<Basemap> _items = [...Basemap.builtIns];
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

  /// 寫入排隊進行：同時有多個匯入時，共用的暫存檔不會被交錯寫壞。
  Future<void> _saving = Future.value();

  Future<void> _save() {
    final next = _saving.then((_) => _write());
    _saving = next.catchError((_) {});
    return next;
  }

  Future<void> _write() async {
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

  /// 匯入貼上或掃描到的文字：地圖來源 XML 原文，或指向 XML／圖資包的網址。
  Future<List<Basemap>> importText(String text) async {
    final t = text.trim();
    if (t.startsWith('<')) {
      final b = _fromSource(t);
      await put(b);
      return [b];
    }
    final uri = Uri.tryParse(t);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      return importUrl(uri);
    }
    throw const MapImportException('MAP_UNKNOWN_FILE_TYPE');
  }

  /// 從網址下載並匯入：地圖來源 XML 直接解析，其他（ZIP、MBTiles、PMTiles）存成暫存檔再匯入。
  Future<List<Basemap>> importUrl(Uri uri) async {
    final client = httpClient();
    final tmpDir = await Directory('${rootDir.path}/import-tmp')
        .create(recursive: true);
    final name = uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';
    final tmp = File(
      '${tmpDir.path}/${DateTime.now().microsecondsSinceEpoch}-'
      '${name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}',
    );
    try {
      try {
        final res = await client.send(http.Request('GET', uri));
        if (res.statusCode != 200) {
          throw const MapImportException('MAP_URL_FAILED');
        }
        final sink = tmp.openWrite();
        var size = 0;
        try {
          await for (final chunk in res.stream) {
            size += chunk.length;
            if (size > maxUrlImportBytes) {
              throw const MapImportException('MAP_URL_TOO_LARGE');
            }
            sink.add(chunk);
          }
        } finally {
          await sink.close();
        }
      } on http.ClientException {
        throw const MapImportException('MAP_URL_FAILED');
      } on IOException {
        throw const MapImportException('MAP_URL_FAILED');
      } finally {
        client.close();
      }
      // 下載完成；之後的錯誤（例如圖資包格式不符）照原錯誤碼回報。
      final lower = name.toLowerCase();
      final known = [
        '.zip',
        '.mbtiles',
        '.pmtiles',
        '.xml',
      ].any(lower.endsWith);
      if (known) return await importFile(tmp.path, displayName: name);
      // 沒有副檔名（例如分享連結）：內容是 XML 就當地圖來源。
      final head = await tmp.openRead(0, 64).expand((b) => b).toList();
      if (String.fromCharCodes(head).trimLeft().startsWith('<')) {
        return await importText(await tmp.readAsString());
      }
      throw const MapImportException('MAP_UNKNOWN_FILE_TYPE');
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  /// 網址匯入的大小上限（避免誤下載超大檔）。
  static const maxUrlImportBytes = 2 * 1024 * 1024 * 1024;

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
      sourceXml: xml.trim(),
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
