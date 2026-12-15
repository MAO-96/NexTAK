//! CoT ↔ NexTAK 自有模型的映射。其他模組只透過這裡接觸 CoT（ADR-008）。

use chrono::{DateTime, Utc};
use nextak_model::PositionReport;
use quick_xml::escape::escape;

use crate::cot::{CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;

/// 自己位置回報預設使用的 CoT 類型：友軍、地面、單位、戰鬥。
pub const DEFAULT_SELF_TYPE: &str = "a-f-G-U-C";
/// 機器 GPS 產生。
pub const HOW_MACHINE_GPS: &str = "m-g";

/// 經 TAK Server 串流連線時，`<contact>` 的 endpoint 值。
pub const CONTACT_ENDPOINT_SERVER_STREAM: &str = "*:-1:stcp";

/// 位置回報 → CoT 事件。
pub fn position_to_cot(p: &PositionReport) -> Result<CotEvent, CotError> {
    if !p.is_valid() {
        return Err(CotError::InvalidValue {
            name: "position",
            value: format!(
                "lat={} lon={} time={} stale={}",
                p.lat, p.lon, p.timestamp_ms, p.stale_ms
            ),
        });
    }
    if p.uid.is_empty() {
        return Err(CotError::InvalidValue {
            name: "uid",
            value: String::new(),
        });
    }
    let time = millis_to_time(p.timestamp_ms, "time")?;
    let stale = millis_to_time(p.stale_ms, "stale")?;
    Ok(CotEvent {
        version: "2.0".into(),
        uid: p.uid.clone(),
        cot_type: DEFAULT_SELF_TYPE.into(),
        how: HOW_MACHINE_GPS.into(),
        time,
        start: time,
        stale,
        point: CotPoint {
            lat: p.lat,
            lon: p.lon,
            hae: p.hae_m.unwrap_or(UNKNOWN_ERROR),
            ce: p.accuracy_m.unwrap_or(UNKNOWN_ERROR),
            le: UNKNOWN_ERROR,
        },
        // endpoint `*:-1:stcp`：表示「經伺服器串流連線聯絡我」。ATAK 依此決定私訊的投遞方式，
        // 缺少時私訊回覆可能送不到（2026-12-14 實測推論，見 TAK-COMPATIBILITY.md §4）。
        detail_xml: format!(
            "<contact callsign=\"{}\" endpoint=\"{}\"/>",
            escape(&p.callsign),
            CONTACT_ENDPOINT_SERVER_STREAM
        ),
    })
}

/// CoT 事件 → 位置回報。沒有呼號時以 uid 代替。
pub fn cot_to_position(e: &CotEvent) -> PositionReport {
    PositionReport {
        uid: e.uid.clone(),
        callsign: e.callsign().unwrap_or_else(|| e.uid.clone()),
        lat: e.point.lat,
        lon: e.point.lon,
        hae_m: known(e.point.hae),
        accuracy_m: known(e.point.ce),
        timestamp_ms: e.time.timestamp_millis(),
        stale_ms: e.stale.timestamp_millis(),
    }
}

fn known(v: f64) -> Option<f64> {
    if v >= UNKNOWN_ERROR {
        None
    } else {
        Some(v)
    }
}

fn millis_to_time(ms: i64, name: &'static str) -> Result<DateTime<Utc>, CotError> {
    DateTime::<Utc>::from_timestamp_millis(ms).ok_or_else(|| CotError::InvalidValue {
        name,
        value: ms.to_string(),
    })
}
