//! NexTAK 自有領域模型。
//!
//! 規則（AGENTS.md §7）：本 crate 不得依賴 CoT、TAK 或 MapLibre 型別。
//! Phase 0 只有位置回報與聊天訊息；完整的事件溯源模型（ADR-007）在 Phase 1 建立。

pub mod casualty;
pub mod coords;
pub mod emergency;
pub mod exercise;
pub mod photo;
pub mod shape;

/// 一筆位置回報（某個單位在某個時間的位置）。
#[derive(Debug, Clone, PartialEq)]
pub struct PositionReport {
    /// 穩定識別碼（跨裝置唯一）。
    pub uid: String,
    /// 顯示名稱（呼號）。
    pub callsign: String,
    /// 緯度，WGS84，度。
    pub lat: f64,
    /// 經度，WGS84，度。
    pub lon: f64,
    /// 橢球高，公尺；未知為 None。
    pub hae_m: Option<f64>,
    /// 水平誤差（圓概率誤差），公尺；未知為 None。
    pub accuracy_m: Option<f64>,
    /// 裝置電量，百分比；未知為 None。
    pub battery: Option<u8>,
    /// 回報時間，Unix 毫秒（UTC）。
    pub timestamp_ms: i64,
    /// 此位置的有效期限，Unix 毫秒（UTC）。
    pub stale_ms: i64,
}

impl PositionReport {
    /// 座標是否在 WGS84 合法範圍內。
    pub fn is_valid(&self) -> bool {
        self.lat.is_finite()
            && self.lon.is_finite()
            && (-90.0..=90.0).contains(&self.lat)
            && (-180.0..=180.0).contains(&self.lon)
            && self.stale_ms >= self.timestamp_ms
    }
}

/// 聊天訊息的對象。
#[derive(Debug, Clone, PartialEq)]
pub enum ChatTarget {
    /// 所有人（公開聊天室）。
    All,
    /// 私訊給指定單位。
    Direct { uid: String, callsign: String },
    /// 自訂群組（只在 NexTAK 房間）。`members` 為包括自己在內的成員 uid。
    Group {
        id: String,
        name: String,
        members: Vec<String>,
    },
}

/// 一則聊天訊息。
#[derive(Debug, Clone, PartialEq)]
pub struct ChatMessage {
    /// 訊息識別碼（跨裝置唯一，用來去重）。
    pub message_id: String,
    pub sender_uid: String,
    pub sender_callsign: String,
    pub target: ChatTarget,
    pub text: String,
    /// 送出時間，Unix 毫秒（UTC）。
    pub timestamp_ms: i64,
    /// NexTAK 延伸內容（回覆、附件）的 JSON，由上層解讀；一般 TAK 用戶端忽略。
    pub ext: Option<String>,
}

/// 聊天的附屬動作：表情、置頂、發言限制。內容是 JSON，由上層解讀。
#[derive(Debug, Clone, PartialEq)]
pub struct ChatSignal {
    pub id: String,
    pub sender_uid: String,
    pub target: ChatTarget,
    /// 有值表示「目前狀態」（例如置頂），以新蓋舊並保留給晚到的人；沒有值表示一次性事件。
    pub key: Option<String>,
    pub json: String,
    pub timestamp_ms: i64,
}

/// 聊天回條種類（ROADMAP 1.23）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ReceiptKind {
    /// 已送達（CoT `b-t-f-d`）。
    Delivered,
    /// 已讀（CoT `b-t-f-r`）。
    Read,
}

impl ReceiptKind {
    /// 對應的 CoT 類型。
    pub fn cot_type(self) -> &'static str {
        match self {
            Self::Delivered => "b-t-f-d",
            Self::Read => "b-t-f-r",
        }
    }

    /// CoT 類型 → 回條種類。
    pub fn from_cot_type(t: &str) -> Option<Self> {
        match t {
            "b-t-f-d" => Some(Self::Delivered),
            "b-t-f-r" => Some(Self::Read),
            _ => None,
        }
    }
}

/// 對方對一則私訊回的送達／已讀回條。
#[derive(Debug, Clone, PartialEq)]
pub struct ChatReceipt {
    /// 原訊息的 id。
    pub message_id: String,
    pub kind: ReceiptKind,
    /// 回條發送者的 uid 或呼號（TAK 為 `link uid`，Meshtastic 為呼號）；封包沒帶時為 None。
    /// 上層據此確認回條來自原訊息的收件人。
    pub from: Option<String>,
}

/// 地圖上一個單位的種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum UnitKind {
    /// 有通訊端點的人員或裝置（可私訊）。
    Contact,
    /// 地圖標記或其他物件。
    Marker,
}

/// 移動方式（導航與分享路線用）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum TravelMode {
    /// 開車。
    Drive,
    /// 步行。
    Walk,
}

/// 分享給隊友的導航路線與即時進度。
///
/// 路線由導航中的成員送出，抵達終點後可自動撤除（傳送刪除）。
#[derive(Debug, Clone, PartialEq)]
pub struct SharedRoute {
    /// 路線識別碼（跨裝置唯一）。
    pub uid: String,
    /// 路線名稱（顯示用）。
    pub name: String,
    /// 送出者 uid；未知為空字串。
    pub owner_uid: String,
    /// 送出者呼號；未知為空字串。
    pub owner_callsign: String,
    pub mode: TravelMode,
    /// 路線點（緯度, 經度），第一點為起點、最後一點為終點。
    pub points: Vec<(f64, f64)>,
    /// 預計抵達時間，Unix 毫秒（UTC）；未知為 None。
    pub eta_ms: Option<i64>,
    /// 剩餘距離，公尺；未知為 None。
    pub remaining_m: Option<f64>,
    /// 送出時間，Unix 毫秒（UTC）。
    pub timestamp_ms: i64,
    /// 有效期限，Unix 毫秒（UTC）。
    pub stale_ms: i64,
}

impl SharedRoute {
    /// 終點。
    pub fn destination(&self) -> Option<(f64, f64)> {
        self.points.last().copied()
    }
}

/// 分享路線的進度說明文字（固定英文，對方 App 不論語系都看得懂，ADR-017）：
/// `ETA 13:42Z, 3.2 km left`。時間為 UTC 時:分。
pub fn route_progress_remarks(eta_ms: Option<i64>, remaining_m: Option<f64>) -> String {
    let mut parts = Vec::new();
    if let Some(eta) = eta_ms {
        let mins = eta.div_euclid(60_000);
        let hh = (mins.div_euclid(60)).rem_euclid(24);
        let mm = mins.rem_euclid(60);
        parts.push(format!("ETA {hh:02}:{mm:02}Z"));
    }
    if let Some(m) = remaining_m.filter(|m| m.is_finite() && *m >= 0.0) {
        parts.push(if m >= 1000.0 {
            format!("{:.1} km left", m / 1000.0)
        } else {
            format!("{} m left", m.round() as i64)
        });
    }
    parts.join(", ")
}

/// 解析 [`route_progress_remarks`] 產生的文字。`now_ms` 用來決定 ETA 的日期
///（取最接近 `now_ms` 的那一天，前後 12 小時內）。
pub fn parse_route_progress_remarks(text: &str, now_ms: i64) -> (Option<i64>, Option<f64>) {
    let mut eta = None;
    let mut remaining = None;
    for part in text.split(',') {
        let p = part.trim();
        if let Some(t) = p.strip_prefix("ETA ").and_then(|t| t.strip_suffix('Z')) {
            let mut it = t.split(':');
            if let (Some(Ok(h)), Some(Ok(m))) = (
                it.next().map(str::parse::<i64>),
                it.next().map(str::parse::<i64>),
            ) {
                if (0..24).contains(&h) && (0..60).contains(&m) {
                    let day = 86_400_000;
                    let base = now_ms.div_euclid(day) * day + (h * 60 + m) * 60_000;
                    let best = [base - day, base, base + day]
                        .into_iter()
                        .min_by_key(|c| (c - now_ms).abs())
                        .unwrap();
                    eta = Some(best);
                }
            }
        } else if let Some(v) = p.strip_suffix(" km left") {
            remaining = v.trim().parse::<f64>().ok().map(|k| k * 1000.0);
        } else if let Some(v) = p.strip_suffix(" m left") {
            remaining = v.trim().parse::<f64>().ok();
        }
    }
    (eta, remaining)
}

/// 地圖標記的敵我屬性；對應 TAK CoT 類型（MIL-STD-2525 地面單位）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub enum MarkerAffiliation {
    Friendly,
    Hostile,
    Neutral,
    #[default]
    Unknown,
}

impl MarkerAffiliation {
    pub const ALL: [MarkerAffiliation; 4] = [
        MarkerAffiliation::Friendly,
        MarkerAffiliation::Hostile,
        MarkerAffiliation::Neutral,
        MarkerAffiliation::Unknown,
    ];

    /// CoT 類型，例如 `a-h-G`。
    pub fn cot_type(self) -> &'static str {
        match self {
            MarkerAffiliation::Friendly => "a-f-G",
            MarkerAffiliation::Hostile => "a-h-G",
            MarkerAffiliation::Neutral => "a-n-G",
            MarkerAffiliation::Unknown => "a-u-G",
        }
    }

    /// 由 CoT 類型的第二段判斷（`a-h-…` 為敵）；不是 `a-` 類型時為 None。
    pub fn from_cot_type(t: &str) -> Option<Self> {
        let mut parts = t.split('-');
        if parts.next()? != "a" {
            return None;
        }
        Some(match parts.next()? {
            "f" | "a" => MarkerAffiliation::Friendly,
            "h" | "s" | "j" | "k" => MarkerAffiliation::Hostile,
            "n" => MarkerAffiliation::Neutral,
            _ => MarkerAffiliation::Unknown,
        })
    }
}

/// 使用者在地圖上放的標記（分享給 TAK Server 與 Mesh 上的隊友）。
#[derive(Debug, Clone, PartialEq)]
pub struct MapMarker {
    /// 穩定識別碼；修改時沿用同一個 uid，對方會原地更新。
    pub uid: String,
    /// 標記名稱（TAK `contact callsign`）。
    pub name: String,
    pub affiliation: MarkerAffiliation,
    pub lat: f64,
    pub lon: f64,
    /// 備註（TAK `remarks`），可空白。
    pub remarks: String,
    /// 建立者 uid 與呼號（TAK `link relation="p-p"`）。
    pub creator_uid: String,
    pub creator_callsign: String,
    /// 最後修改時間與有效期限，Unix 毫秒（UTC）。
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

impl MapMarker {
    pub fn is_valid(&self) -> bool {
        !self.uid.is_empty()
            && self.lat.is_finite()
            && self.lon.is_finite()
            && (-90.0..=90.0).contains(&self.lat)
            && (-180.0..=180.0).contains(&self.lon)
            && self.stale_ms >= self.timestamp_ms
    }
}

/// 隊伍顏色。TAK 用戶端以此畫出使用者的圓點顏色；值與 TAK `<__group name>`、
/// Meshtastic TAK 模組的隊伍編號一一對應（順序即 Meshtastic 編號 1–14）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub enum TeamColor {
    White,
    Yellow,
    Orange,
    Magenta,
    Red,
    Maroon,
    Purple,
    DarkBlue,
    Blue,
    #[default]
    Cyan,
    Teal,
    Green,
    DarkGreen,
    Brown,
}

impl TeamColor {
    pub const ALL: [TeamColor; 14] = [
        TeamColor::White,
        TeamColor::Yellow,
        TeamColor::Orange,
        TeamColor::Magenta,
        TeamColor::Red,
        TeamColor::Maroon,
        TeamColor::Purple,
        TeamColor::DarkBlue,
        TeamColor::Blue,
        TeamColor::Cyan,
        TeamColor::Teal,
        TeamColor::Green,
        TeamColor::DarkGreen,
        TeamColor::Brown,
    ];

    /// TAK `<__group name>` 的值（例如 `Dark Blue`）。
    pub fn tak_name(self) -> &'static str {
        match self {
            TeamColor::White => "White",
            TeamColor::Yellow => "Yellow",
            TeamColor::Orange => "Orange",
            TeamColor::Magenta => "Magenta",
            TeamColor::Red => "Red",
            TeamColor::Maroon => "Maroon",
            TeamColor::Purple => "Purple",
            TeamColor::DarkBlue => "Dark Blue",
            TeamColor::Blue => "Blue",
            TeamColor::Cyan => "Cyan",
            TeamColor::Teal => "Teal",
            TeamColor::Green => "Green",
            TeamColor::DarkGreen => "Dark Green",
            TeamColor::Brown => "Brown",
        }
    }

    /// 由 TAK 名稱解析（不分大小寫、忽略空白）；不認得時為 None。
    pub fn from_tak_name(s: &str) -> Option<Self> {
        let key: String = s.chars().filter(|c| !c.is_whitespace()).collect();
        Self::ALL
            .into_iter()
            .find(|t| t.tak_name().replace(' ', "").eq_ignore_ascii_case(&key))
    }

    /// Meshtastic TAK 模組的隊伍編號（1–14）。
    pub fn mesh_code(self) -> i32 {
        Self::ALL.iter().position(|t| *t == self).unwrap_or(9) as i32 + 1
    }

    pub fn from_mesh_code(code: i32) -> Option<Self> {
        usize::try_from(code - 1)
            .ok()
            .and_then(|i| Self::ALL.get(i).copied())
    }
}

/// 隊伍內的職務。值與 TAK `<__group role>`、Meshtastic TAK 模組的職務編號一一對應
/// （順序即 Meshtastic 編號 1–8）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub enum TeamRole {
    #[default]
    TeamMember,
    TeamLead,
    Hq,
    Sniper,
    Medic,
    ForwardObserver,
    Rto,
    K9,
}

impl TeamRole {
    pub const ALL: [TeamRole; 8] = [
        TeamRole::TeamMember,
        TeamRole::TeamLead,
        TeamRole::Hq,
        TeamRole::Sniper,
        TeamRole::Medic,
        TeamRole::ForwardObserver,
        TeamRole::Rto,
        TeamRole::K9,
    ];

    /// TAK `<__group role>` 的值（例如 `Team Member`）。
    pub fn tak_name(self) -> &'static str {
        match self {
            TeamRole::TeamMember => "Team Member",
            TeamRole::TeamLead => "Team Lead",
            TeamRole::Hq => "HQ",
            TeamRole::Sniper => "Sniper",
            TeamRole::Medic => "Medic",
            TeamRole::ForwardObserver => "Forward Observer",
            TeamRole::Rto => "RTO",
            TeamRole::K9 => "K9",
        }
    }

    pub fn from_tak_name(s: &str) -> Option<Self> {
        let key: String = s.chars().filter(|c| !c.is_whitespace()).collect();
        Self::ALL
            .into_iter()
            .find(|r| r.tak_name().replace(' ', "").eq_ignore_ascii_case(&key))
    }

    /// Meshtastic TAK 模組的職務編號（1–8）。
    pub fn mesh_code(self) -> i32 {
        Self::ALL.iter().position(|r| *r == self).unwrap_or(0) as i32 + 1
    }

    pub fn from_mesh_code(code: i32) -> Option<Self> {
        usize::try_from(code - 1)
            .ok()
            .and_then(|i| Self::ALL.get(i).copied())
    }
}

/// 自己在隊伍中的顏色與職務（預設 Cyan／Team Member）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct TeamGroup {
    pub team: TeamColor,
    pub role: TeamRole,
}

impl TeamGroup {
    /// 由 TAK 名稱建立；不認得的值用預設值。
    pub fn from_tak_names(team: &str, role: &str) -> Self {
        TeamGroup {
            team: TeamColor::from_tak_name(team).unwrap_or_default(),
            role: TeamRole::from_tak_name(role).unwrap_or_default(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> PositionReport {
        PositionReport {
            uid: "u".into(),
            callsign: "c".into(),
            lat: 25.0,
            lon: 121.5,
            hae_m: None,
            accuracy_m: None,
            battery: None,
            timestamp_ms: 0,
            stale_ms: 1,
        }
    }

    #[test]
    fn valid_and_invalid_ranges() {
        assert!(sample().is_valid());
        assert!(!PositionReport {
            lat: 91.0,
            ..sample()
        }
        .is_valid());
        assert!(!PositionReport {
            lon: f64::NAN,
            ..sample()
        }
        .is_valid());
        assert!(!PositionReport {
            stale_ms: -1,
            ..sample()
        }
        .is_valid());
    }

    #[test]
    fn route_progress_text_roundtrip() {
        // 2026-01-01T13:42:00Z
        let eta = 1_767_274_920_000;
        let t = route_progress_remarks(Some(eta), Some(3240.0));
        assert_eq!(t, "ETA 13:42Z, 3.2 km left");
        let (e, r) = parse_route_progress_remarks(&t, eta - 20 * 60_000);
        assert_eq!(e, Some(eta));
        assert_eq!(r, Some(3200.0));
        // 跨午夜：現在 23:50，ETA 00:10 是隔天。
        let now = 1_767_311_400_000; // 2026-01-01T23:50:00Z
        let (e, _) = parse_route_progress_remarks("ETA 00:10Z", now);
        assert_eq!(e, Some(now + 20 * 60_000));
        assert_eq!(route_progress_remarks(None, Some(80.4)), "80 m left");
        assert_eq!(parse_route_progress_remarks("hello", now), (None, None));
    }

    #[test]
    fn team_and_role_names_and_codes_roundtrip() {
        for t in TeamColor::ALL {
            assert_eq!(TeamColor::from_tak_name(t.tak_name()), Some(t));
            assert_eq!(TeamColor::from_mesh_code(t.mesh_code()), Some(t));
        }
        for r in TeamRole::ALL {
            assert_eq!(TeamRole::from_tak_name(r.tak_name()), Some(r));
            assert_eq!(TeamRole::from_mesh_code(r.mesh_code()), Some(r));
        }
        assert_eq!(TeamColor::Cyan.mesh_code(), 10);
        assert_eq!(TeamColor::Brown.mesh_code(), 14);
        assert_eq!(TeamRole::K9.mesh_code(), 8);
        assert_eq!(
            TeamColor::from_tak_name("darkblue"),
            Some(TeamColor::DarkBlue)
        );
        assert_eq!(TeamColor::from_mesh_code(0), None);
        assert_eq!(
            TeamGroup::from_tak_names("?", "Medic"),
            TeamGroup {
                team: TeamColor::Cyan,
                role: TeamRole::Medic
            }
        );
    }

    #[test]
    fn marker_affiliation_cot_types() {
        for a in MarkerAffiliation::ALL {
            assert_eq!(MarkerAffiliation::from_cot_type(a.cot_type()), Some(a));
        }
        assert_eq!(
            MarkerAffiliation::from_cot_type("a-h-G-U-C-I"),
            Some(MarkerAffiliation::Hostile)
        );
        assert_eq!(MarkerAffiliation::from_cot_type("b-m-p-s-m"), None);
    }
}
