//! 緊急求救 ↔ CoT（ADR-027），依公開協定與實機錄製的 TAK 格式。
//!
//! 發出：類型 `b-a-o-tbl`／`b-a-o-pan`／`b-a-o-opn`／`b-a-g`／`b-a-o-c`，uid「發出者-9-1-1」，
//! detail 帶 `link relation="p-p"`（發出者）、`contact callsign="呼號-Alert"`、
//! `<emergency type="911 Alert">呼號</emergency>`。取消：類型 `b-a-o-can`，同一個 uid，
//! `<emergency cancel="true">呼號</emergency>`。

use chrono::{DateTime, Utc};
use nextak_model::emergency::{EmergencyAlert, EmergencyKind, EMERGENCY_CANCEL_TYPE};
use quick_xml::escape::escape;

use crate::cot::{detail_attr, detail_text, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;
use crate::mapping::DEFAULT_SELF_TYPE;

fn ms(ms: i64, name: &'static str) -> Result<DateTime<Utc>, CotError> {
    DateTime::<Utc>::from_timestamp_millis(ms).ok_or_else(|| CotError::InvalidValue {
        name,
        value: ms.to_string(),
    })
}

/// 警報 → CoT。
pub fn emergency_to_cot(a: &EmergencyAlert) -> Result<CotEvent, CotError> {
    if !a.is_valid() {
        return Err(CotError::InvalidValue {
            name: "emergency",
            value: format!("uid={} lat={} lon={}", a.uid, a.lat, a.lon),
        });
    }
    let time = ms(a.timestamp_ms, "time")?;
    let stale = ms(a.stale_ms, "stale")?;
    let callsign = escape(a.callsign.as_str());
    let emergency = if a.cancelled {
        format!("<emergency cancel=\"true\">{callsign}</emergency>")
    } else {
        format!(
            "<emergency type=\"{}\">{callsign}</emergency>",
            a.kind.tak_label()
        )
    };
    let detail = format!(
        "<link uid=\"{}\" type=\"{DEFAULT_SELF_TYPE}\" relation=\"p-p\"/><contact callsign=\"{callsign}-Alert\"/>{emergency}",
        escape(a.author_uid.as_str()),
    );
    Ok(CotEvent {
        version: "2.0".into(),
        uid: a.uid.clone(),
        cot_type: if a.cancelled {
            EMERGENCY_CANCEL_TYPE.into()
        } else {
            a.kind.cot_type().into()
        },
        how: "m-g".into(),
        time,
        start: time,
        stale,
        point: CotPoint {
            lat: a.lat,
            lon: a.lon,
            hae: UNKNOWN_ERROR,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: detail,
    })
}

/// CoT → 警報；不是警報類型時回傳 None。
pub fn cot_emergency(e: &CotEvent) -> Option<EmergencyAlert> {
    let cancelled = e.cot_type == EMERGENCY_CANCEL_TYPE
        || detail_attr(&e.detail_xml, b"emergency", b"cancel").as_deref() == Some("true");
    let kind = EmergencyKind::from_cot_type(&e.cot_type)
        .or_else(|| {
            detail_attr(&e.detail_xml, b"emergency", b"type")
                .and_then(|t| EmergencyKind::from_tak_label(&t))
        })
        .or(cancelled.then_some(EmergencyKind::Alert911))?;
    if !cancelled && EmergencyKind::from_cot_type(&e.cot_type).is_none() {
        return None;
    }
    let author_uid = detail_attr(&e.detail_xml, b"link", b"uid")
        .filter(|u| !u.is_empty())
        .unwrap_or_else(|| e.uid.trim_end_matches("-9-1-1").to_string());
    let callsign = detail_text(&e.detail_xml, b"emergency")
        .filter(|c| !c.trim().is_empty())
        .or_else(|| {
            detail_attr(&e.detail_xml, b"contact", b"callsign")
                .map(|c| c.trim_end_matches("-Alert").to_string())
        })
        .unwrap_or_else(|| author_uid.clone());
    Some(EmergencyAlert {
        uid: e.uid.clone(),
        author_uid,
        callsign,
        kind,
        cancelled,
        lat: e.point.lat,
        lon: e.point.lon,
        timestamp_ms: e.time.timestamp_millis(),
        stale_ms: e.stale.timestamp_millis(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn alert(cancelled: bool) -> EmergencyAlert {
        EmergencyAlert {
            uid: "NEXTAK-1-9-1-1".into(),
            author_uid: "NEXTAK-1".into(),
            callsign: "ALPHA".into(),
            kind: EmergencyKind::InContact,
            cancelled,
            lat: 25.03,
            lon: 121.56,
            timestamp_ms: 1_765_900_000_000,
            stale_ms: 1_765_900_120_000,
        }
    }

    #[test]
    fn round_trip_alert_and_cancel() {
        let a = alert(false);
        let cot = emergency_to_cot(&a).unwrap();
        assert_eq!(cot.cot_type, "b-a-o-opn");
        let xml = cot.to_xml();
        assert!(xml.contains("<emergency type=\"Troops In Contact\">ALPHA</emergency>"));
        assert!(xml.contains("callsign=\"ALPHA-Alert\""));
        assert_eq!(cot_emergency(&CotEvent::from_xml(&xml).unwrap()), Some(a));

        let c = alert(true);
        let cot = emergency_to_cot(&c).unwrap();
        assert_eq!(cot.cot_type, "b-a-o-can");
        let back = cot_emergency(&CotEvent::from_xml(&cot.to_xml()).unwrap()).unwrap();
        assert!(back.cancelled);
        assert_eq!(back.uid, c.uid);
        assert_eq!(back.author_uid, "NEXTAK-1");
    }

    #[test]
    fn parses_atak_alert() {
        // ATAK 格式：沒有 link 時由 uid 推回發出者。
        let xml = r#"<event version="2.0" uid="ANDROID-abc-9-1-1" type="b-a-o-tbl" how="m-g" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2026-01-01T00:00:10Z"><point lat="25.0" lon="121.5" hae="0" ce="10" le="9999999"/><detail><contact callsign="MAO-S24-Alert"/><emergency type="911 Alert">MAO-S24</emergency></detail></event>"#;
        let a = cot_emergency(&CotEvent::from_xml(xml).unwrap()).unwrap();
        assert_eq!(a.kind, EmergencyKind::Alert911);
        assert_eq!(a.author_uid, "ANDROID-abc");
        assert_eq!(a.callsign, "MAO-S24");
        assert!(!a.cancelled);

        let other = xml.replace("b-a-o-tbl", "a-f-G");
        assert!(cot_emergency(&CotEvent::from_xml(&other).unwrap()).is_none());
    }
}
