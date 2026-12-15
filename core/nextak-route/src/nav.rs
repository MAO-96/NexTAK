//! 導航進度：依 GPS 定位把自己對到路線上，計算剩餘距離與時間、下一個指示、偏離與抵達。

use crate::geo;
use crate::maneuver::{ManeuverKind, Route};

/// 導航參數。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct NavConfig {
    /// 離終點多近算抵達（公尺）。
    pub arrive_radius_m: f64,
    /// 離路線多遠算偏離（公尺；定位誤差大時自動放寬）。
    pub off_route_m: f64,
    /// 連續幾筆定位偏離才判定偏離路線。
    pub off_route_fixes: u32,
}

impl Default for NavConfig {
    fn default() -> Self {
        Self {
            arrive_radius_m: 50.0,
            off_route_m: 40.0,
            off_route_fixes: 3,
        }
    }
}

/// 一筆定位後的導航狀態。
#[derive(Debug, Clone, PartialEq)]
pub struct NavProgress {
    /// 對到路線上的位置。
    pub snapped: (f64, f64),
    /// 已走的路線距離（公尺）。
    pub along_m: f64,
    pub remaining_m: f64,
    /// 預估剩餘時間（秒）。
    pub remaining_s: f64,
    /// 下一個指示在 [`Route::maneuvers`] 的索引。
    pub next_maneuver: Option<usize>,
    /// 到下一個指示的距離（公尺）。
    pub distance_to_next_m: f64,
    /// 離路線的距離（公尺）。
    pub deviation_m: f64,
    /// 已偏離路線（需要重新規劃）。
    pub off_route: bool,
    pub arrived: bool,
}

/// 導航中的路線追蹤器。
#[derive(Debug, Clone)]
pub struct NavTracker {
    route: Route,
    cfg: NavConfig,
    seg: usize,
    along: f64,
    off_count: u32,
    arrived: bool,
}

/// 往前找的最大段數（避免在來回的路線上跳到後段）。
const LOOK_AHEAD_SEGS: usize = 400;

impl NavTracker {
    pub fn new(route: Route, cfg: NavConfig) -> Self {
        Self {
            route,
            cfg,
            seg: 0,
            along: 0.0,
            off_count: 0,
            arrived: false,
        }
    }

    pub fn route(&self) -> &Route {
        &self.route
    }

    pub fn config(&self) -> NavConfig {
        self.cfg
    }

    fn best_in(
        &self,
        p: (f64, f64),
        range: std::ops::Range<usize>,
    ) -> Option<(usize, geo::Projection)> {
        let pts = &self.route.points;
        let mut best: Option<(usize, geo::Projection)> = None;
        for i in range {
            let pr = geo::project(p, pts[i], pts[i + 1]);
            if best.is_none_or(|(_, b)| pr.distance_m < b.distance_m - 0.01) {
                best = Some((i, pr));
            }
        }
        best
    }

    /// 處理一筆定位。`accuracy_m` 為定位誤差（未知為 None）。
    pub fn update(&mut self, p: (f64, f64), accuracy_m: Option<f64>) -> NavProgress {
        let pts = &self.route.points;
        let segs = pts.len().saturating_sub(1);
        let threshold = self
            .cfg
            .off_route_m
            .max(accuracy_m.unwrap_or(0.0).min(100.0) * 1.5);
        let mut snapped = pts.first().copied().unwrap_or(p);
        let mut deviation = geo::distance_m(p, snapped);
        if segs > 0 {
            let lo = self.seg.saturating_sub(3);
            let hi = (self.seg + LOOK_AHEAD_SEGS).min(segs);
            let mut best = self.best_in(p, lo..hi);
            if best.is_none_or(|(_, b)| b.distance_m > threshold) {
                // 視窗內找不到：全段重找（例如定位中斷後跳很遠）。
                if let Some(g) = self.best_in(p, 0..segs) {
                    if best.is_none_or(|(_, b)| g.1.distance_m < b.distance_m) {
                        best = Some(g);
                    }
                }
            }
            if let Some((i, pr)) = best {
                deviation = pr.distance_m;
                if pr.distance_m <= threshold {
                    self.seg = i;
                    let d = &self.route.cum_dist_m;
                    self.along = d[i] + (d[i + 1] - d[i]) * pr.t;
                    snapped = pr.point;
                    self.off_count = 0;
                } else {
                    self.off_count += 1;
                    let d = &self.route.cum_dist_m;
                    snapped = geo::lerp(pts[self.seg], pts[self.seg + 1], {
                        let span = d[self.seg + 1] - d[self.seg];
                        if span > 0.0 {
                            ((self.along - d[self.seg]) / span).clamp(0.0, 1.0)
                        } else {
                            0.0
                        }
                    });
                }
            }
        }
        let total = self.route.distance_m();
        let remaining = (total - self.along).max(0.0);
        let on_route = self.off_count == 0;
        if let Some(dest) = self.route.destination() {
            if geo::distance_m(p, dest) <= self.cfg.arrive_radius_m
                || (on_route && remaining <= self.cfg.arrive_radius_m.min(30.0))
            {
                self.arrived = true;
            }
        }
        let remaining_s = (self.route.duration_s() - self.route.time_at(self.along)).max(0.0);
        let next = self
            .route
            .maneuvers
            .iter()
            .position(|m| m.kind != ManeuverKind::Depart && m.distance_m > self.along + 0.5);
        let distance_to_next = next
            .map(|i| self.route.maneuvers[i].distance_m - self.along)
            .unwrap_or(remaining);
        NavProgress {
            snapped,
            along_m: self.along,
            remaining_m: if self.arrived { 0.0 } else { remaining },
            remaining_s: if self.arrived { 0.0 } else { remaining_s },
            next_maneuver: next,
            distance_to_next_m: distance_to_next,
            deviation_m: deviation,
            off_route: !self.arrived && self.off_count >= self.cfg.off_route_fixes,
            arrived: self.arrived,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::graph::tests::grid_graph;
    use crate::router;
    use nextak_model::TravelMode;

    fn sample() -> Route {
        let g = grid_graph(6);
        router::route(
            &g,
            (25.0, 121.0),
            (25.004, 121.003),
            TravelMode::Drive,
            200.0,
        )
        .unwrap()
    }

    #[test]
    fn progresses_along_route_and_arrives() {
        let r = sample();
        let total = r.distance_m();
        let mut t = NavTracker::new(r.clone(), NavConfig::default());
        let p0 = t.update(r.points[0], Some(5.0));
        assert!(p0.along_m < 1.0);
        assert!((p0.remaining_m - total).abs() < 1.0);
        assert!(!p0.off_route && !p0.arrived);
        assert!(p0.next_maneuver.is_some());
        // 走到中間某個路線點。
        let mid = r.points.len() / 2;
        let pm = t.update(r.points[mid], Some(5.0));
        assert!((pm.along_m - r.cum_dist_m[mid]).abs() < 1.0);
        assert!(pm.remaining_s < r.duration_s());
        // 到終點。
        let pe = t.update(r.destination().unwrap(), Some(5.0));
        assert!(pe.arrived);
        assert_eq!(pe.remaining_m, 0.0);
    }

    #[test]
    fn detects_off_route_after_consecutive_fixes() {
        let r = sample();
        let mut t = NavTracker::new(r.clone(), NavConfig::default());
        t.update(r.points[0], None);
        let far = (r.points[0].0 - 0.003, r.points[0].1 - 0.003);
        assert!(!t.update(far, Some(5.0)).off_route);
        assert!(!t.update(far, Some(5.0)).off_route);
        let p = t.update(far, Some(5.0));
        assert!(p.off_route);
        assert!(p.deviation_m > 300.0);
        // 回到路線上就恢復。
        assert!(!t.update(r.points[1], Some(5.0)).off_route);
    }

    #[test]
    fn poor_accuracy_widens_threshold() {
        let r = sample();
        let mut t = NavTracker::new(
            r.clone(),
            NavConfig {
                off_route_fixes: 1,
                ..NavConfig::default()
            },
        );
        // 偏離約 55 m：誤差 5 m 時算偏離，誤差 50 m 時不算。
        let p = (r.points[0].0, r.points[0].1 - 0.00055);
        let mut loose = t.clone();
        assert!(t.update(p, Some(5.0)).off_route);
        assert!(!loose.update(p, Some(50.0)).off_route);
    }
}
