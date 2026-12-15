//! 開車與步行的道路通行規則（依 OpenStreetMap 標籤）。
//!
//! 規則刻意保守簡單：只看 `highway`、`access` 類標籤、`oneway`、`junction`、`maxspeed`。
//! 轉彎限制（turn restriction relation）、時段限制、車種限制尚未支援（ADR-023）。

/// 道路等級（存在道路圖裡，產生指示時判斷匝道與主線）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
#[repr(u8)]
pub enum RoadClass {
    Motorway = 0,
    Trunk = 1,
    Primary = 2,
    Secondary = 3,
    Tertiary = 4,
    Unclassified = 5,
    Residential = 6,
    Service = 7,
    Track = 8,
    MotorwayLink = 9,
    TrunkLink = 10,
    OtherLink = 11,
    LivingStreet = 12,
    Footway = 13,
    Path = 14,
    Steps = 15,
    Other = 16,
}

impl RoadClass {
    pub fn from_u8(v: u8) -> RoadClass {
        use RoadClass::*;
        match v {
            0 => Motorway,
            1 => Trunk,
            2 => Primary,
            3 => Secondary,
            4 => Tertiary,
            5 => Unclassified,
            6 => Residential,
            7 => Service,
            8 => Track,
            9 => MotorwayLink,
            10 => TrunkLink,
            11 => OtherLink,
            12 => LivingStreet,
            13 => Footway,
            14 => Path,
            15 => Steps,
            _ => Other,
        }
    }

    pub fn is_link(self) -> bool {
        matches!(
            self,
            RoadClass::MotorwayLink | RoadClass::TrunkLink | RoadClass::OtherLink
        )
    }

    pub fn is_highway(self) -> bool {
        matches!(self, RoadClass::Motorway | RoadClass::Trunk)
    }
}

/// 一條道路（OSM way）的通行屬性。
#[derive(Debug, Clone, PartialEq)]
pub struct WayAccess {
    pub class: RoadClass,
    /// 沿 way 方向開車的速度（km/h）；0 表示不可開車。
    pub car_forward_kmh: u8,
    /// 逆 way 方向開車的速度（km/h）；0 表示不可開車。
    pub car_backward_kmh: u8,
    /// 可步行（雙向）。
    pub foot: bool,
    /// 圓環。
    pub roundabout: bool,
}

/// 步行速度（公尺／秒，約 5 km/h）。
pub const WALK_SPEED_MPS: f64 = 1.39;

/// 依標籤判斷通行屬性；不是道路或兩種方式都不能通行時回傳 None。
pub fn way_access<'a>(tags: impl IntoIterator<Item = (&'a str, &'a str)>) -> Option<WayAccess> {
    let mut highway = None;
    let mut access = None;
    let mut vehicle = None;
    let mut motor_vehicle = None;
    let mut motorcar = None;
    let mut foot = None;
    let mut oneway = None;
    let mut junction = None;
    let mut maxspeed = None;
    let mut area = false;
    for (k, v) in tags {
        match k {
            "highway" => highway = Some(v),
            "access" => access = Some(v),
            "vehicle" => vehicle = Some(v),
            "motor_vehicle" => motor_vehicle = Some(v),
            "motorcar" => motorcar = Some(v),
            "foot" => foot = Some(v),
            "oneway" => oneway = Some(v),
            "junction" => junction = Some(v),
            "maxspeed" => maxspeed = Some(v),
            "area" => area = v == "yes",
            _ => {}
        }
    }
    let highway = highway?;
    if area {
        return None;
    }
    // (等級, 預設車速 km/h（0 = 不可開車）, 預設可步行)
    let (class, default_kmh, default_foot) = match highway {
        "motorway" => (RoadClass::Motorway, 100, false),
        "trunk" => (RoadClass::Trunk, 80, true),
        "primary" => (RoadClass::Primary, 60, true),
        "secondary" => (RoadClass::Secondary, 50, true),
        "tertiary" => (RoadClass::Tertiary, 40, true),
        "unclassified" => (RoadClass::Unclassified, 30, true),
        "residential" => (RoadClass::Residential, 30, true),
        "living_street" => (RoadClass::LivingStreet, 10, true),
        "service" => (RoadClass::Service, 15, true),
        "road" => (RoadClass::Unclassified, 20, true),
        "track" => (RoadClass::Track, 15, true),
        "motorway_link" => (RoadClass::MotorwayLink, 60, false),
        "trunk_link" => (RoadClass::TrunkLink, 50, true),
        "primary_link" | "secondary_link" | "tertiary_link" => (RoadClass::OtherLink, 40, true),
        "pedestrian" | "footway" | "corridor" | "platform" => (RoadClass::Footway, 0, true),
        "path" | "bridleway" | "cycleway" => (RoadClass::Path, 0, true),
        "steps" => (RoadClass::Steps, 0, true),
        _ => return None,
    };

    let denied = |v: Option<&str>| {
        matches!(
            v,
            Some("no" | "private" | "agricultural" | "forestry" | "delivery")
        )
    };
    let allowed = |v: Option<&str>| {
        matches!(
            v,
            Some("yes" | "designated" | "permissive" | "destination" | "customers")
        )
    };

    let general_denied = denied(access);
    let mut car = default_kmh > 0 && !general_denied;
    for v in [vehicle, motor_vehicle, motorcar] {
        if denied(v) {
            car = false;
        } else if allowed(v) && default_kmh > 0 {
            car = true;
        }
    }
    let mut walk = default_foot && !general_denied;
    if denied(foot) {
        walk = false;
    } else if allowed(foot) {
        walk = true;
    }
    // motorway 預設不可步行，但 foot=yes 時允許。
    if !car && !walk {
        return None;
    }

    let kmh = if car {
        maxspeed
            .and_then(parse_maxspeed)
            .map(|s| s.clamp(5.0, 130.0))
            .map(|s| (s * 0.9).round() as u8)
            .unwrap_or(default_kmh)
    } else {
        0
    };

    let roundabout = matches!(junction, Some("roundabout" | "circular"));
    let implied_oneway =
        roundabout || matches!(class, RoadClass::Motorway | RoadClass::MotorwayLink);
    let (fwd, bwd) = match oneway {
        Some("yes" | "1" | "true") => (true, false),
        Some("-1" | "reverse") => (false, true),
        Some("no" | "0" | "false") => (true, true),
        _ if implied_oneway => (true, false),
        _ => (true, true),
    };
    Some(WayAccess {
        class,
        car_forward_kmh: if fwd { kmh } else { 0 },
        car_backward_kmh: if bwd { kmh } else { 0 },
        foot: walk,
        roundabout,
    })
}

/// 解析 `maxspeed`（km/h；支援 `mph` 單位，其他文字值回傳 None）。
pub fn parse_maxspeed(v: &str) -> Option<f64> {
    let v = v.trim();
    let first = v.split(';').next()?.trim();
    if let Some(n) = first.strip_suffix("mph") {
        return n.trim().parse::<f64>().ok().map(|m| m * 1.609_344);
    }
    let n = first.strip_suffix("km/h").unwrap_or(first).trim();
    n.parse::<f64>().ok().filter(|s| *s > 0.0)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn acc(tags: &[(&'static str, &'static str)]) -> Option<WayAccess> {
        way_access(tags.iter().copied())
    }

    #[test]
    fn basic_roads() {
        let r = acc(&[("highway", "residential"), ("name", "A")]).unwrap();
        assert_eq!(r.car_forward_kmh, 30);
        assert_eq!(r.car_backward_kmh, 30);
        assert!(r.foot);
        let m = acc(&[("highway", "motorway")]).unwrap();
        assert!(!m.foot);
        assert_eq!(m.car_backward_kmh, 0, "motorway implies oneway");
        let f = acc(&[("highway", "footway")]).unwrap();
        assert_eq!(f.car_forward_kmh, 0);
        assert!(f.foot);
        assert!(acc(&[("building", "yes")]).is_none());
        assert!(acc(&[("highway", "proposed")]).is_none());
    }

    #[test]
    fn access_and_oneway() {
        assert!(acc(&[("highway", "service"), ("access", "private")]).is_none());
        let r = acc(&[("highway", "primary"), ("oneway", "-1"), ("maxspeed", "50")]).unwrap();
        assert_eq!(r.car_forward_kmh, 0);
        assert_eq!(r.car_backward_kmh, 45);
        let p = acc(&[("highway", "track"), ("motor_vehicle", "no")]).unwrap();
        assert_eq!(p.car_forward_kmh, 0);
        assert!(p.foot);
        let ra = acc(&[("highway", "tertiary"), ("junction", "roundabout")]).unwrap();
        assert!(ra.roundabout);
        assert_eq!(ra.car_backward_kmh, 0);
        assert!(acc(&[("highway", "footway"), ("foot", "no")]).is_none());
        assert!(acc(&[("highway", "pedestrian"), ("area", "yes")]).is_none());
    }

    #[test]
    fn maxspeed_units() {
        assert_eq!(parse_maxspeed("50"), Some(50.0));
        assert!((parse_maxspeed("30 mph").unwrap() - 48.28).abs() < 0.01);
        assert_eq!(parse_maxspeed("TW:urban"), None);
    }
}
