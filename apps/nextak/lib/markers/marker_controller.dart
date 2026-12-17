import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../src/rust/api/core.dart';

export '../src/rust/api/core.dart' show MapMarkerDto, MarkerAffiliationDto;

/// 標記屬性 → CoT 類型（刪除時要帶，TAK 用戶端依此找到同一個物件）。
String markerCotType(MarkerAffiliationDto a) => switch (a) {
  MarkerAffiliationDto.friendly => 'a-f-G',
  MarkerAffiliationDto.hostile => 'a-h-G',
  MarkerAffiliationDto.neutral => 'a-n-G',
  MarkerAffiliationDto.unknown => 'a-u-G',
};

/// CoT 類型 → 地圖顏色（#RRGGBB）：友軍藍、敵軍紅、中立綠、不明黃，其他點標記橘色。
String markerColorHex(String cotType) {
  if (cotType.startsWith('a-')) {
    final p = cotType.split('-');
    return switch (p.length > 1 ? p[1] : '') {
      'f' || 'a' => '#2196F3',
      'h' || 's' || 'j' || 'k' => '#F44336',
      'n' => '#4CAF50',
      _ => '#FFEB3B',
    };
  }
  return '#FF9800';
}

/// 把自己的標記送給隊友的管道（TAK Server、Mesh）。
abstract class MarkerSharer {
  /// 目前能送（已連線）。
  bool get canShare;

  /// 連線狀態改變時通知（重新連上後補送所有標記）。
  Listenable get changes;

  void share(MapMarkerDto marker);
  void remove(String uid, String cotType);
}

/// 建立標記時的身分（與 TAK Server、Mesh 共用 uid 與呼號）。
typedef MarkerIdentity = Future<({String uid, String callsign})> Function();

/// 自己放的地圖標記：新增、修改、刪除，存在本機（`markers/markers.json`），並分享給所有已連線的管道；
/// 重新連上時補送。
class MarkerController extends ChangeNotifier {
  MarkerController({
    this.rootDir,
    required this.identity,
    this.sharers = const [],
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  /// 存檔資料夾；null 時不存檔（測試用）。
  final Directory? rootDir;
  final MarkerIdentity identity;
  final List<MarkerSharer> sharers;
  final DateTime Function() _clock;
  final Random _random;

  /// 標記有效期限。重新連線或修改時會以新的時間重送。
  static const lifetime = Duration(days: 7);

  final Map<String, MapMarkerDto> _markers = {};
  final Map<MarkerSharer, bool> _wasUp = {};

  List<MapMarkerDto> get markers => _markers.values.toList(growable: false);

  MapMarkerDto? byUid(String uid) => _markers[uid];

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/markers.json');

  Future<void> init() async {
    final f = _file;
    if (f != null && await f.exists()) {
      try {
        final list = jsonDecode(await f.readAsString()) as List<dynamic>;
        for (final j in list.cast<Map<String, dynamic>>()) {
          final m = _fromJson(j);
          if (m != null) _markers[m.uid] = m;
        }
      } on FormatException {
        // 檔案損壞時從空白開始，不讓 App 無法啟動。
      }
    }
    for (final s in sharers) {
      _wasUp[s] = s.canShare;
      s.changes.addListener(() => _onSharerChanged(s));
    }
    notifyListeners();
  }

  void _onSharerChanged(MarkerSharer s) {
    final up = s.canShare;
    final was = _wasUp[s] ?? false;
    _wasUp[s] = up;
    if (up && !was) {
      final now = _now();
      for (final m in _markers.values) {
        s.share(_refreshed(m, now));
      }
    }
  }

  int _now() => _clock().toUtc().millisecondsSinceEpoch;

  MapMarkerDto _refreshed(MapMarkerDto m, int now) =>
      _copy(m, timestampMs: now, staleMs: now + lifetime.inMilliseconds);

  String _newUid() {
    final hex = List.generate(
      8,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join().toUpperCase();
    return 'NEXTAK-MRK-$hex';
  }

  /// 新增標記並分享。
  Future<MapMarkerDto> add({
    required String name,
    required MarkerAffiliationDto affiliation,
    required double lat,
    required double lon,
    String remarks = '',
  }) async {
    final me = await identity();
    final now = _now();
    final m = MapMarkerDto(
      uid: _newUid(),
      name: name,
      affiliation: affiliation,
      lat: lat,
      lon: lon,
      remarks: remarks,
      creatorUid: me.uid,
      creatorCallsign: me.callsign,
      timestampMs: now,
      staleMs: now + lifetime.inMilliseconds,
    );
    _markers[m.uid] = m;
    await _changed();
    _share(m);
    return m;
  }

  /// 修改名稱、屬性、備註或位置（同一個 uid，對方原地更新）。
  Future<void> update(
    String uid, {
    String? name,
    MarkerAffiliationDto? affiliation,
    String? remarks,
    double? lat,
    double? lon,
  }) async {
    final old = _markers[uid];
    if (old == null) return;
    final now = _now();
    // 屬性改變時 CoT 類型跟著變：先請對方刪掉舊的，避免同 uid 不同類型殘留。
    if (affiliation != null && affiliation != old.affiliation) {
      _remove(old);
    }
    final m = _copy(
      old,
      name: name,
      affiliation: affiliation,
      remarks: remarks,
      lat: lat,
      lon: lon,
      timestampMs: now,
      staleMs: now + lifetime.inMilliseconds,
    );
    _markers[uid] = m;
    await _changed();
    _share(m);
  }

  /// 刪除標記，並請所有已連線的隊友移除。
  Future<void> delete(String uid) async {
    final m = _markers.remove(uid);
    if (m == null) return;
    await _changed();
    _remove(m);
  }

  void _share(MapMarkerDto m) {
    for (final s in sharers.where((s) => s.canShare)) {
      s.share(m);
    }
  }

  void _remove(MapMarkerDto m) {
    for (final s in sharers.where((s) => s.canShare)) {
      s.remove(m.uid, markerCotType(m.affiliation));
    }
  }

  Future<void> _changed() async {
    notifyListeners();
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
      jsonEncode([for (final m in _markers.values) _toJson(m)]),
    );
    await tmp.rename(f.path);
  }

  static MapMarkerDto _copy(
    MapMarkerDto m, {
    String? name,
    MarkerAffiliationDto? affiliation,
    String? remarks,
    double? lat,
    double? lon,
    int? timestampMs,
    int? staleMs,
  }) => MapMarkerDto(
    uid: m.uid,
    name: name ?? m.name,
    affiliation: affiliation ?? m.affiliation,
    lat: lat ?? m.lat,
    lon: lon ?? m.lon,
    remarks: remarks ?? m.remarks,
    creatorUid: m.creatorUid,
    creatorCallsign: m.creatorCallsign,
    timestampMs: timestampMs ?? m.timestampMs,
    staleMs: staleMs ?? m.staleMs,
  );

  static Map<String, Object> _toJson(MapMarkerDto m) => {
    'uid': m.uid,
    'name': m.name,
    'affiliation': m.affiliation.name,
    'lat': m.lat,
    'lon': m.lon,
    'remarks': m.remarks,
    'creatorUid': m.creatorUid,
    'creatorCallsign': m.creatorCallsign,
    'timestampMs': m.timestampMs,
    'staleMs': m.staleMs,
  };

  static MapMarkerDto? _fromJson(Map<String, dynamic> j) {
    final uid = j['uid'];
    final lat = j['lat'];
    final lon = j['lon'];
    if (uid is! String || lat is! num || lon is! num) return null;
    return MapMarkerDto(
      uid: uid,
      name: j['name'] as String? ?? '',
      affiliation: MarkerAffiliationDto.values.firstWhere(
        (a) => a.name == j['affiliation'],
        orElse: () => MarkerAffiliationDto.unknown,
      ),
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      remarks: j['remarks'] as String? ?? '',
      creatorUid: j['creatorUid'] as String? ?? '',
      creatorCallsign: j['creatorCallsign'] as String? ?? '',
      timestampMs: j['timestampMs'] as int? ?? 0,
      staleMs: j['staleMs'] as int? ?? 0,
    );
  }
}
