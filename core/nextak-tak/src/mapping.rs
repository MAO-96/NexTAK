//! CoT ↔ NexTAK 自有模型的映射。其他模組只透過這裡接觸 CoT（ADR-008）。

use chrono::{DateTime, Utc};
use nextak_model::{PositionReport, TeamGroup};
use quick_xml::escape::escape;

use crate::cot::{detail_attr, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;

/// 自己位置回報預設使用的 CoT 類型：友軍、地面、單位、戰鬥。
pub const DEFAULT_SELF_TYPE: &str = "a-f-G-U-C";
/// 機器 GPS 產生。
pub const HOW_MACHINE_GPS: &str = "m-g";

/// 經 TAK Server 串流連線時，`<contact>` 的 endpoint 值。
pub const CONTACT_ENDPOINT_SERVER_STREAM: &str = "*:-1:stcp";

/// `<takv platform>`：TAK 用戶端以此顯示對方使用的 App。
pub const TAKV_PLATFORM: &str = "NexTAK";

/// 移動方向與速度（由連續兩次定位推算）。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Track {
    /// 真北方位角，度（0–360）。
    pub course_deg: f64,
    /// 速度，公尺／秒。
    pub speed_mps: f64,
}

/// 由前後兩筆位置推算移動方向與速度。時間沒有前進時回傳 None；
/// 移動距離小於 1 公尺時視為靜止（速度 0，方向沿用 `last_course`）。
pub fn track_between(
    prev: &PositionReport,
    cur: &PositionReport,
    last_course: f64,
) -> Option<Track> {
    let dt = (cur.timestamp_ms - prev.timestamp_ms) as f64 / 1000.0;
    if dt <= 0.0 {
        return None;
    }
    const R: f64 = 6_371_008.8;
    let (la1, la2) = (prev.lat.to_radians(), cur.lat.to_radians());
    let dla = la2 - la1;
    let dlo = (cur.lon - prev.lon).to_radians();
    let a = (dla / 2.0).sin().powi(2) + la1.cos() * la2.cos() * (dlo / 2.0).sin().powi(2);
    let dist = 2.0 * R * a.sqrt().asin();
    if dist < 1.0 {
        return Some(Track {
            course_deg: last_course,
            speed_mps: 0.0,
        });
    }
    let y = dlo.sin() * la2.cos();
    let x = la1.cos() * la2.sin() - la1.sin() * la2.cos() * dlo.cos();
    let course = (y.atan2(x).to_degrees() + 360.0) % 360.0;
    Some(Track {
        course_deg: course,
        speed_mps: dist / dt,
    })
}

/// 位置回報 → CoT 事件（不含移動方向與速度）。
pub fn position_to_cot(p: &PositionReport) -> Result<CotEvent, CotError> {
    position_to_cot_with(p, None, TeamGroup::default())
}

/// 位置回報 → CoT 事件。detail 帶齊 TAK 用戶端判定「使用者」所需的欄位：
/// `takv`、`contact`（含 endpoint）、`uid Droid`、`precisionlocation`、`__group`、`track`。
///
/// `group` 是自己的隊伍色與職務：ATAK 依 `<__group>` 把對方畫成「使用者」（隊伍色圓點、
/// 列入聯絡人），沒有時只畫成一般單位符號。
pub fn position_to_cot_with(
    p: &PositionReport,
    track: Option<Track>,
    group: TeamGroup,
) -> Result<CotEvent, CotError> {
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
        detail_xml: self_detail(p, track, group),
    })
}

fn self_detail(p: &PositionReport, track: Option<Track>, group: TeamGroup) -> String {
    let callsign = escape(&p.callsign);
    let altsrc = if p.hae_m.is_some() { "GPS" } else { "???" };
    // endpoint `*:-1:stcp`：表示「經伺服器串流連線聯絡我」。ATAK 依此決定私訊的投遞方式，
    // 缺少時私訊回覆可能送不到（2026-12-14 實測推論，見 TAK-COMPATIBILITY.md §4）。
    let mut d = format!(
        "<takv platform=\"{TAKV_PLATFORM}\" version=\"{}\" os=\"{}\"/>\
<contact callsign=\"{callsign}\" endpoint=\"{CONTACT_ENDPOINT_SERVER_STREAM}\"/>\
<uid Droid=\"{callsign}\"/>\
<precisionlocation geopointsrc=\"GPS\" altsrc=\"{altsrc}\"/>\
<__group name=\"{}\" role=\"{}\"/>",
        env!("CARGO_PKG_VERSION"),
        std::env::consts::OS,
        group.team.tak_name(),
        group.role.tak_name(),
    );
    if let Some(b) = p.battery {
        d.push_str(&format!("<status battery=\"{b}\"/>"));
    }
    if let Some(t) = track {
        d.push_str(&format!(
            "<track course=\"{:.1}\" speed=\"{:.2}\"/>",
            t.course_deg, t.speed_mps
        ));
    }
    d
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
        battery: detail_attr(&e.detail_xml, b"status", b"battery")
            .and_then(|b| b.trim().parse().ok())
            .filter(|b| *b <= 100),
        timestamp_ms: e.time.timestamp_millis(),
        stale_ms: e.stale.timestamp_millis(),
    }
}

/// 對方的隊伍色與職務（`<__group name role>`）；沒有 `__group` 或顏色不認得時為 None。
/// 職務不認得時用預設的 Team Member。
pub fn cot_group(e: &CotEvent) -> Option<TeamGroup> {
    let team = detail_attr(&e.detail_xml, b"__group", b"name")?;
    let role = detail_attr(&e.detail_xml, b"__group", b"role").unwrap_or_default();
    Some(TeamGroup {
        team: nextak_model::TeamColor::from_tak_name(&team)?,
        role: nextak_model::TeamRole::from_tak_name(&role).unwrap_or_default(),
    })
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
