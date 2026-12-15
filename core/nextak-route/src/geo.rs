//! 球面距離、方位角與點到線段的投影（短距離用等距圓柱近似）。

/// 地球平均半徑（公尺）。
pub const EARTH_RADIUS_M: f64 = 6_371_008.8;

/// 兩點的大圓距離（公尺）。
pub fn distance_m(a: (f64, f64), b: (f64, f64)) -> f64 {
    let (lat1, lon1) = (a.0.to_radians(), a.1.to_radians());
    let (lat2, lon2) = (b.0.to_radians(), b.1.to_radians());
    let dlat = lat2 - lat1;
    let dlon = lon2 - lon1;
    let h = (dlat / 2.0).sin().powi(2) + lat1.cos() * lat2.cos() * (dlon / 2.0).sin().powi(2);
    2.0 * EARTH_RADIUS_M * h.sqrt().min(1.0).asin()
}

/// 從 a 到 b 的初始方位角（度，0 = 北，順時針，0..360）。
pub fn bearing_deg(a: (f64, f64), b: (f64, f64)) -> f64 {
    let (lat1, lat2) = (a.0.to_radians(), b.0.to_radians());
    let dlon = (b.1 - a.1).to_radians();
    let y = dlon.sin() * lat2.cos();
    let x = lat1.cos() * lat2.sin() - lat1.sin() * lat2.cos() * dlon.cos();
    (y.atan2(x).to_degrees() + 360.0) % 360.0
}

/// 轉向角：從方位 `from` 轉到 `to`，範圍 (-180, 180]，正值為右轉。
pub fn turn_angle(from: f64, to: f64) -> f64 {
    let mut d = (to - from) % 360.0;
    if d > 180.0 {
        d -= 360.0;
    } else if d <= -180.0 {
        d += 360.0;
    }
    d
}

/// 點 p 投影到線段 a–b 的結果。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Projection {
    /// 線段上的比例（0 = a，1 = b）。
    pub t: f64,
    /// 投影點。
    pub point: (f64, f64),
    /// p 到投影點的距離（公尺）。
    pub distance_m: f64,
}

/// 把 p 投影到線段 a–b（局部等距圓柱近似，適用數公里內）。
pub fn project(p: (f64, f64), a: (f64, f64), b: (f64, f64)) -> Projection {
    let k = p.0.to_radians().cos();
    let (ax, ay) = (a.1 * k, a.0);
    let (bx, by) = (b.1 * k, b.0);
    let (px, py) = (p.1 * k, p.0);
    let (dx, dy) = (bx - ax, by - ay);
    let len2 = dx * dx + dy * dy;
    let t = if len2 <= f64::EPSILON {
        0.0
    } else {
        (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0)
    };
    let point = (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t);
    Projection {
        t,
        point,
        distance_m: distance_m(p, point),
    }
}

/// 在 a–b 上取比例 t 的點。
pub fn lerp(a: (f64, f64), b: (f64, f64), t: f64) -> (f64, f64) {
    (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn distance_and_bearing() {
        // 赤道上經度差 1 度約 111.2 km。
        let d = distance_m((0.0, 0.0), (0.0, 1.0));
        assert!((d - 111_195.0).abs() < 50.0, "{d}");
        assert!((bearing_deg((0.0, 0.0), (1.0, 0.0)) - 0.0).abs() < 1e-6);
        assert!((bearing_deg((0.0, 0.0), (0.0, 1.0)) - 90.0).abs() < 1e-6);
        assert!((turn_angle(350.0, 10.0) - 20.0).abs() < 1e-9);
        assert!((turn_angle(10.0, 350.0) + 20.0).abs() < 1e-9);
        assert!((turn_angle(0.0, 180.0) - 180.0).abs() < 1e-9);
    }

    #[test]
    fn projection_clamps() {
        let p = project((0.001, 0.0005), (0.0, 0.0), (0.0, 0.001));
        assert!((p.t - 0.5).abs() < 1e-6);
        assert!((p.distance_m - 111.2).abs() < 1.0);
        let q = project((0.0, -1.0), (0.0, 0.0), (0.0, 0.001));
        assert_eq!(q.t, 0.0);
    }
}
