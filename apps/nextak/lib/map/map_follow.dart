/// 地圖跟隨模式（ROADMAP 1.32）。
enum FollowMode {
  /// 使用者自己拖曳地圖。
  free,

  /// 畫面中心跟著自己的位置。
  follow,

  /// 跟著位置，並依手機朝向旋轉地圖（上方是面對的方向）。
  heading,
}

/// 按定位鈕的下一個模式：自由 → 跟隨 → 朝向 → 跟隨（轉回北朝上）。
/// 拖曳地圖一律回到自由。沒有指南針（[hasHeading] false）時不進朝向模式。
FollowMode nextFollowMode(FollowMode m, {required bool hasHeading}) =>
    switch (m) {
      FollowMode.free => FollowMode.follow,
      FollowMode.follow => hasHeading ? FollowMode.heading : FollowMode.follow,
      FollowMode.heading => FollowMode.follow,
    };

/// 兩個方位角的最小夾角（0–180°）。
double angleDiff(double a, double b) {
  final d = ((a - b) % 360 + 360) % 360;
  return d > 180 ? 360 - d : d;
}
