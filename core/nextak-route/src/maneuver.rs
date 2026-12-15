//! 路線與轉彎指示的資料模型，以及由路徑產生轉彎指示。
//!
//! 指示只含代碼（種類、方向、路名、出口序號），文字與語音由 App 依語系組成（ADR-017）。

use crate::geo;
use crate::profile::RoadClass;
use nextak_model::TravelMode;

/// 指示種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ManeuverKind {
    /// 出發。
    Depart,
    /// 在路口轉彎（方向見 [`Modifier`]）。
    Turn,
    /// 直行進入另一條路（路名改變）。
    Continue,
    /// 進入圓環，從第 `exit` 個出口離開。
    Roundabout,
    /// 駛入匝道。
    RampOn,
    /// 駛離主線（出口匝道）。
    RampOff,
    /// 匯入主線。
    Merge,
    /// 岔路。
    Fork,
    /// 抵達。
    Arrive,
}

/// 轉向。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Modifier {
    None,
    Straight,
    SlightLeft,
    Left,
    SharpLeft,
    SlightRight,
    Right,
    SharpRight,
    UTurn,
}

impl Modifier {
    /// 由轉向角（度，正值右轉）分類。
    pub fn from_angle(a: f64) -> Modifier {
        let m = a.abs();
        let right = a > 0.0;
        if m < 25.0 {
            Modifier::Straight
        } else if m < 60.0 {
            if right {
                Modifier::SlightRight
            } else {
                Modifier::SlightLeft
            }
        } else if m < 135.0 {
            if right {
                Modifier::Right
            } else {
                Modifier::Left
            }
        } else if m < 170.0 {
            if right {
                Modifier::SharpRight
            } else {
                Modifier::SharpLeft
            }
        } else {
            Modifier::UTurn
        }
    }

    pub fn is_slight(self) -> bool {
        matches!(self, Modifier::SlightLeft | Modifier::SlightRight)
    }
}

/// 一個轉彎指示。
#[derive(Debug, Clone, PartialEq)]
pub struct Maneuver {
    pub kind: ManeuverKind,
    pub modifier: Modifier,
    /// 進入的道路名稱。
    pub road: Option<String>,
    /// 圓環出口序號（從 1 起算）。
    pub exit: Option<u32>,
    /// 在 [`Route::points`] 中的位置。
    pub point_index: usize,
    /// 從起點沿路線到此指示的距離（公尺）。
    pub distance_m: f64,
}

/// 路線來源。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RouteSource {
    /// 手機內的離線道路圖。
    Offline,
    /// 線上路線服務。
    Online,
}

/// 一條規劃好的路線。
#[derive(Debug, Clone, PartialEq)]
pub struct Route {
    pub mode: TravelMode,
    pub source: RouteSource,
    /// 路線點（緯度, 經度）。
    pub points: Vec<(f64, f64)>,
    /// 從起點到各點的累計距離（公尺）。
    pub cum_dist_m: Vec<f64>,
    /// 從起點到各點的累計時間（秒）。
    pub cum_time_s: Vec<f64>,
    pub maneuvers: Vec<Maneuver>,
}

impl Route {
    pub fn distance_m(&self) -> f64 {
        self.cum_dist_m.last().copied().unwrap_or(0.0)
    }

    pub fn duration_s(&self) -> f64 {
        self.cum_time_s.last().copied().unwrap_or(0.0)
    }

    /// 沿路線距離 `along` 處的累計時間（線性內插）。
    pub fn time_at(&self, along: f64) -> f64 {
        let d = &self.cum_dist_m;
        if d.len() < 2 {
            return 0.0;
        }
        let i = match d.binary_search_by(|v| v.partial_cmp(&along).unwrap()) {
            Ok(i) => return self.cum_time_s[i],
            Err(i) => i,
        };
        if i == 0 {
            return 0.0;
        }
        if i >= d.len() {
            return self.duration_s();
        }
        let span = d[i] - d[i - 1];
        let f = if span > 0.0 {
            (along - d[i - 1]) / span
        } else {
            0.0
        };
        self.cum_time_s[i - 1] + (self.cum_time_s[i] - self.cum_time_s[i - 1]) * f
    }

    pub fn destination(&self) -> Option<(f64, f64)> {
        self.points.last().copied()
    }
}

/// 路徑上的一段（產生指示用）。
#[derive(Debug, Clone, PartialEq)]
pub struct PathSeg {
    pub from: (f64, f64),
    pub to: (f64, f64),
    pub name: Option<String>,
    pub class: RoadClass,
    pub roundabout: bool,
    pub length_m: f64,
    pub time_s: f64,
    /// 此段終點相連的道路段數（虛擬點為 2）。
    pub end_degree: usize,
}

/// 量測轉向時往前、往後看的距離（避免路口附近的短小折點造成誤判）。
const BEARING_LOOK_M: f64 = 20.0;

/// 由路徑產生路線與轉彎指示。
pub fn build_route(mode: TravelMode, source: RouteSource, segs: &[PathSeg]) -> Route {
    let mut points = Vec::with_capacity(segs.len() + 1);
    let mut cum_dist = Vec::with_capacity(segs.len() + 1);
    let mut cum_time = Vec::with_capacity(segs.len() + 1);
    let (mut d, mut t) = (0.0, 0.0);
    if let Some(first) = segs.first() {
        points.push(first.from);
        cum_dist.push(0.0);
        cum_time.push(0.0);
    }
    for s in segs {
        d += s.length_m;
        t += s.time_s;
        points.push(s.to);
        cum_dist.push(d);
        cum_time.push(t);
    }
    let mut maneuvers = Vec::new();
    if segs.is_empty() {
        return Route {
            mode,
            source,
            points,
            cum_dist_m: cum_dist,
            cum_time_s: cum_time,
            maneuvers,
        };
    }
    maneuvers.push(Maneuver {
        kind: ManeuverKind::Depart,
        modifier: Modifier::None,
        road: segs[0].name.clone(),
        exit: None,
        point_index: 0,
        distance_m: 0.0,
    });
    let mut j = 1;
    while j < segs.len() {
        let inn = &segs[j - 1];
        let out = &segs[j];
        if out.roundabout && !inn.roundabout {
            let mut exits = 0u32;
            let mut k = j;
            while k < segs.len() && segs[k].roundabout {
                if segs[k].end_degree >= 3 {
                    exits += 1;
                }
                k += 1;
            }
            maneuvers.push(Maneuver {
                kind: ManeuverKind::Roundabout,
                modifier: Modifier::None,
                road: segs.get(k).and_then(|s| s.name.clone()),
                exit: Some(exits.max(1)),
                point_index: j,
                distance_m: cum_dist[j],
            });
            j = k + 1;
            continue;
        }
        if inn.roundabout {
            // 圓環內與出口：已由進入圓環的指示涵蓋。
            j += 1;
            continue;
        }
        let name_changed = out.name.is_some() && inn.name != out.name;
        if inn.end_degree < 3 && name_changed {
            // 沒有岔路的轉角，但路名改變：有轉向時提示轉彎（例如 L 形路口）。
            let a_in = bearing_into(&points, &cum_dist, j);
            let a_out = bearing_out_of(&points, &cum_dist, j);
            let modifier = Modifier::from_angle(geo::turn_angle(a_in, a_out));
            if !matches!(modifier, Modifier::Straight) && !modifier.is_slight() {
                maneuvers.push(Maneuver {
                    kind: ManeuverKind::Turn,
                    modifier,
                    road: out.name.clone(),
                    exit: None,
                    point_index: j,
                    distance_m: cum_dist[j],
                });
            }
        } else if inn.end_degree >= 3 {
            let a_in = bearing_into(&points, &cum_dist, j);
            let a_out = bearing_out_of(&points, &cum_dist, j);
            let mut modifier = Modifier::from_angle(geo::turn_angle(a_in, a_out));
            let same_name = inn.name.is_some() && inn.name == out.name;
            if same_name && modifier.is_slight() {
                modifier = Modifier::Straight;
            }
            let kind = if inn.class.is_highway() && out.class.is_link() {
                Some(ManeuverKind::RampOff)
            } else if inn.class.is_link() && out.class.is_highway() {
                Some(ManeuverKind::Merge)
            } else if !inn.class.is_link() && !inn.class.is_highway() && out.class.is_link() {
                Some(ManeuverKind::RampOn)
            } else if modifier != Modifier::Straight {
                Some(ManeuverKind::Turn)
            } else if !same_name && out.name.is_some() {
                Some(ManeuverKind::Continue)
            } else {
                None
            };
            if let Some(kind) = kind {
                maneuvers.push(Maneuver {
                    kind,
                    modifier,
                    road: out.name.clone(),
                    exit: None,
                    point_index: j,
                    distance_m: cum_dist[j],
                });
            }
        }
        j += 1;
    }
    let last = points.len() - 1;
    maneuvers.push(Maneuver {
        kind: ManeuverKind::Arrive,
        modifier: Modifier::None,
        road: None,
        exit: None,
        point_index: last,
        distance_m: cum_dist[last],
    });
    Route {
        mode,
        source,
        points,
        cum_dist_m: cum_dist,
        cum_time_s: cum_time,
        maneuvers,
    }
}

fn bearing_into(points: &[(f64, f64)], cum: &[f64], j: usize) -> f64 {
    let mut i = j - 1;
    while i > 0 && cum[j] - cum[i] < BEARING_LOOK_M {
        i -= 1;
    }
    geo::bearing_deg(points[i], points[j])
}

fn bearing_out_of(points: &[(f64, f64)], cum: &[f64], j: usize) -> f64 {
    let mut k = j + 1;
    while k < points.len() - 1 && cum[k] - cum[j] < BEARING_LOOK_M {
        k += 1;
    }
    geo::bearing_deg(points[j], points[k])
}

#[cfg(test)]
mod tests {
    use super::*;

    fn seg(from: (f64, f64), to: (f64, f64), name: &str, deg: usize) -> PathSeg {
        let len = geo::distance_m(from, to);
        PathSeg {
            from,
            to,
            name: Some(name.into()),
            class: RoadClass::Residential,
            roundabout: false,
            length_m: len,
            time_s: len / 10.0,
            end_degree: deg,
        }
    }

    #[test]
    fn modifiers() {
        assert_eq!(Modifier::from_angle(5.0), Modifier::Straight);
        assert_eq!(Modifier::from_angle(-40.0), Modifier::SlightLeft);
        assert_eq!(Modifier::from_angle(90.0), Modifier::Right);
        assert_eq!(Modifier::from_angle(-150.0), Modifier::SharpLeft);
        assert_eq!(Modifier::from_angle(179.0), Modifier::UTurn);
    }

    #[test]
    fn right_turn_then_arrive() {
        // 往北 222 m，在路口右轉往東 111 m。
        let a = (25.0, 121.0);
        let b = (25.001, 121.0);
        let c = (25.002, 121.0);
        let d = (25.002, 121.001);
        let r = build_route(
            TravelMode::Drive,
            RouteSource::Offline,
            &[seg(a, b, "N", 4), seg(b, c, "N", 3), seg(c, d, "E", 2)],
        );
        let kinds: Vec<_> = r.maneuvers.iter().map(|m| (m.kind, m.modifier)).collect();
        assert_eq!(
            kinds,
            vec![
                (ManeuverKind::Depart, Modifier::None),
                (ManeuverKind::Turn, Modifier::Right),
                (ManeuverKind::Arrive, Modifier::None)
            ]
        );
        assert_eq!(r.maneuvers[1].road.as_deref(), Some("E"));
        assert_eq!(r.maneuvers[1].point_index, 2);
        assert!((r.distance_m() - 323.2).abs() < 1.0, "{}", r.distance_m());
        let half = r.time_at(r.distance_m() / 2.0);
        assert!((half - r.duration_s() / 2.0).abs() < 0.5);
    }

    #[test]
    fn roundabout_exit_count() {
        let p = |i: f64| (25.0 + i * 0.0003, 121.0);
        let mut s = vec![seg(p(0.0), p(1.0), "In", 3)];
        for i in 1..4 {
            let mut r = seg(p(i as f64), p(i as f64 + 1.0), "", 3);
            r.name = None;
            r.roundabout = true;
            s.push(r);
        }
        s.push(seg(p(4.0), p(5.0), "Out", 2));
        let r = build_route(TravelMode::Drive, RouteSource::Offline, &s);
        assert_eq!(r.maneuvers[1].kind, ManeuverKind::Roundabout);
        assert_eq!(r.maneuvers[1].exit, Some(3));
        assert_eq!(r.maneuvers[1].road.as_deref(), Some("Out"));
        assert_eq!(r.maneuvers.len(), 3);
    }
}
