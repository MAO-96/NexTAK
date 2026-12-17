//! 使用者在地圖上畫的圖形（ROADMAP 1.14）：線、多邊形、矩形、圓形。
//!
//! 圖形以同一個 uid 修改，經 TAK Server 與 Mesh 分享給隊友；CoT 類型依 TAK 用戶端的公開
//! 繪圖格式（線與多邊形 `u-d-f`、矩形 `u-d-r`、圓形 `u-d-c-c`）。

/// 圖形種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum ShapeKind {
    /// 折線（不封閉）。
    Polyline,
    /// 多邊形（封閉；點列不重複第一點）。
    Polygon,
    /// 矩形：四個角，依序相連並封閉。
    Rectangle,
    /// 圓形：`points[0]` 為圓心，半徑 `radius_m`。
    Circle,
}

impl ShapeKind {
    /// CoT 類型。
    pub fn cot_type(self) -> &'static str {
        match self {
            ShapeKind::Polyline | ShapeKind::Polygon => "u-d-f",
            ShapeKind::Rectangle => "u-d-r",
            ShapeKind::Circle => "u-d-c-c",
        }
    }

    /// 是否為封閉圖形（可填色）。
    pub fn is_closed(self) -> bool {
        !matches!(self, ShapeKind::Polyline)
    }
}

/// 單一圖形的點數上限（超過時由呼叫端簡化）。
pub const MAX_SHAPE_POINTS: usize = 200;
/// 圓形半徑上限（公尺）。
pub const MAX_CIRCLE_RADIUS_M: f64 = 1_000_000.0;

/// 預設線條顏色（ARGB，黃色）。
pub const DEFAULT_STROKE_ARGB: u32 = 0xFFFF_EB3B;

/// 地圖上的使用者圖形。
#[derive(Debug, Clone, PartialEq)]
pub struct MapShape {
    /// 穩定識別碼；修改時沿用。
    pub uid: String,
    /// 名稱（TAK `contact callsign`）。
    pub name: String,
    pub kind: ShapeKind,
    /// 頂點（緯度、經度）。圓形只有圓心一點；矩形四點。
    pub points: Vec<(f64, f64)>,
    /// 圓形半徑（公尺）；其他種類為 0。
    pub radius_m: f64,
    /// 線條顏色（ARGB）。
    pub stroke_argb: u32,
    /// 線寬（TAK `strokeWeight`，通常 1–6）。
    pub stroke_weight: f64,
    /// 填色（ARGB，含透明度）；None 表示不填色。折線一律不填色。
    pub fill_argb: Option<u32>,
    pub remarks: String,
    pub creator_uid: String,
    pub creator_callsign: String,
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

fn valid_point((lat, lon): (f64, f64)) -> bool {
    lat.is_finite() && lon.is_finite() && lat.abs() <= 90.0 && lon.abs() <= 180.0
}

impl MapShape {
    pub fn is_valid(&self) -> bool {
        let n = self.points.len();
        let count_ok = match self.kind {
            ShapeKind::Polyline => (2..=MAX_SHAPE_POINTS).contains(&n),
            ShapeKind::Polygon => (3..=MAX_SHAPE_POINTS).contains(&n),
            ShapeKind::Rectangle => n == 4,
            ShapeKind::Circle => {
                n == 1 && self.radius_m > 0.0 && self.radius_m <= MAX_CIRCLE_RADIUS_M
            }
        };
        !self.uid.is_empty()
            && count_ok
            && self.points.iter().all(|p| valid_point(*p))
            && self.stroke_weight.is_finite()
            && self.stroke_weight >= 0.0
            && self.stale_ms >= self.timestamp_ms
    }

    /// 錨點（CoT 事件的 point）：圓形為圓心，其他為頂點的平均。
    pub fn anchor(&self) -> (f64, f64) {
        if self.kind == ShapeKind::Circle || self.points.is_empty() {
            return self.points.first().copied().unwrap_or((0.0, 0.0));
        }
        let n = self.points.len() as f64;
        let lat = self.points.iter().map(|p| p.0).sum::<f64>() / n;
        // 跨越 ±180° 的圖形以第一點為基準展開經度再平均。
        let base = self.points[0].1;
        let lon = self
            .points
            .iter()
            .map(|p| base + wrap_lon(p.1 - base))
            .sum::<f64>()
            / n;
        (lat, wrap_lon(lon))
    }

    /// 地圖畫線用的外框：折線為原點列；封閉圖形回到第一點；圓形為 `segments` 段的近似圓。
    pub fn outline(&self, segments: usize) -> Vec<(f64, f64)> {
        match self.kind {
            ShapeKind::Polyline => self.points.clone(),
            ShapeKind::Polygon | ShapeKind::Rectangle => {
                let mut v = self.points.clone();
                if let Some(f) = self.points.first() {
                    v.push(*f);
                }
                v
            }
            ShapeKind::Circle => {
                let Some(&(lat, lon)) = self.points.first() else {
                    return Vec::new();
                };
                circle_outline(lat, lon, self.radius_m, segments.max(8))
            }
        }
    }
}

/// 經度差正規化到 (-180, 180]。
pub fn wrap_lon(d: f64) -> f64 {
    let mut x = (d + 180.0) % 360.0;
    if x < 0.0 {
        x += 360.0;
    }
    x - 180.0
}

const EARTH_RADIUS_M: f64 = 6_371_008.8;

/// 從 (lat, lon) 沿方位 `bearing_deg` 走 `dist_m` 公尺的位置（大圓）。
pub fn destination(lat: f64, lon: f64, bearing_deg: f64, dist_m: f64) -> (f64, f64) {
    let d = dist_m / EARTH_RADIUS_M;
    let b = bearing_deg.to_radians();
    let p1 = lat.to_radians();
    let l1 = lon.to_radians();
    let p2 = (p1.sin() * d.cos() + p1.cos() * d.sin() * b.cos()).asin();
    let l2 = l1 + (b.sin() * d.sin() * p1.cos()).atan2(d.cos() - p1.sin() * p2.sin());
    (p2.to_degrees(), wrap_lon(l2.to_degrees()))
}

/// 兩點的大圓距離（公尺）。
pub fn distance_m(a: (f64, f64), b: (f64, f64)) -> f64 {
    let (p1, p2) = (a.0.to_radians(), b.0.to_radians());
    let dp = p2 - p1;
    let dl = (b.1 - a.1).to_radians();
    let h = (dp / 2.0).sin().powi(2) + p1.cos() * p2.cos() * (dl / 2.0).sin().powi(2);
    2.0 * EARTH_RADIUS_M * h.sqrt().min(1.0).asin()
}

/// 圓的外框點（首尾相同）。
pub fn circle_outline(lat: f64, lon: f64, radius_m: f64, segments: usize) -> Vec<(f64, f64)> {
    let n = segments.max(3);
    let mut v: Vec<(f64, f64)> = (0..n)
        .map(|i| destination(lat, lon, 360.0 * i as f64 / n as f64, radius_m))
        .collect();
    v.push(v[0]);
    v
}

/// 以兩個對角建立與經緯線平行的矩形四角（西北、東北、東南、西南）。
pub fn rectangle_from_corners(a: (f64, f64), b: (f64, f64)) -> Vec<(f64, f64)> {
    let north = a.0.max(b.0);
    let south = a.0.min(b.0);
    // 取較短的經度方向（跨越 ±180° 時也正確）。
    let d = wrap_lon(b.1 - a.1);
    let (west, east) = if d >= 0.0 {
        (a.1, wrap_lon(a.1 + d))
    } else {
        (wrap_lon(a.1 + d), a.1)
    };
    vec![(north, west), (north, east), (south, east), (south, west)]
}

#[cfg(test)]
mod tests {
    use super::*;

    fn shape(kind: ShapeKind, points: Vec<(f64, f64)>) -> MapShape {
        MapShape {
            uid: "S".into(),
            name: "AO".into(),
            kind,
            points,
            radius_m: if kind == ShapeKind::Circle {
                250.0
            } else {
                0.0
            },
            stroke_argb: DEFAULT_STROKE_ARGB,
            stroke_weight: 3.0,
            fill_argb: None,
            remarks: String::new(),
            creator_uid: String::new(),
            creator_callsign: String::new(),
            timestamp_ms: 0,
            stale_ms: 1,
        }
    }

    #[test]
    fn validity_depends_on_kind() {
        assert!(shape(ShapeKind::Polyline, vec![(0.0, 0.0), (1.0, 1.0)]).is_valid());
        assert!(!shape(ShapeKind::Polygon, vec![(0.0, 0.0), (1.0, 1.0)]).is_valid());
        assert!(!shape(ShapeKind::Rectangle, vec![(0.0, 0.0); 3]).is_valid());
        assert!(shape(ShapeKind::Circle, vec![(23.0, 121.0)]).is_valid());
        let mut c = shape(ShapeKind::Circle, vec![(23.0, 121.0)]);
        c.radius_m = 0.0;
        assert!(!c.is_valid());
        assert!(!shape(ShapeKind::Polyline, vec![(0.0, 0.0), (91.0, 1.0)]).is_valid());
    }

    #[test]
    fn anchor_and_outline() {
        let p = shape(
            ShapeKind::Polygon,
            vec![(0.0, 179.0), (1.0, -179.0), (2.0, 179.0)],
        );
        let (lat, lon) = p.anchor();
        assert!((lat - 1.0).abs() < 1e-9);
        assert!((lon.abs() - 179.666_666).abs() < 1e-3, "{lon}");
        assert_eq!(p.outline(0).len(), 4);
        let c = shape(ShapeKind::Circle, vec![(23.0, 121.0)]);
        let o = c.outline(36);
        assert_eq!(o.len(), 37);
        for q in &o {
            assert!((distance_m((23.0, 121.0), *q) - 250.0).abs() < 0.5);
        }
    }

    #[test]
    fn rectangle_corners() {
        let r = rectangle_from_corners((23.1, 121.2), (23.0, 121.0));
        assert_eq!(
            r,
            vec![(23.1, 121.0), (23.1, 121.2), (23.0, 121.2), (23.0, 121.0)]
        );
        let x = rectangle_from_corners((1.0, 179.5), (0.0, -179.5));
        assert_eq!(x[0], (1.0, 179.5));
        assert!((x[1].1 + 179.5).abs() < 1e-9);
    }
}
