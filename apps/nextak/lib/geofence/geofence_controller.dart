import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../map/measure.dart' show distanceMeters;

/// 圍籬觸發條件。
enum FenceTrigger { enter, exit, both }

/// 監看誰。
enum FenceMonitor {
  /// 只有自己。
  self,

  /// 所有隊友（TAK Server、Mesh 收到的人員）與自己。
  everyone,
}

/// 一個電子圍籬：圓形（中心＋半徑）或多邊形（至少 3 點）。
@immutable
class Geofence {
  const Geofence({
    required this.id,
    required this.name,
    required this.points,
    this.radiusM,
    this.trigger = FenceTrigger.both,
    this.monitor = FenceMonitor.self,
    this.notifyTeam = false,
    this.enabled = true,
  });

  final String id;
  final String name;

  /// 圓形：只有中心一點；多邊形：依序的頂點（緯度, 經度）。
  final List<(double, double)> points;

  /// 圓形半徑（公尺）；多邊形為 null。
  final double? radiusM;
  final FenceTrigger trigger;
  final FenceMonitor monitor;

  /// 觸發時送圍籬警報給隊友（ATAK 相容）。
  final bool notifyTeam;
  final bool enabled;

  bool get isCircle => radiusM != null;

  bool contains(double lat, double lon) {
    if (radiusM case final r?) {
      final c = points.first;
      return distanceMeters(c.$1, c.$2, lat, lon) <= r;
    }
    // 射線法（小範圍把經緯度當平面座標）。
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final (yi, xi) = points[i];
      final (yj, xj) = points[j];
      if ((yi > lat) != (yj > lat) &&
          lon < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
    }
    return inside;
  }

  /// 地圖上畫的外框（圓形以 48 邊近似）。
  List<(double, double)> outline() {
    if (radiusM case final r?) {
      final (lat, lon) = points.first;
      const n = 48;
      const mPerDegLat = 111320.0;
      final mPerDegLon = mPerDegLat * _cosDeg(lat);
      return [
        for (var i = 0; i <= n; i++)
          (
            lat + r * _cosDeg(360 * i / n) / mPerDegLat,
            lon + r * _sinDeg(360 * i / n) / mPerDegLon,
          ),
      ];
    }
    return [...points, points.first];
  }

  Geofence copyWith({
    String? name,
    FenceTrigger? trigger,
    FenceMonitor? monitor,
    bool? notifyTeam,
    bool? enabled,
  }) => Geofence(
    id: id,
    name: name ?? this.name,
    points: points,
    radiusM: radiusM,
    trigger: trigger ?? this.trigger,
    monitor: monitor ?? this.monitor,
    notifyTeam: notifyTeam ?? this.notifyTeam,
    enabled: enabled ?? this.enabled,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'points': [
      for (final p in points) [p.$1, p.$2],
    ],
    'radiusM': radiusM,
    'trigger': trigger.name,
    'monitor': monitor.name,
    'notifyTeam': notifyTeam,
    'enabled': enabled,
  };

  static Geofence? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], name = j['name'], pts = j['points'];
    if (id is! String || name is! String || pts is! List) return null;
    final points = <(double, double)>[];
    for (final p in pts) {
      if (p is List && p.length == 2 && p[0] is num && p[1] is num) {
        points.add(((p[0] as num).toDouble(), (p[1] as num).toDouble()));
      }
    }
    final r = j['radiusM'];
    if (points.isEmpty || (r == null && points.length < 3)) return null;
    T pick<T extends Enum>(List<T> values, Object? v, T fallback) =>
        values.where((e) => e.name == v).firstOrNull ?? fallback;
    return Geofence(
      id: id,
      name: name,
      points: points,
      radiusM: r is num ? r.toDouble() : null,
      trigger: pick(FenceTrigger.values, j['trigger'], FenceTrigger.both),
      monitor: pick(FenceMonitor.values, j['monitor'], FenceMonitor.self),
      notifyTeam: j['notifyTeam'] == true,
      enabled: j['enabled'] != false,
    );
  }
}

double _cosDeg(double d) => math.cos(d * math.pi / 180);
double _sinDeg(double d) => math.sin(d * math.pi / 180);

/// 頂點是否構成有面積的多邊形（至少 3 個不同點、面積大於約 10 平方公尺）。
bool isValidPolygon(List<(double, double)> pts) {
  if (pts.length < 3) return false;
  final lat0 = pts.first.$1;
  const m = 111320.0;
  final k = m * _cosDeg(lat0);
  var area = 0.0;
  for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    final (yi, xi) = pts[i];
    final (yj, xj) = pts[j];
    area += (xj * k) * (yi * m) - (xi * k) * (yj * m);
  }
  return area.abs() / 2 > 10;
}

/// 一次圍籬觸發。
@immutable
class FenceEvent {
  const FenceEvent({
    required this.fence,
    required this.uid,
    required this.name,
    required this.entered,
    required this.lat,
    required this.lon,
  });

  final Geofence fence;
  final String uid;
  final String name;

  /// true 為進入，false 為離開。
  final bool entered;
  final double lat;
  final double lon;
}

/// 要檢查的一個單位（自己或隊友）的位置。
typedef FenceSubject = ({String uid, String name, double lat, double lon});

/// 電子圍籬與警報（ROADMAP 1.11）：圍籬存於 `<ApplicationSupport>/geofences/geofences.json`。
///
/// 每次位置更新呼叫 [evaluate]；第一次看到某人時只記下在內或在外，之後狀態改變且
/// 符合圍籬的觸發條件才產生事件。
class GeofenceController extends ChangeNotifier {
  GeofenceController({this.rootDir, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Directory? rootDir;
  final DateTime Function() _clock;

  /// 每次觸發時呼叫，例如背景系統通知（ROADMAP 1.17）。
  void Function(FenceEvent e)? onEvent;

  /// 自己的 uid（evaluate 的自己位置）。
  static const selfUid = '__self';

  final List<Geofence> _fences = [];

  /// 新狀態要持續這麼久才算數（GPS 在邊界附近跳動時不會一直提醒）。
  static const confirmAfter = Duration(seconds: 10);

  /// 圍籬 id → 單位 uid → 目前認定的在內／在外，與開始看到相反狀態的時間。
  final Map<String, Map<String, ({bool inside, DateTime? flipSince})>> _state =
      {};

  List<Geofence> get fences => List.unmodifiable(_fences);

  Geofence? byId(String id) => _fences.where((f) => f.id == id).firstOrNull;

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/geofences.json');

  Future<void> init() async {
    final f = _file;
    if (f == null) return;
    try {
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString());
      if (j is Map && j['fences'] is List) {
        for (final x in j['fences'] as List) {
          final g = Geofence.fromJson(x);
          if (g != null) _fences.add(g);
        }
      }
    } catch (_) {
      // 檔案損壞時從空的開始，不影響 App 啟動。
    }
    notifyListeners();
  }

  String newId() => 'gf-${_clock().microsecondsSinceEpoch}';

  Future<void> put(Geofence g) async {
    final i = _fences.indexWhere((f) => f.id == g.id);
    if (i >= 0) {
      _fences[i] = g;
    } else {
      _fences.add(g);
    }
    // 形狀或監看對象可能改了：重新從目前狀態開始，不因編輯而觸發。
    _state.remove(g.id);
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    _fences.removeWhere((f) => f.id == id);
    _state.remove(id);
    notifyListeners();
    await _save();
  }

  /// 檢查位置，回傳這次觸發的事件。
  List<FenceEvent> evaluate(Iterable<FenceSubject> subjects) {
    final events = <FenceEvent>[];
    final list = subjects.toList();
    final now = _clock();
    for (final f in _fences) {
      if (!f.enabled) continue;
      final state = _state.putIfAbsent(f.id, () => {});
      for (final s in list) {
        if (f.monitor == FenceMonitor.self && s.uid != selfUid) continue;
        final inside = f.contains(s.lat, s.lon);
        final was = state[s.uid];
        if (was == null) {
          state[s.uid] = (inside: inside, flipSince: null);
          continue;
        }
        if (was.inside == inside) {
          if (was.flipSince != null) {
            state[s.uid] = (inside: inside, flipSince: null);
          }
          continue;
        }
        final since = was.flipSince ?? now;
        if (now.difference(since) < confirmAfter) {
          state[s.uid] = (inside: was.inside, flipSince: since);
          continue;
        }
        state[s.uid] = (inside: inside, flipSince: null);
        final fire = switch (f.trigger) {
          FenceTrigger.enter => inside,
          FenceTrigger.exit => !inside,
          FenceTrigger.both => true,
        };
        if (fire) {
          events.add(
            FenceEvent(
              fence: f,
              uid: s.uid,
              name: s.name,
              entered: inside,
              lat: s.lat,
              lon: s.lon,
            ),
          );
        }
      }
    }
    final hook = onEvent;
    if (hook != null) events.forEach(hook);
    return events;
  }

  /// 寫檔排隊進行，避免同時寫同一個暫存檔。
  Future<void> _saving = Future.value();

  Future<void> _save() {
    final next = _saving.then((_) => _write());
    _saving = next.catchError((_) {});
    return next;
  }

  Future<void> _write() async {
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'fences': [for (final g in _fences) g.toJson()],
      }),
    );
    await tmp.rename(f.path);
  }
}
