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

  /// 標記的照片（ROADMAP 1.13）：uid → 本機檔案路徑。
  final Map<String, String> _photos = {};

  /// 標記照片的本機路徑；沒有照片為 null。
  String? photoPath(String uid) => _photos[uid];

  Directory? get _photoDir =>
      rootDir == null ? null : Directory('${rootDir!.path}/photos');

  /// 照片索引（uid → 檔名）。檔名是隨機的，不受 uid 字元與長度影響，
  /// 每次更換都是新檔名（畫面不會沿用舊圖的快取）。
  File? get _photoIndex =>
      rootDir == null ? null : File('${rootDir!.path}/photos.json');

  Future<void> _photoSave = Future.value();

  static String _ext(String path) {
    final name = path.split(RegExp(r'[/\\]')).last;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) ? ext : 'jpg';
  }

  String _randomName() => List.generate(
    12,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  /// 設定（或更換）標記的照片：複製 `source` 到 App 資料夾。只存在本機，不分享。
  /// 複製失敗時丟出 [FileSystemException]，原本的照片不變。
  Future<void> setPhoto(String uid, String source) async {
    if (!_markers.containsKey(uid)) return;
    final dir = _photoDir;
    if (dir == null) {
      _photos[uid] = source;
      notifyListeners();
      return;
    }
    await dir.create(recursive: true);
    final dest = '${dir.path}/${_randomName()}.${_ext(source)}';
    await File(source).copy(dest);
    final old = _photos[uid];
    _photos[uid] = dest;
    notifyListeners();
    await _savePhotoIndex();
    if (old != null) await _deleteFile(old);
  }

  /// 移除標記的照片。
  Future<void> removePhoto(String uid) async {
    final old = _photos.remove(uid);
    if (old == null) return;
    notifyListeners();
    if (_photoDir == null) return;
    await _savePhotoIndex();
    await _deleteFile(old);
  }

  static Future<void> _deleteFile(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // 已不存在。
    }
  }

  Future<void> _savePhotoIndex() {
    final f = _photoIndex;
    if (f == null) return Future.value();
    // 依序寫入，避免同時更換照片時舊內容蓋掉新內容。
    return _photoSave = _photoSave.then((_) async {
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(
        jsonEncode({
          for (final e in _photos.entries) e.key: e.value.split('/').last,
        }),
      );
      await tmp.rename(f.path);
    });
  }

  /// 讀取照片索引；標記與索引都正常讀到時，刪掉沒有對應標記的照片。
  Future<void> _loadPhotos({required bool markersOk}) async {
    final dir = _photoDir;
    final index = _photoIndex;
    if (dir == null || index == null) return;
    var indexOk = true;
    var dropped = false;
    if (await index.exists()) {
      try {
        final map =
            jsonDecode(await index.readAsString()) as Map<String, dynamic>;
        for (final e in map.entries) {
          final name = e.value;
          if (name is String &&
              !name.contains('/') &&
              !name.contains('\\') &&
              _markers.containsKey(e.key)) {
            _photos[e.key] = '${dir.path}/$name';
          } else {
            dropped = true;
          }
        }
      } on FormatException {
        indexOk = false;
      } on TypeError {
        indexOk = false;
      }
    }
    // 標記或索引檔損壞時不清理，以免誤刪照片。
    if (!markersOk || !indexOk || !await dir.exists()) return;
    final keep = {for (final p in _photos.values) p.split('/').last};
    await for (final f in dir.list()) {
      if (f is File && !keep.contains(f.uri.pathSegments.last)) {
        await _deleteFile(f.path);
      }
    }
    if (dropped) await _savePhotoIndex();
  }

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/markers.json');

  Future<void> init() async {
    final f = _file;
    var markersOk = true;
    if (f != null && await f.exists()) {
      try {
        final list = jsonDecode(await f.readAsString()) as List<dynamic>;
        for (final j in list.cast<Map<String, dynamic>>()) {
          final m = _fromJson(j);
          if (m != null) _markers[m.uid] = m;
        }
      } on FormatException {
        // 檔案損壞時從空白開始，不讓 App 無法啟動。
        markersOk = false;
      }
    }
    await _loadPhotos(markersOk: markersOk);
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
    if (up && !was) unawaited(_resendOwn(s));
  }

  /// 沒有建立者資訊的匯入標記用的建立者 uid。
  static const importedCreator = 'NEXTAK-IMPORTED';

  /// 是否為自己建立的標記。別人建立、從資料包匯入的標記只存在本機：
  /// 不補送、修改不分享、刪除不要求隊友移除。
  Future<bool> _isOwn(MapMarkerDto m) async =>
      m.creatorUid.isEmpty || m.creatorUid == (await identity()).uid;

  /// 重新連上時補送自己建立的標記（從資料包匯入的別人標記不自動送出）。
  Future<void> _resendOwn(MarkerSharer s) async {
    final now = _now();
    for (final m in _markers.values.toList()) {
      if (await _isOwn(m)) s.share(_refreshed(m, now));
    }
  }

  /// 匯入資料包裡的標記（ROADMAP 1.12）：存在本機、顯示在地圖上，不自動送給隊友；
  /// 同一個 uid 已存在時以較新的為準。回傳新增或更新的數量。
  Future<int> importMarkers(
    List<MapMarkerDto> list, {
    Map<String, String> photos = const {},
  }) async {
    var n = 0;
    for (final raw in list) {
      // 沒有建立者的標記也標成「匯入」，以免被當成自己的而轉送給隊友。
      final m = raw.creatorUid.isEmpty
          ? _copy(raw, creatorUid: importedCreator)
          : raw;
      final old = _markers[m.uid];
      if (old != null && old.timestampMs >= m.timestampMs) continue;
      _markers[m.uid] = m;
      n++;
      final photo = photos[m.uid];
      if (photo != null) {
        try {
          await setPhoto(m.uid, photo);
        } on FileSystemException {
          // 照片複製失敗只略過照片，標記照常匯入。
        }
      }
    }
    if (n > 0) await _changed();
    return n;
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
    final own = await _isOwn(old);
    final now = _now();
    // 屬性改變時 CoT 類型跟著變：先請對方刪掉舊的，避免同 uid 不同類型殘留。
    if (own && affiliation != null && affiliation != old.affiliation) {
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
    if (own) _share(m);
  }

  /// 刪除標記，並請所有已連線的隊友移除。
  Future<void> delete(String uid) async {
    final m = _markers.remove(uid);
    if (m == null) return;
    await removePhoto(uid);
    await _changed();
    // 別人建立、從資料包匯入的標記只在本機刪除，不要求隊友移除。
    if (await _isOwn(m)) _remove(m);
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
    String? creatorUid,
  }) => MapMarkerDto(
    uid: m.uid,
    name: name ?? m.name,
    affiliation: affiliation ?? m.affiliation,
    lat: lat ?? m.lat,
    lon: lon ?? m.lon,
    remarks: remarks ?? m.remarks,
    creatorUid: creatorUid ?? m.creatorUid,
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
