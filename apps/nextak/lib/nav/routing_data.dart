import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../map/geo.dart';
import '../map/offline/raster_downloader.dart' show nextakUserAgent;
import 'route_bridge.dart';

/// 一個離線道路資料區域（手機內的 `.nxrg` 檔）。
class RoutingArea {
  const RoutingArea({
    required this.id,
    required this.name,
    required this.bounds,
    required this.file,
    required this.createdMs,
    this.sizeBytes = 0,
    this.nodes = 0,
    this.sourceName = '',
  });

  final String id;
  final String name;
  final GeoBounds bounds;

  /// 檔名（在道路資料資料夾內）。
  final String file;
  final int createdMs;
  final int sizeBytes;
  final int nodes;

  /// 資料來源區域名稱（例如 Taiwan），或匯入的檔名。
  final String sourceName;

  bool covers(double lat, double lon) =>
      lat >= bounds.south &&
      lat <= bounds.north &&
      lon >= bounds.west &&
      lon <= bounds.east;

  double get _area =>
      (bounds.east - bounds.west) * (bounds.north - bounds.south);

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'bounds': bounds.toJson(),
    'file': file,
    'createdMs': createdMs,
    'sizeBytes': sizeBytes,
    'nodes': nodes,
    'sourceName': sourceName,
  };

  factory RoutingArea.fromJson(Map<String, dynamic> j) => RoutingArea(
    id: j['id'] as String,
    name: j['name'] as String,
    bounds: GeoBounds.fromJson(j['bounds'] as Map<String, dynamic>),
    file: j['file'] as String,
    createdMs: (j['createdMs'] as num).toInt(),
    sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
    nodes: (j['nodes'] as num?)?.toInt() ?? 0,
    sourceName: j['sourceName'] as String? ?? '',
  );
}

/// 下載與建置的階段。
enum RoutingJobPhase { regionIndex, download, ways, nodes, build }

/// 進行中的下載與建置。
class RoutingJob {
  const RoutingJob({
    required this.name,
    required this.phase,
    this.fraction,
    this.receivedBytes = 0,
    this.totalBytes,
    this.sourceName = '',
  });

  final String name;
  final RoutingJobPhase phase;

  /// 0..1；不知道總量時為 null。
  final double? fraction;
  final int receivedBytes;
  final int? totalBytes;
  final String sourceName;
}

/// 離線道路資料：下載 OpenStreetMap PBF（依範圍自動挑最小的下載區域）、裁切成選定範圍、
/// 建成離線道路圖；也可匯入手邊的 `.osm.pbf` 檔（完全離線部署）。
///
/// PBF 下載站的使用原則：使用者自己按下才下載、不自動重試、建置完成後刪除原始檔。
class RoutingDataController extends ChangeNotifier {
  RoutingDataController({
    required this.rootDir,
    required this.bridge,
    http.Client? client,
    this.indexUrl = defaultIndexUrl,
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _clock = clock ?? DateTime.now;

  /// PBF 下載站的區域索引（GeoJSON，含每個區域的邊界與 PBF 網址）。
  static const defaultIndexUrl = 'https://download.geofabrik.de/index-v1.json';

  /// 區域索引快取天數。
  static const indexMaxAge = Duration(days: 30);

  final Directory rootDir;
  final RouteBridge bridge;
  final String indexUrl;
  final http.Client _client;
  final DateTime Function() _clock;

  List<RoutingArea> _areas = [];
  RoutingJob? _job;
  String? _errorCode;
  bool _cancel = false;

  List<RoutingArea> get areas => List.unmodifiable(_areas);
  RoutingJob? get job => _job;
  bool get busy => _job != null;

  /// 最近一次失敗的錯誤碼（`ROUTE_*`）；成功或重新開始時清除。
  String? get errorCode => _errorCode;

  File get _listFile => File('${rootDir.path}/areas.json');
  File get _indexFile => File('${rootDir.path}/region-index.json');

  String pathOf(RoutingArea a) => '${rootDir.path}/${a.file}';

  Future<void> init() async {
    try {
      if (await _listFile.exists()) {
        final list = jsonDecode(await _listFile.readAsString()) as List;
        _areas = [
          for (final j in list) RoutingArea.fromJson(j as Map<String, dynamic>),
        ];
        // 檔案已不存在的區域（例如被系統清除）從清單移除。
        _areas.removeWhere((a) => !File(pathOf(a)).existsSync());
      }
    } on FormatException {
      _areas = [];
    }
    notifyListeners();
  }

  Future<void> _saveList() async {
    await rootDir.create(recursive: true);
    await _listFile.writeAsString(
      jsonEncode([for (final a in _areas) a.toJson()]),
    );
  }

  /// 涵蓋兩點的離線區域（小的優先）；沒有時為 null。
  RoutingArea? areaFor(double lat1, double lon1, double lat2, double lon2) {
    final c =
        _areas
            .where((a) => a.covers(lat1, lon1) && a.covers(lat2, lon2))
            .toList()
          ..sort((a, b) => a._area.compareTo(b._area));
    return c.firstOrNull;
  }

  BoundsDto _dto(GeoBounds b) =>
      BoundsDto(west: b.west, south: b.south, east: b.east, north: b.north);

  /// 範圍可下載時回傳 null，否則回傳錯誤碼。
  String? check(GeoBounds b) => bridge.checkBounds(_dto(b));

  void cancel() {
    _cancel = true;
    bridge.cancelImport();
  }

  void _set(RoutingJob j) {
    _job = j;
    notifyListeners();
  }

  void _checkCancel() {
    if (_cancel) throw const _RoutingFailure('ROUTE_CANCELLED');
  }

  /// 下載 `bounds` 範圍的道路資料並建成離線區域。失敗時 [errorCode] 有值並回傳 null。
  Future<RoutingArea?> download(String name, GeoBounds bounds) async {
    if (busy) return null;
    _errorCode = check(bounds);
    if (_errorCode != null) {
      notifyListeners();
      return null;
    }
    _cancel = false;
    final tmp = Directory('${rootDir.path}/tmp');
    try {
      _set(RoutingJob(name: name, phase: RoutingJobPhase.regionIndex));
      final index = await _regionIndex();
      _checkCancel();
      final regions = await bridge.regionsCovering(index.path, _dto(bounds));
      if (regions.isEmpty) throw const _RoutingFailure('ROUTE_NO_REGION');
      final region = regions.first;
      await tmp.create(recursive: true);
      final pbf = File('${tmp.path}/${region.id.replaceAll('/', '_')}.osm.pbf');
      await _downloadFile(region.pbfUrl, pbf, name, region.name);
      _checkCancel();
      return await _build(name, bounds, pbf.path, region.name);
    } on _RoutingFailure catch (f) {
      _errorCode = f.code;
      return null;
    } catch (e) {
      _errorCode = routeErrorCode(e) ?? 'ROUTE_DOWNLOAD_FAILED';
      return null;
    } finally {
      // 原始 PBF 很大，建好就刪。
      if (await tmp.exists()) {
        try {
          await tmp.delete(recursive: true);
        } on FileSystemException {
          // 忽略
        }
      }
      _job = null;
      notifyListeners();
    }
  }

  /// 匯入手邊的 `.osm.pbf` 檔（例如從資料包或隨身碟），裁切成 `bounds`。
  Future<RoutingArea?> importFile(
    String name,
    GeoBounds bounds,
    String pbfPath,
  ) async {
    if (busy) return null;
    _errorCode = check(bounds);
    if (_errorCode != null) {
      notifyListeners();
      return null;
    }
    _cancel = false;
    try {
      return await _build(
        name,
        bounds,
        pbfPath,
        pbfPath.split(Platform.pathSeparator).last,
      );
    } catch (e) {
      _errorCode = routeErrorCode(e) ?? 'ROUTE_PBF_INVALID';
      return null;
    } finally {
      _job = null;
      notifyListeners();
    }
  }

  Future<RoutingArea> _build(
    String name,
    GeoBounds bounds,
    String pbfPath,
    String sourceName,
  ) async {
    await rootDir.create(recursive: true);
    final id = 'r${_clock().millisecondsSinceEpoch}';
    final file = '$id.nxrg';
    final out = '${rootDir.path}/$file';
    RouteGraphInfoDto? info;
    _set(
      RoutingJob(
        name: name,
        phase: RoutingJobPhase.ways,
        fraction: 0,
        sourceName: sourceName,
      ),
    );
    await for (final e in bridge.importPbf(pbfPath, _dto(bounds), out)) {
      if (e.done) {
        info = e.info;
        break;
      }
      _set(
        RoutingJob(
          name: name,
          phase: switch (e.stage) {
            1 => RoutingJobPhase.ways,
            2 => RoutingJobPhase.nodes,
            _ => RoutingJobPhase.build,
          },
          fraction: e.fraction,
          sourceName: sourceName,
        ),
      );
    }
    if (info == null) throw const _RoutingFailure('ROUTE_CANCELLED');
    final size = await File(out).length();
    final area = RoutingArea(
      id: id,
      name: name,
      bounds: bounds,
      file: file,
      createdMs: _clock().millisecondsSinceEpoch,
      sizeBytes: size,
      nodes: info.nodes,
      sourceName: sourceName,
    );
    _areas = [..._areas, area];
    await _saveList();
    _errorCode = null;
    return area;
  }

  Future<File> _regionIndex() async {
    final f = _indexFile;
    if (await f.exists()) {
      final age = _clock().difference(await f.lastModified());
      if (age < indexMaxAge) return f;
    }
    await rootDir.create(recursive: true);
    final r = await _client.get(
      Uri.parse(indexUrl),
      headers: {'User-Agent': nextakUserAgent},
    );
    if (r.statusCode != 200) {
      if (await f.exists()) return f;
      throw const _RoutingFailure('ROUTE_DOWNLOAD_FAILED');
    }
    await f.writeAsBytes(r.bodyBytes);
    return f;
  }

  Future<void> _downloadFile(
    String url,
    File dest,
    String name,
    String sourceName,
  ) async {
    final req = http.Request('GET', Uri.parse(url))
      ..headers['User-Agent'] = nextakUserAgent;
    final res = await _client.send(req);
    if (res.statusCode != 200) {
      throw const _RoutingFailure('ROUTE_DOWNLOAD_FAILED');
    }
    final total = res.contentLength;
    var received = 0;
    var lastNotify = 0;
    final sink = dest.openWrite();
    try {
      await for (final chunk in res.stream) {
        if (_cancel) throw const _RoutingFailure('ROUTE_CANCELLED');
        sink.add(chunk);
        received += chunk.length;
        if (received - lastNotify > 512 * 1024) {
          lastNotify = received;
          _set(
            RoutingJob(
              name: name,
              phase: RoutingJobPhase.download,
              fraction: total == null || total == 0 ? null : received / total,
              receivedBytes: received,
              totalBytes: total,
              sourceName: sourceName,
            ),
          );
        }
      }
    } finally {
      await sink.close();
    }
    if (total != null && received != total) {
      throw const _RoutingFailure('ROUTE_DOWNLOAD_FAILED');
    }
  }

  Future<void> delete(RoutingArea a) async {
    bridge.releaseGraph(pathOf(a));
    final f = File(pathOf(a));
    if (await f.exists()) await f.delete();
    _areas = _areas.where((x) => x.id != a.id).toList();
    await _saveList();
    notifyListeners();
  }
}

class _RoutingFailure implements Exception {
  const _RoutingFailure(this.code);
  final String code;
}
