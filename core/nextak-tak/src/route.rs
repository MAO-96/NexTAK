//! 分享路線（CoT `b-m-r`）與刪除（`t-x-d-d`）↔ [`SharedRoute`]。
//!
//! 路線事件的格式依 TAK 用戶端的公開路線格式：每個路線點是一個 `<link>`（起終點為
//! `b-m-p-w` 航點，中間為 `b-m-p-c` 控制點），`<link_attr>` 帶移動方式。NexTAK 另加
//! `<__nextak_nav>` 記錄預計抵達時間與剩餘距離；其他 TAK 用戶端會忽略它，改看 `<remarks>`。

use chrono::{DateTime, Utc};
use nextak_model::{parse_route_progress_remarks, route_progress_remarks, SharedRoute, TravelMode};
use quick_xml::escape::escape;
use quick_xml::events::Event;
use quick_xml::Reader;

use crate::cot::{detail_attr, detail_text, format_time, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;

/// 路線的 CoT 類型。
pub const ROUTE_TYPE: &str = "b-m-r";
/// 刪除事件的 CoT 類型。
pub const DELETE_TYPE: &str = "t-x-d-d";
/// 經 TAK Server 分享時最多送出的路線點數。
pub const MAX_TAK_POINTS: usize = 100;
/// 路線線條顏色（ARGB，藍色）。
const ROUTE_COLOR: i32 = -16_776_961;

fn ms_to_time(ms: i64) -> DateTime<Utc> {
    DateTime::from_timestamp_millis(ms).unwrap_or_else(Utc::now)
}

fn method(mode: TravelMode) -> (&'static str, &'static str) {
    match mode {
        TravelMode::Drive => ("Driving", "Vehicle"),
        TravelMode::Walk => ("Walking", "On Foot"),
    }
}

/// 分享路線 → CoT 事件。
pub fn route_to_cot(r: &SharedRoute) -> Result<CotEvent, CotError> {
    if r.points.len() < 2 {
        return Err(CotError::InvalidValue {
            name: "points",
            value: r.points.len().to_string(),
        });
    }
    if r.points
        .iter()
        .any(|(la, lo)| !la.is_finite() || !lo.is_finite() || la.abs() > 90.0 || lo.abs() > 180.0)
    {
        return Err(CotError::InvalidValue {
            name: "points",
            value: "out of range".into(),
        });
    }
    let (m, kind) = method(r.mode);
    let name = escape(r.name.as_str());
    let mut d = String::with_capacity(160 * r.points.len() + 512);
    let last = r.points.len() - 1;
    for (i, (lat, lon)) in r.points.iter().enumerate() {
        let (ty, cs) = if i == 0 {
            ("b-m-p-w", format!("{name} SP"))
        } else if i == last {
            ("b-m-p-w", format!("{name} DP"))
        } else {
            ("b-m-p-c", String::new())
        };
        d.push_str(&format!(
            "<link uid=\"{}.{}\" callsign=\"{}\" type=\"{}\" point=\"{:.7},{:.7}\" remarks=\"\" relation=\"c\"/>",
            escape(r.uid.as_str()),
            i,
            cs,
            ty,
            lat,
            lon
        ));
    }
    d.push_str(&format!(
        "<link_attr planningmethod=\"Infil\" color=\"{ROUTE_COLOR}\" method=\"{m}\" prefix=\"CP\" type=\"{kind}\" stroke=\"3\" direction=\"Infil\" routetype=\"Primary\" order=\"Ascending Check Points\"/>"
    ));
    d.push_str(&format!(
        "<strokeColor value=\"{ROUTE_COLOR}\"/><strokeWeight value=\"3.0\"/><__routeinfo><__navcues/></__routeinfo>"
    ));
    d.push_str(&format!("<contact callsign=\"{name}\"/>"));
    if !r.owner_uid.is_empty() {
        d.push_str(&format!(
            "<creator uid=\"{}\" callsign=\"{}\" time=\"{}\" type=\"a-f-G-U-C\"/>",
            escape(r.owner_uid.as_str()),
            escape(r.owner_callsign.as_str()),
            format_time(&ms_to_time(r.timestamp_ms))
        ));
    }
    let remarks = route_progress_remarks(r.eta_ms, r.remaining_m);
    d.push_str(&format!("<remarks>{}</remarks>", escape(remarks.as_str())));
    let mut nav = String::from("<__nextak_nav");
    if let Some(e) = r.eta_ms {
        nav.push_str(&format!(" eta=\"{e}\""));
    }
    if let Some(m) = r.remaining_m.filter(|m| m.is_finite()) {
        nav.push_str(&format!(" remaining_m=\"{}\"", m.round() as i64));
    }
    nav.push_str(&format!(
        " mode=\"{}\"/>",
        match r.mode {
            TravelMode::Drive => "drive",
            TravelMode::Walk => "walk",
        }
    ));
    d.push_str(&nav);
    d.push_str("<labels_on value=\"false\"/><color value=\"-16776961\"/>");
    let (lat, lon) = r.points[0];
    Ok(CotEvent {
        version: "2.0".into(),
        uid: r.uid.clone(),
        cot_type: ROUTE_TYPE.into(),
        how: "h-e".into(),
        time: ms_to_time(r.timestamp_ms),
        start: ms_to_time(r.timestamp_ms),
        stale: ms_to_time(r.stale_ms.max(r.timestamp_ms)),
        point: CotPoint {
            lat,
            lon,
            hae: UNKNOWN_ERROR,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: d,
    })
}

/// CoT `b-m-r` → 分享路線。不是路線或少於兩個點時回傳 None。
pub fn cot_to_route(e: &CotEvent) -> Option<SharedRoute> {
    if e.cot_type != ROUTE_TYPE {
        return None;
    }
    let mut points = Vec::new();
    let mut mode = TravelMode::Walk;
    let mut reader = Reader::from_str(&e.detail_xml);
    loop {
        match reader.read_event().ok()? {
            Event::Start(x) | Event::Empty(x) => match x.name().as_ref() {
                b"link" => {
                    let mut ty = None;
                    let mut point = None;
                    for a in x.attributes().flatten() {
                        let v = a.unescape_value().ok()?.into_owned();
                        match a.key.as_ref() {
                            b"type" => ty = Some(v),
                            b"point" => point = Some(v),
                            _ => {}
                        }
                    }
                    if ty.as_deref().is_some_and(|t| t.starts_with("b-m-p-")) {
                        if let Some(p) = point.as_deref().and_then(parse_point) {
                            points.push(p);
                        }
                    }
                }
                b"link_attr" => {
                    for a in x.attributes().flatten() {
                        if a.key.as_ref() == b"method" {
                            let v = a.unescape_value().ok()?;
                            mode = if v.eq_ignore_ascii_case("Driving") {
                                TravelMode::Drive
                            } else {
                                TravelMode::Walk
                            };
                        }
                    }
                }
                _ => {}
            },
            Event::Eof => break,
            _ => {}
        }
    }
    if points.len() < 2 {
        return None;
    }
    let now = e.time.timestamp_millis();
    let remarks = detail_text(&e.detail_xml, b"remarks").unwrap_or_default();
    let (r_eta, r_rem) = parse_route_progress_remarks(&remarks, now);
    let eta_ms = detail_attr(&e.detail_xml, b"__nextak_nav", b"eta")
        .and_then(|v| v.parse().ok())
        .or(r_eta);
    let remaining_m = detail_attr(&e.detail_xml, b"__nextak_nav", b"remaining_m")
        .and_then(|v| v.parse().ok())
        .or(r_rem);
    Some(SharedRoute {
        uid: e.uid.clone(),
        name: e.callsign().unwrap_or_default(),
        owner_uid: detail_attr(&e.detail_xml, b"creator", b"uid").unwrap_or_default(),
        owner_callsign: detail_attr(&e.detail_xml, b"creator", b"callsign").unwrap_or_default(),
        mode,
        points,
        eta_ms,
        remaining_m,
        timestamp_ms: now,
        stale_ms: e.stale.timestamp_millis(),
    })
}

pub(crate) fn parse_point(s: &str) -> Option<(f64, f64)> {
    let mut it = s.split(',');
    let lat: f64 = it.next()?.trim().parse().ok()?;
    let lon: f64 = it.next()?.trim().parse().ok()?;
    (lat.is_finite() && lon.is_finite() && lat.abs() <= 90.0 && lon.abs() <= 180.0)
        .then_some((lat, lon))
}

/// 刪除事件：要求 TAK 用戶端移除 `target_uid`（例如抵達後撤除路線）。
pub fn delete_cot(own_uid: &str, target_uid: &str, target_type: &str, now_ms: i64) -> CotEvent {
    let now = ms_to_time(now_ms);
    CotEvent {
        version: "2.0".into(),
        uid: format!("{own_uid}-del-{target_uid}"),
        cot_type: DELETE_TYPE.into(),
        how: "h-g-i-g-o".into(),
        time: now,
        start: now,
        stale: now + chrono::Duration::seconds(20),
        point: CotPoint {
            lat: 0.0,
            lon: 0.0,
            hae: 0.0,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: format!(
            "<link uid=\"{}\" relation=\"none\" type=\"{}\"/><__forcedelete/>",
            escape(target_uid),
            escape(target_type)
        ),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> SharedRoute {
        SharedRoute {
            uid: "NEXTAK-ROUTE-1".into(),
            name: "ALPHA → OBJ".into(),
            owner_uid: "NEXTAK-0123".into(),
            owner_callsign: "ALPHA".into(),
            mode: TravelMode::Drive,
            points: vec![(25.0, 121.5), (25.01, 121.51), (25.02, 121.5)],
            eta_ms: Some(1_767_274_920_000),
            remaining_m: Some(3240.0),
            timestamp_ms: 1_767_273_000_000,
            stale_ms: 1_767_276_000_000,
        }
    }

    #[test]
    fn roundtrip_through_xml() {
        let r = sample();
        let xml = route_to_cot(&r).unwrap().to_xml();
        assert!(xml.contains("type=\"b-m-r\""));
        assert!(xml.contains("method=\"Driving\""));
        assert!(xml.contains("type=\"b-m-p-c\""));
        assert!(xml.contains("<remarks>ETA 13:42Z, 3.2 km left</remarks>"));
        let back = cot_to_route(&CotEvent::from_xml(&xml).unwrap()).unwrap();
        assert_eq!(back.points.len(), 3);
        assert!((back.points[1].0 - 25.01).abs() < 1e-7);
        assert_eq!(back.name, r.name);
        assert_eq!(back.owner_uid, r.owner_uid);
        assert_eq!(back.owner_callsign, "ALPHA");
        assert_eq!(back.mode, TravelMode::Drive);
        assert_eq!(back.eta_ms, r.eta_ms);
        assert_eq!(back.remaining_m, Some(3240.0));
        assert_eq!(back.stale_ms, r.stale_ms);
    }

    /// TAK 用戶端畫的路線（沒有 NexTAK 欄位）：從 remarks 讀不到進度也能顯示。
    #[test]
    fn reads_plain_tak_route() {
        let xml = r#"<event version="2.0" uid="R-1" type="b-m-r" how="h-e" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2026-01-02T00:00:00Z"><point lat="25.0" lon="121.0" hae="0" ce="9999999" le="9999999"/><detail><link uid="w1" callsign="Route 1 SP" type="b-m-p-w" point="25.0,121.0" remarks="" relation="c"/><link uid="c1" callsign="CP1" type="b-m-p-c" point="25.001,121.001,0" relation="c"/><link uid="w2" type="b-m-p-w" point="25.002,121.0" relation="c"/><link_attr method="Walking" color="-1"/><contact callsign="Route 1"/><remarks></remarks></detail></event>"#;
        let r = cot_to_route(&CotEvent::from_xml(xml).unwrap()).unwrap();
        assert_eq!(r.points.len(), 3);
        assert_eq!(r.mode, TravelMode::Walk);
        assert_eq!(r.name, "Route 1");
        assert_eq!(r.eta_ms, None);
    }

    #[test]
    fn delete_event() {
        let e = delete_cot("ME", "NEXTAK-ROUTE-1", ROUTE_TYPE, 1_767_273_000_000);
        let xml = e.to_xml();
        assert!(xml.contains("type=\"t-x-d-d\""));
        assert!(xml.contains(
            "<link uid=\"NEXTAK-ROUTE-1\" relation=\"none\" type=\"b-m-r\"/><__forcedelete/>"
        ));
    }

    #[test]
    fn rejects_bad_routes() {
        let mut r = sample();
        r.points.truncate(1);
        assert!(route_to_cot(&r).is_err());
        let mut r = sample();
        r.points[1] = (f64::NAN, 0.0);
        assert!(route_to_cot(&r).is_err());
    }
}
