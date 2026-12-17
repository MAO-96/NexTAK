//! 緊急求救（ADR-027）：與 TAK 用戶端相同的四種警報與取消。

/// 警報種類；對應 TAK CoT 類型。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum EmergencyKind {
    /// 911 求救（`b-a-o-tbl`）。
    Alert911,
    /// 全體警報（`b-a-o-pan`）。
    RingTheBell,
    /// 接敵（`b-a-o-opn`）。
    InContact,
    /// 越過地理圍欄（`b-a-g`）。
    GeoFenceBreached,
    /// 其他（`b-a-o-c`）。
    Custom,
}

/// 取消警報的 CoT 類型。
pub const EMERGENCY_CANCEL_TYPE: &str = "b-a-o-can";

impl EmergencyKind {
    pub fn cot_type(self) -> &'static str {
        match self {
            Self::Alert911 => "b-a-o-tbl",
            Self::RingTheBell => "b-a-o-pan",
            Self::InContact => "b-a-o-opn",
            Self::GeoFenceBreached => "b-a-g",
            Self::Custom => "b-a-o-c",
        }
    }

    pub fn from_cot_type(t: &str) -> Option<Self> {
        Some(match t {
            "b-a-o-tbl" => Self::Alert911,
            "b-a-o-pan" => Self::RingTheBell,
            "b-a-o-opn" => Self::InContact,
            "b-a-g" => Self::GeoFenceBreached,
            "b-a-o-c" => Self::Custom,
            _ => return None,
        })
    }

    /// TAK `<emergency type>` 的文字（對外固定英文）。
    pub fn tak_label(self) -> &'static str {
        match self {
            Self::Alert911 => "911 Alert",
            Self::RingTheBell => "Ring The Bell",
            Self::InContact => "Troops In Contact",
            Self::GeoFenceBreached => "Geo-fence Breached",
            Self::Custom => "Custom",
        }
    }

    pub fn from_tak_label(s: &str) -> Option<Self> {
        let s = s.trim().to_ascii_lowercase();
        Some(match s.as_str() {
            "911 alert" => Self::Alert911,
            "ring the bell" => Self::RingTheBell,
            "troops in contact" | "in contact" => Self::InContact,
            "geo-fence breached" | "geofence breached" => Self::GeoFenceBreached,
            "custom" => Self::Custom,
            _ => return None,
        })
    }
}

/// 一則緊急警報（發出或取消）。
#[derive(Debug, Clone, PartialEq)]
pub struct EmergencyAlert {
    /// 警報本身的 uid（TAK 慣例為「發出者 uid-9-1-1」）；取消時沿用。
    pub uid: String,
    /// 發出者 uid 與呼號。
    pub author_uid: String,
    pub callsign: String,
    pub kind: EmergencyKind,
    /// true 表示取消這則警報。
    pub cancelled: bool,
    pub lat: f64,
    pub lon: f64,
    /// 時間與有效期限，Unix 毫秒（UTC）。
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

impl EmergencyAlert {
    /// 發出者自己的警報 uid。
    pub fn uid_for(author_uid: &str) -> String {
        format!("{author_uid}-9-1-1")
    }

    pub fn is_valid(&self) -> bool {
        !self.uid.is_empty()
            && !self.author_uid.is_empty()
            && self.lat.is_finite()
            && self.lon.is_finite()
            && (-90.0..=90.0).contains(&self.lat)
            && (-180.0..=180.0).contains(&self.lon)
            && self.stale_ms >= self.timestamp_ms
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn kinds_round_trip() {
        for k in [
            EmergencyKind::Alert911,
            EmergencyKind::RingTheBell,
            EmergencyKind::InContact,
            EmergencyKind::GeoFenceBreached,
            EmergencyKind::Custom,
        ] {
            assert_eq!(EmergencyKind::from_cot_type(k.cot_type()), Some(k));
            assert_eq!(EmergencyKind::from_tak_label(k.tak_label()), Some(k));
        }
        assert_eq!(EmergencyKind::from_cot_type(EMERGENCY_CANCEL_TYPE), None);
        assert_eq!(EmergencyAlert::uid_for("A"), "A-9-1-1");
    }
}
