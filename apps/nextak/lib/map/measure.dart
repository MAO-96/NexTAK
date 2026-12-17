import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// 兩點大圓距離（公尺，球面近似）。
double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

/// 從第一點看第二點的真方位角（0–360°，北為 0、順時針）。
double bearingDegrees(double lat1, double lon1, double lat2, double lon2) {
  double rad(double d) => d * math.pi / 180;
  final p1 = rad(lat1), p2 = rad(lat2), dl = rad(lon2 - lon1);
  final y = math.sin(dl) * math.cos(p2);
  final x =
      math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// 「850 m」「1.25 km」。
String formatDistance(double m) => m < 1000
    ? '${m.round()} m'
    : '${(m / 1000).toStringAsFixed(m < 10000 ? 2 : 1)} km';

/// 「045°」。
String formatBearing(double deg) =>
    '${(deg.round() % 360).toString().padLeft(3, '0')}°';

/// 折線總長（公尺）；`closed` 時加上最後一點回到第一點。
double pathLengthMeters(List<(double, double)> pts, {bool closed = false}) {
  var sum = 0.0;
  for (var i = 1; i < pts.length; i++) {
    sum += distanceMeters(pts[i - 1].$1, pts[i - 1].$2, pts[i].$1, pts[i].$2);
  }
  if (closed && pts.length > 2) {
    sum += distanceMeters(pts.last.$1, pts.last.$2, pts.first.$1, pts.first.$2);
  }
  return sum;
}

/// 多邊形面積（平方公尺，球面近似，ROADMAP 1.28）；少於 3 點為 0。
/// 跨換日線的邊取較短的一邊。
double polygonAreaM2(List<(double, double)> pts) {
  if (pts.length < 3) return 0;
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  var sum = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i];
    final b = pts[(i + 1) % pts.length];
    var dl = rad(b.$2 - a.$2);
    if (dl > math.pi) dl -= 2 * math.pi;
    if (dl < -math.pi) dl += 2 * math.pi;
    sum += dl * (2 + math.sin(rad(a.$1)) + math.sin(rad(b.$1)));
  }
  return (sum * r * r / 2).abs();
}

/// 帶正負號的公尺數：「+12」「-5」「0」。
String signedMeters(double m) {
  final v = m.round();
  return v > 0 ? '+$v' : '$v';
}

/// 「850 m²」「12.5 ha」「3.20 km²」。
String formatArea(double m2) {
  if (m2 < 10000) return '${m2.round()} m²';
  if (m2 < 1e6) return '${(m2 / 10000).toStringAsFixed(1)} ha';
  return '${(m2 / 1e6).toStringAsFixed(m2 < 1e8 ? 2 : 0)} km²';
}

/// 步行速度（每小時 5 公里）下的預估時間。
Duration walkingEta(double m) => Duration(seconds: (m / (5000 / 3600)).round());

/// 一條固定在地圖上的距離方位線。
@immutable
class RbLine {
  const RbLine(this.id, this.from, this.to);

  final String id;
  final (double, double) from;
  final (double, double) to;

  double get distanceM => distanceMeters(from.$1, from.$2, to.$1, to.$2);
  double get bearing => bearingDegrees(from.$1, from.$2, to.$1, to.$2);
}

/// 距離方位線與追蹤線（ROADMAP 1.10）。
///
/// - 量測：從長按的點到地圖準星，畫線並顯示距離、方位、步行時間，可固定在地圖上。
/// - 追蹤（bloodhound）：從自己到一位隊友或標記的線，隨雙方移動更新，接近到
///   [arrivalM] 內時提醒一次。
class MeasureController extends ChangeNotifier {
  /// 抵達提醒距離。
  static const arrivalM = 50.0;

  /// 離開這個距離後，再次接近會重新提醒。
  static const rearmM = 100.0;

  (double, double)? _from;
  final List<RbLine> _pinned = [];
  String? _houndUid;
  String _houndName = '';
  bool _arrived = false;
  var _nextId = 0;

  /// 量測中的起點；null 表示沒有在量測。
  (double, double)? get from => _from;
  List<RbLine> get pinned => List.unmodifiable(_pinned);
  String? get houndUid => _houndUid;
  String get houndName => _houndName;

  void startMeasure(double lat, double lon) {
    _from = (lat, lon);
    notifyListeners();
  }

  void cancelMeasure() {
    if (_from == null) return;
    _from = null;
    notifyListeners();
  }

  /// 把量測中的線（起點到 [to]）固定在地圖上，結束量測。
  void pin((double, double) to) {
    final f = _from;
    if (f == null) return;
    _pinned.add(RbLine('rb:${_nextId++}', f, to));
    _from = null;
    notifyListeners();
  }

  RbLine? pinnedById(String id) {
    for (final l in _pinned) {
      if (l.id == id) return l;
    }
    return null;
  }

  void removePinned(String id) {
    _pinned.removeWhere((l) => l.id == id);
    notifyListeners();
  }

  void startHound(String uid, String name) {
    _houndUid = uid;
    _houndName = name;
    _arrived = false;
    notifyListeners();
  }

  void stopHound() {
    if (_houndUid == null) return;
    _houndUid = null;
    notifyListeners();
  }

  /// 依目前距離判斷是否剛抵達；剛抵達時回傳 true（每次接近只一次）。
  bool checkArrival(double distanceM) {
    if (_houndUid == null) return false;
    if (!_arrived && distanceM <= arrivalM) {
      _arrived = true;
      return true;
    }
    if (_arrived && distanceM > rearmM) _arrived = false;
    return false;
  }
}
