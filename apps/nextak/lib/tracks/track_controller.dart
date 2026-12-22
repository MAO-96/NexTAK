import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// 軌跡上的一點。
@immutable
class TrackPoint {
  const TrackPoint(this.lat, this.lon, this.atMs);

  final double lat;
  final double lon;

  /// UTC 毫秒。
  final int atMs;

  Map<String, Object> toJson() => {'a': lat, 'o': lon, 't': atMs};

  static TrackPoint? fromJson(Object? j) {
    if (j is! Map) return null;
    final a = j['a'], o = j['o'], t = j['t'];
    if (a is! num || o is! num || t is! int) return null;
    return TrackPoint(a.toDouble(), o.toDouble(), t);
  }
}

/// 一個單位（自己或隊友）的移動軌跡。
class Track {
  Track(this.uid, this.callsign);

  final String uid;
  String callsign;
  final List<TrackPoint> points = [];

  /// 總長度（公尺）。
  double get lengthM {
    var d = 0.0;
    for (var i = 1; i < points.length; i++) {
      d += distanceM(points[i - 1], points[i]);
    }
    return d;
  }
}

/// 兩點距離（公尺，球面近似）。
double distanceM(TrackPoint a, TrackPoint b) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLon = rad(b.lon - a.lon);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) *
          math.cos(rad(b.lat)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

/// 移動軌跡（ROADMAP 1.7）：記錄自己與隊友走過的路線，畫在地圖上，可匯出 GPX。
///
/// 自己的軌跡存檔（重開 App 仍在）；隊友的軌跡只在記憶體。設定存於
/// `<ApplicationSupport>/tracks/prefs.json`，自己的軌跡存於 `tracks/self.json`。
class TrackController extends ChangeNotifier {
  TrackController({this.rootDir, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Directory? rootDir;
  final DateTime Function() _clock;

  /// 自己的軌跡 id。
  static const selfId = '__self';

  /// 可選的保留時間。
  static const retentionChoices = [
    Duration(minutes: 30),
    Duration(hours: 2),
    Duration(hours: 12),
    Duration(hours: 24),
  ];
  static const defaultRetention = Duration(hours: 2);

  /// 距離上一點不到這段距離就不記錄（過濾原地 GPS 飄移）。
  static const minDistanceM = 10.0;

  /// 每條軌跡最多點數（超過丟掉最舊的）。
  static const maxPoints = 20000;

  final Map<String, Track> _tracks = {};
  Duration _retention = defaultRetention;
  bool _visible = true;
  Timer? _saveTimer;
  bool _selfDirty = false;

  Duration get retention => _retention;

  /// 是否在地圖上顯示軌跡。
  bool get visible => _visible;

  List<Track> get tracks =>
      _tracks.values.where((t) => t.points.length >= 2).toList(growable: false);

  Track? byUid(String uid) => _tracks[uid];

  int get _now => _clock().toUtc().millisecondsSinceEpoch;

  File? _file(String name) =>
      rootDir == null ? null : File('${rootDir!.path}/$name');

  Future<void> init() async {
    try {
      final prefs = _file('prefs.json');
      if (prefs != null && await prefs.exists()) {
        final j = jsonDecode(await prefs.readAsString());
        if (j is Map) {
          final s = j['retentionMinutes'];
          if (s is int) {
            final d = Duration(minutes: s);
            if (retentionChoices.contains(d)) _retention = d;
          }
          if (j['visible'] is bool) _visible = j['visible'] as bool;
        }
      }
      final self = _file('self.json');
      if (self != null && await self.exists()) {
        final j = jsonDecode(await self.readAsString());
        if (j is Map && j['points'] is List) {
          final t = Track(selfId, '');
          for (final p in j['points'] as List) {
            final tp = TrackPoint.fromJson(p);
            if (tp != null) t.points.add(tp);
          }
          _tracks[selfId] = t;
          _prune();
        }
      }
    } catch (_) {
      // 檔案損壞或讀不到時從空的開始，不影響 App 啟動。
    }
    notifyListeners();
  }

  /// 自己的新位置。
  void addOwn(double lat, double lon) {
    if (_add(selfId, '', lat, lon, _now)) {
      _selfDirty = true;
      _scheduleSave();
      notifyListeners();
    }
  }

  /// 隊友的位置（TAK Server 或 Mesh 收到），[receivedMs] 為本機收到時間。
  /// 一次傳入所有隊友，有新點時只通知一次。同一次收到的位置不會重複記錄。
  void observeAll(
    Iterable<
      ({String uid, String callsign, double lat, double lon, int receivedMs})
    >
    units,
  ) {
    var changed = false;
    for (final u in units) {
      changed |= _add(u.uid, u.callsign, u.lat, u.lon, u.receivedMs);
    }
    if (changed) notifyListeners();
  }

  bool _add(String uid, String callsign, double lat, double lon, int atMs) {
    if (!lat.isFinite || !lon.isFinite || (lat == 0 && lon == 0)) return false;
    // 超過保留時間的位置（例如很久沒回報的隊友）不再記錄。
    if (atMs < _now - _retention.inMilliseconds) return false;
    final existing = _tracks[uid];
    if (existing != null && existing.points.isNotEmpty) {
      final last = existing.points.last;
      if (atMs <= last.atMs && uid != selfId) return false;
    }
    final t = existing ?? (_tracks[uid] = Track(uid, callsign));
    if (callsign.isNotEmpty) t.callsign = callsign;
    final p = TrackPoint(lat, lon, atMs);
    if (t.points.isNotEmpty && distanceM(t.points.last, p) < minDistanceM) {
      return false;
    }
    t.points.add(p);
    if (t.points.length > maxPoints) {
      t.points.removeRange(0, t.points.length - maxPoints);
    }
    _prune();
    return true;
  }

  /// 定期呼叫：丟掉超過保留時間的點，有變動時通知畫面。
  void tick() {
    final before = _tracks.values.fold<int>(0, (n, t) => n + t.points.length);
    _prune();
    final after = _tracks.values.fold<int>(0, (n, t) => n + t.points.length);
    if (after != before) {
      if (_tracks[selfId] != null) {
        _selfDirty = true;
        _scheduleSave();
      }
      notifyListeners();
    }
  }

  /// 丟掉超過保留時間的點；整條空了就移除。
  void _prune() {
    final cutoff = _now - _retention.inMilliseconds;
    _tracks.removeWhere((uid, t) {
      t.points.removeWhere((p) => p.atMs < cutoff);
      return t.points.isEmpty && uid != selfId;
    });
  }

  Future<void> setRetention(Duration d) async {
    if (!retentionChoices.contains(d) || d == _retention) return;
    _retention = d;
    _prune();
    _selfDirty = true;
    notifyListeners();
    await _savePrefs();
    await _saveSelf();
  }

  Future<void> setVisible(bool v) async {
    if (v == _visible) return;
    _visible = v;
    notifyListeners();
    await _savePrefs();
  }

  /// 清除所有隊友的軌跡，保留自己的（換到房間的另一個陣營）。
  void clearTeam() {
    _tracks.removeWhere((uid, _) => uid != selfId);
    notifyListeners();
  }

  /// 清除一條軌跡（自己的軌跡也刪檔）。
  Future<void> clear(String uid) async {
    final t = _tracks[uid];
    if (t == null) return;
    t.points.clear();
    if (uid != selfId) _tracks.remove(uid);
    notifyListeners();
    if (uid == selfId) {
      _selfDirty = true;
      await _saveSelf();
    }
  }

  void _scheduleSave() {
    // 走路時每幾秒一點，不必每點寫檔。
    _saveTimer ??= Timer(const Duration(seconds: 30), () {
      _saveTimer = null;
      unawaited(_saveSelf().catchError((_) {}));
    });
  }

  Future<void> _savePrefs() async {
    final f = _file('prefs.json');
    if (f == null) return;
    await f.parent.create(recursive: true);
    await f.writeAsString(
      jsonEncode({
        'retentionMinutes': _retention.inMinutes,
        'visible': _visible,
      }),
    );
  }

  /// 寫檔排隊進行，避免同時寫同一個暫存檔。
  Future<void> _saving = Future.value();

  Future<void> _saveSelf() {
    final next = _saving.then((_) => _writeSelf());
    _saving = next.catchError((_) {});
    return next;
  }

  Future<void> _writeSelf() async {
    if (!_selfDirty) return;
    final f = _file('self.json');
    if (f == null) {
      _selfDirty = false;
      return;
    }
    _selfDirty = false;
    try {
      await f.parent.create(recursive: true);
      final pts = _tracks[selfId]?.points ?? const <TrackPoint>[];
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(
        jsonEncode({
          'points': [for (final p in pts) p.toJson()],
        }),
      );
      await tmp.rename(f.path);
    } on FileSystemException {
      // 下次再試。
      _selfDirty = true;
    }
  }

  /// App 進背景或關閉前寫檔。
  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _saveSelf();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }
}

/// 把軌跡寫成 GPX 1.1。
String trackToGpx(Track t, {required String name}) {
  String esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<gpx version="1.1" creator="NexTAK" '
      'xmlns="http://www.topografix.com/GPX/1/1">',
    )
    ..writeln('  <trk>')
    ..writeln('    <name>${esc(name)}</name>')
    ..writeln('    <trkseg>');
  for (final p in t.points) {
    final time = DateTime.fromMillisecondsSinceEpoch(
      p.atMs,
      isUtc: true,
    ).toIso8601String();
    b.writeln(
      '      <trkpt lat="${p.lat.toStringAsFixed(7)}" '
      'lon="${p.lon.toStringAsFixed(7)}"><time>$time</time></trkpt>',
    );
  }
  b
    ..writeln('    </trkseg>')
    ..writeln('  </trk>')
    ..writeln('</gpx>');
  return b.toString();
}
