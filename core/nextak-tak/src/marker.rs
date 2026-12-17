//! 使用者放的地圖標記（CoT `a-f-G`、`a-h-G`、`a-n-G`、`a-u-G`）↔ [`MapMarker`]。
//!
//! detail 帶 `contact callsign`（標記名稱）、`remarks`、`archive`（TAK 用戶端保留標記）、
//! `link relation="p-p"`（建立者）。修改時以同一個 uid 再送一次，刪除用
//! [`crate::route::delete_cot`]。

use chrono::{DateTime, Utc};
use nextak_model::MapMarker;
use quick_xml::escape::escape;

use crate::cot::{CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;
use crate::mapping::DEFAULT_SELF_TYPE;

/// 使用者在地圖上手動放置。
pub const HOW_HUMAN: &str = "h-g-i-g-o";

fn ms_to_time(ms: i64, name: &'static str) -> Result<DateTime<Utc>, CotError> {
    DateTime::<Utc>::from_timestamp_millis(ms).ok_or_else(|| CotError::InvalidValue {
        name,
        value: ms.to_string(),
    })
}

/// 標記 → CoT 事件。
pub fn marker_to_cot(m: &MapMarker) -> Result<CotEvent, CotError> {
    if !m.is_valid() {
        return Err(CotError::InvalidValue {
            name: "marker",
            value: format!(
                "uid={} lat={} lon={} time={} stale={}",
                m.uid, m.lat, m.lon, m.timestamp_ms, m.stale_ms
            ),
        });
    }
    let time = ms_to_time(m.timestamp_ms, "time")?;
    let stale = ms_to_time(m.stale_ms, "stale")?;
    let mut d = format!(
        "<contact callsign=\"{}\"/><archive/><precisionlocation altsrc=\"???\"/>",
        escape(m.name.as_str())
    );
    if !m.creator_uid.is_empty() {
        d.push_str(&format!(
            "<link uid=\"{}\" production_time=\"{}\" type=\"{DEFAULT_SELF_TYPE}\" parent_callsign=\"{}\" relation=\"p-p\"/>",
            escape(m.creator_uid.as_str()),
            crate::cot::format_time(&time),
            escape(m.creator_callsign.as_str()),
        ));
    }
    d.push_str(&format!(
        "<remarks>{}</remarks>",
        escape(m.remarks.as_str())
    ));
    Ok(CotEvent {
        version: "2.0".into(),
        uid: m.uid.clone(),
        cot_type: m.affiliation.cot_type().into(),
        how: HOW_HUMAN.into(),
        time,
        start: time,
        stale,
        point: CotPoint {
            lat: m.lat,
            lon: m.lon,
            hae: UNKNOWN_ERROR,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: d,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::cot::{detail_attr, detail_text};
    use nextak_model::MarkerAffiliation;

    fn marker() -> MapMarker {
        MapMarker {
            uid: "NEXTAK-MARKER-1".into(),
            name: "OP <North> & 1".into(),
            affiliation: MarkerAffiliation::Hostile,
            lat: 23.5,
            lon: 120.9,
            remarks: "2 vehicles".into(),
            creator_uid: "NEXTAK-0000000000000001".into(),
            creator_callsign: "ALPHA".into(),
            timestamp_ms: 1_767_225_600_000,
            stale_ms: 1_767_225_600_000 + 86_400_000,
        }
    }

    #[test]
    fn marker_roundtrips_through_xml() {
        let e = marker_to_cot(&marker()).unwrap();
        let back = CotEvent::from_xml(&e.to_xml()).unwrap();
        assert_eq!(back.cot_type, "a-h-G");
        assert_eq!(back.how, HOW_HUMAN);
        assert_eq!(back.callsign().as_deref(), Some("OP <North> & 1"));
        assert_eq!(
            detail_text(&back.detail_xml, b"remarks").as_deref(),
            Some("2 vehicles")
        );
        assert_eq!(
            detail_attr(&back.detail_xml, b"link", b"parent_callsign").as_deref(),
            Some("ALPHA")
        );
        assert!(back.detail_xml.contains("<archive/>"));
        assert!((back.point.lat - 23.5).abs() < 1e-7);
    }

    #[test]
    fn invalid_marker_is_rejected() {
        let mut m = marker();
        m.lat = 91.0;
        assert_eq!(marker_to_cot(&m).unwrap_err().code(), "COT_INVALID_VALUE");
    }
}
