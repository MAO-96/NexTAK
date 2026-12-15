//! NexTAK 自有領域模型。
//!
//! 規則（AGENTS.md §7）：本 crate 不得依賴 CoT、TAK 或 MapLibre 型別。
//! Phase 0 只有位置回報與聊天訊息；完整的事件溯源模型（ADR-007）在 Phase 1 建立。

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
}

/// 地圖上一個單位的種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum UnitKind {
    /// 有通訊端點的人員或裝置（可私訊）。
    Contact,
    /// 地圖標記或其他物件。
    Marker,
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
}
