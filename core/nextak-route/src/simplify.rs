//! 路線簡化（Douglas–Peucker），把上千個路線點縮成少量點分享給隊友。

use crate::geo;

fn dp(points: &[(f64, f64)], tol_m: f64, keep: &mut [bool], lo: usize, hi: usize) {
    if hi <= lo + 1 {
        return;
    }
    let mut max = 0.0;
    let mut idx = lo;
    for i in lo + 1..hi {
        let d = geo::project(points[i], points[lo], points[hi]).distance_m;
        if d > max {
            max = d;
            idx = i;
        }
    }
    if max > tol_m {
        keep[idx] = true;
        dp(points, tol_m, keep, lo, idx);
        dp(points, tol_m, keep, idx, hi);
    }
}

/// 以容許誤差 `tol_m`（公尺）簡化；起終點一定保留。
pub fn simplify(points: &[(f64, f64)], tol_m: f64) -> Vec<(f64, f64)> {
    if points.len() <= 2 {
        return points.to_vec();
    }
    let mut keep = vec![false; points.len()];
    keep[0] = true;
    keep[points.len() - 1] = true;
    dp(points, tol_m, &mut keep, 0, points.len() - 1);
    points
        .iter()
        .zip(keep)
        .filter_map(|(p, k)| k.then_some(*p))
        .collect()
}

/// 簡化到最多 `max_points` 個點（逐步放寬容許誤差，從 5 m 開始）。
pub fn simplify_to(points: &[(f64, f64)], max_points: usize) -> Vec<(f64, f64)> {
    let max_points = max_points.max(2);
    let mut tol = 5.0;
    loop {
        let s = simplify(points, tol);
        if s.len() <= max_points || tol > 50_000.0 {
            if s.len() <= max_points {
                return s;
            }
            // 極端情況：平均抽樣。
            let step = (s.len() - 1) as f64 / (max_points - 1) as f64;
            return (0..max_points)
                .map(|i| s[((i as f64 * step).round() as usize).min(s.len() - 1)])
                .collect();
        }
        tol *= 1.6;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_corners_and_limits_count() {
        // 直線上的多點加一個轉角。
        let mut pts: Vec<(f64, f64)> = (0..50).map(|i| (25.0 + i as f64 * 0.0001, 121.0)).collect();
        pts.extend((1..50).map(|i| (25.0049, 121.0 + i as f64 * 0.0001)));
        let s = simplify(&pts, 1.0);
        assert_eq!(s.len(), 3);
        assert_eq!(s[1], (25.0049, 121.0));
        // 鋸齒線縮到上限內。
        let zig: Vec<(f64, f64)> = (0..500)
            .map(|i| {
                (
                    25.0 + i as f64 * 0.001,
                    121.0 + if i % 2 == 0 { 0.0 } else { 0.0005 },
                )
            })
            .collect();
        let z = simplify_to(&zig, 16);
        assert!(z.len() <= 16);
        assert_eq!(z.first(), zig.first());
        assert_eq!(z.last(), zig.last());
    }
}
