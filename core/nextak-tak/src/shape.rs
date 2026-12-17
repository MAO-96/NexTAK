//! 使用者畫的圖形（CoT `u-d-f`、`u-d-r`、`u-d-c-c`）↔ [`MapShape`]（ROADMAP 1.14）。
//!
//! 格式依 TAK 用戶端的公開繪圖格式：
//! - 線與多邊形 `u-d-f`：每個頂點一個 `<link point="lat,lon"/>`；封閉的多邊形最後重複第一點。
//! - 矩形 `u-d-r`：四個角的 `<link point>`。
//! - 圓形 `u-d-c-c`：事件 point 為圓心，`<shape><ellipse major minor angle/>` 為半徑（公尺），
//!   另附 KML 樣式。
//!
//! 顏色以 `<strokeColor value>`、`<fillColor value>`（有號 32 位元 ARGB）表示。封閉圖形一律帶
//! `<fillColor>`（不填色時透明度為 0），`u-d-f` 以「有 `<fillColor>` 且最後一點等於第一點」判斷為
//! 多邊形；折線沒有 `<fillColor>`。修改時以同一個 uid 再送一次，刪除用 [`crate::route::delete_cot`]。

use chrono::{DateTime, Utc};
use nextak_model::shape::{MapShape, ShapeKind, MAX_CIRCLE_RADIUS_M, MAX_SHAPE_POINTS};
use quick_xml::escape::escape;
use quick_xml::events::Event;
use quick_xml::Reader;

use crate::cot::{detail_attr, detail_text, format_time, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;
use crate::mapping::DEFAULT_SELF_TYPE;
use crate::marker::HOW_HUMAN;
use crate::route::parse_point;

/// 是否為圖形的 CoT 類型（收到時交給 [`cot_to_shape`]）。
pub fn is_shape_type(t: &str) -> bool {
    matches!(t, "u-d-f" | "u-d-p" | "u-d-r" | "u-d-c-c")
}

fn ms_to_time(ms: i64, name: &'static str) -> Result<DateTime<Utc>, CotError> {
    DateTime::<Utc>::from_timestamp_millis(ms).ok_or_else(|| CotError::InvalidValue {
        name,
        value: ms.to_string(),
    })
}

/// ARGB → KML 顏色（aabbggrr）。
fn kml_color(argb: u32) -> String {
    let a = argb >> 24;
    let r = (argb >> 16) & 0xFF;
    let g = (argb >> 8) & 0xFF;
    let b = argb & 0xFF;
    format!("{a:02x}{b:02x}{g:02x}{r:02x}")
}

/// 圖形 → CoT 事件。
pub fn shape_to_cot(s: &MapShape) -> Result<CotEvent, CotError> {
    if !s.is_valid() {
        return Err(CotError::InvalidValue {
            name: "shape",
            value: format!("uid={} kind={:?} points={}", s.uid, s.kind, s.points.len()),
        });
    }
    let time = ms_to_time(s.timestamp_ms, "time")?;
    let stale = ms_to_time(s.stale_ms, "stale")?;
    let mut d = String::with_capacity(64 * s.points.len() + 512);
    match s.kind {
        ShapeKind::Polyline | ShapeKind::Polygon | ShapeKind::Rectangle => {
            for (lat, lon) in &s.points {
                d.push_str(&format!("<link point=\"{lat:.7},{lon:.7}\"/>"));
            }
            if s.kind == ShapeKind::Polygon {
                let (lat, lon) = s.points[0];
                d.push_str(&format!("<link point=\"{lat:.7},{lon:.7}\"/>"));
            }
        }
        ShapeKind::Circle => {
            let r = s.radius_m;
            d.push_str(&format!(
                "<shape><ellipse major=\"{r:.1}\" minor=\"{r:.1}\" angle=\"360\"/>\
                 <link uid=\"{}.Style\" type=\"b-x-KmlStyle\" relation=\"p-c\"><Style>\
                 <LineStyle><color>{}</color><width>{:.1}</width></LineStyle>\
                 <PolyStyle><color>{}</color></PolyStyle></Style></link></shape>",
                escape(s.uid.as_str()),
                kml_color(s.stroke_argb),
                s.stroke_weight,
                kml_color(s.fill_argb.unwrap_or(0)),
            ));
        }
    }
    d.push_str(&format!(
        "<contact callsign=\"{}\"/>",
        escape(s.name.as_str())
    ));
    d.push_str(&format!(
        "<strokeColor value=\"{}\"/><strokeWeight value=\"{:.1}\"/>",
        s.stroke_argb as i32, s.stroke_weight
    ));
    if s.kind.is_closed() {
        // 封閉圖形一律帶 fillColor（不填色時為透明），接收端以此分辨封閉與否。
        let f = s.fill_argb.unwrap_or(0);
        d.push_str(&format!("<fillColor value=\"{}\"/>", f as i32));
    }
    if !s.creator_uid.is_empty() {
        d.push_str(&format!(
            "<creator uid=\"{}\" callsign=\"{}\" time=\"{}\" type=\"{DEFAULT_SELF_TYPE}\"/>",
            escape(s.creator_uid.as_str()),
            escape(s.creator_callsign.as_str()),
            format_time(&time),
        ));
    }
    d.push_str(&format!(
        "<remarks>{}</remarks><archive/><labels_on value=\"false\"/>",
        escape(s.remarks.as_str())
    ));
    let (lat, lon) = s.anchor();
    Ok(CotEvent {
        version: "2.0".into(),
        uid: s.uid.clone(),
        cot_type: s.kind.cot_type().into(),
        how: HOW_HUMAN.into(),
        time,
        start: time,
        stale,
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

/// 收到的點太多時平均抽樣（保留首尾）。
fn thin(points: Vec<(f64, f64)>, max: usize) -> Vec<(f64, f64)> {
    if points.len() <= max {
        return points;
    }
    let step = (points.len() - 1) as f64 / (max - 1) as f64;
    (0..max)
        .map(|i| points[((i as f64 * step).round() as usize).min(points.len() - 1)])
        .collect()
}

fn link_points(detail: &str) -> Option<Vec<(f64, f64)>> {
    let mut points = Vec::new();
    let mut reader = Reader::from_str(detail);
    loop {
        match reader.read_event().ok()? {
            Event::Start(x) | Event::Empty(x) if x.name().as_ref() == b"link" => {
                for a in x.attributes().flatten() {
                    if a.key.as_ref() == b"point" {
                        if let Some(p) = a.unescape_value().ok().as_deref().and_then(parse_point) {
                            points.push(p);
                        }
                    }
                }
            }
            Event::Eof => break,
            _ => {}
        }
    }
    Some(points)
}

fn same(a: (f64, f64), b: (f64, f64)) -> bool {
    (a.0 - b.0).abs() < 1e-7 && (a.1 - b.1).abs() < 1e-7
}

fn color(detail: &str, name: &[u8]) -> Option<u32> {
    detail_attr(detail, name, b"value")
        .and_then(|v| v.trim().parse::<i64>().ok())
        .map(|v| v as i32 as u32)
}

/// CoT 圖形 → [`MapShape`]。不是支援的圖形或資料不完整時回傳 None。
pub fn cot_to_shape(e: &CotEvent) -> Option<MapShape> {
    let t = e.cot_type.as_str();
    if !is_shape_type(t) {
        return None;
    }
    let (kind, points, radius_m) = if t == "u-d-c-c" {
        let major: f64 = detail_attr(&e.detail_xml, b"ellipse", b"major")?
            .trim()
            .parse()
            .ok()?;
        let minor: f64 = detail_attr(&e.detail_xml, b"ellipse", b"minor")
            .and_then(|v| v.trim().parse().ok())
            .unwrap_or(major);
        // 橢圓以平均半徑近似為圓。
        let r = (major + minor) / 2.0;
        if !(r.is_finite() && r > 0.0 && r <= MAX_CIRCLE_RADIUS_M) {
            return None;
        }
        (ShapeKind::Circle, vec![(e.point.lat, e.point.lon)], r)
    } else {
        let mut pts = link_points(&e.detail_xml)?;
        let kind = match t {
            "u-d-r" => {
                if pts.len() < 4 {
                    return None;
                }
                pts.truncate(4);
                ShapeKind::Rectangle
            }
            "u-d-p" => {
                if pts.len() > 1 && same(pts[0], pts[pts.len() - 1]) {
                    pts.pop();
                }
                ShapeKind::Polygon
            }
            _ => {
                let has_fill = detail_attr(&e.detail_xml, b"fillColor", b"value").is_some();
                if has_fill && pts.len() >= 4 && same(pts[0], pts[pts.len() - 1]) {
                    pts.pop();
                    ShapeKind::Polygon
                } else {
                    ShapeKind::Polyline
                }
            }
        };
        (kind, thin(pts, MAX_SHAPE_POINTS), 0.0)
    };
    let stroke_argb = color(&e.detail_xml, b"strokeColor").unwrap_or(0xFFFF_FFFF);
    let stroke_weight = detail_attr(&e.detail_xml, b"strokeWeight", b"value")
        .and_then(|v| v.trim().parse::<f64>().ok())
        .filter(|w| w.is_finite() && (0.0..=50.0).contains(w))
        .unwrap_or(3.0);
    // 透明度為 0 的填色視為不填色。
    let fill_argb = if kind.is_closed() {
        color(&e.detail_xml, b"fillColor").filter(|c| c >> 24 != 0)
    } else {
        None
    };
    let s = MapShape {
        uid: e.uid.clone(),
        name: e.callsign().unwrap_or_default(),
        kind,
        points,
        radius_m,
        stroke_argb,
        stroke_weight,
        fill_argb,
        remarks: detail_text(&e.detail_xml, b"remarks").unwrap_or_default(),
        creator_uid: detail_attr(&e.detail_xml, b"creator", b"uid").unwrap_or_default(),
        creator_callsign: detail_attr(&e.detail_xml, b"creator", b"callsign").unwrap_or_default(),
        timestamp_ms: e.time.timestamp_millis(),
        stale_ms: e.stale.timestamp_millis().max(e.time.timestamp_millis()),
    };
    s.is_valid().then_some(s)
}

#[cfg(test)]
mod tests {
    use super::*;
    use nextak_model::shape::DEFAULT_STROKE_ARGB;

    fn shape(kind: ShapeKind, points: Vec<(f64, f64)>) -> MapShape {
        MapShape {
            uid: "NEXTAK-SHP-1".into(),
            name: "AO <North>".into(),
            kind,
            points,
            radius_m: if kind == ShapeKind::Circle {
                300.0
            } else {
                0.0
            },
            stroke_argb: DEFAULT_STROKE_ARGB,
            stroke_weight: 3.0,
            fill_argb: Some(0x40FF_0000),
            remarks: "phase 1".into(),
            creator_uid: "NEXTAK-0000000000000001".into(),
            creator_callsign: "ALPHA".into(),
            timestamp_ms: 1_767_225_600_000,
            stale_ms: 1_767_225_600_000 + 86_400_000,
        }
    }

    fn roundtrip(s: &MapShape) -> MapShape {
        let xml = shape_to_cot(s).unwrap().to_xml();
        cot_to_shape(&CotEvent::from_xml(&xml).unwrap()).unwrap()
    }

    #[test]
    fn polygon_closes_with_first_point_and_comes_back() {
        let s = shape(
            ShapeKind::Polygon,
            vec![(23.0, 121.0), (23.01, 121.0), (23.01, 121.01)],
        );
        let e = shape_to_cot(&s).unwrap();
        assert_eq!(e.cot_type, "u-d-f");
        assert_eq!(e.detail_xml.matches("<link point=").count(), 4);
        assert!(e.detail_xml.contains("<fillColor value=\"1090453504\"/>"));
        assert!(e.detail_xml.contains("<strokeColor value=\"-5317\"/>"));
        let back = roundtrip(&s);
        assert_eq!(back.kind, ShapeKind::Polygon);
        assert_eq!(back.points.len(), 3);
        assert_eq!(back.name, "AO <North>");
        assert_eq!(back.fill_argb, Some(0x40FF_0000));
        assert_eq!(back.stroke_argb, DEFAULT_STROKE_ARGB);
        assert_eq!(back.creator_callsign, "ALPHA");
        assert_eq!(back.remarks, "phase 1");
    }

    #[test]
    fn unfilled_polygon_stays_closed() {
        let mut s = shape(
            ShapeKind::Polygon,
            vec![(23.0, 121.0), (23.01, 121.0), (23.01, 121.01)],
        );
        s.fill_argb = None;
        let e = shape_to_cot(&s).unwrap();
        assert!(e.detail_xml.contains("<fillColor value=\"0\"/>"));
        let back = roundtrip(&s);
        assert_eq!(back.kind, ShapeKind::Polygon);
        assert_eq!(back.fill_argb, None);
    }

    #[test]
    fn polyline_never_fills() {
        let s = shape(ShapeKind::Polyline, vec![(23.0, 121.0), (23.01, 121.0)]);
        let e = shape_to_cot(&s).unwrap();
        assert!(!e.detail_xml.contains("fillColor"));
        let back = roundtrip(&s);
        assert_eq!(back.kind, ShapeKind::Polyline);
        assert_eq!(back.fill_argb, None);
    }

    #[test]
    fn rectangle_and_circle() {
        let r = shape(
            ShapeKind::Rectangle,
            vec![(23.1, 121.0), (23.1, 121.1), (23.0, 121.1), (23.0, 121.0)],
        );
        assert_eq!(shape_to_cot(&r).unwrap().cot_type, "u-d-r");
        assert_eq!(roundtrip(&r).points, r.points);
        let c = shape(ShapeKind::Circle, vec![(23.5, 120.9)]);
        let e = shape_to_cot(&c).unwrap();
        assert_eq!(e.cot_type, "u-d-c-c");
        assert!(e.detail_xml.contains("<ellipse major=\"300.0\""));
        assert!(e.detail_xml.contains("<LineStyle><color>ff3bebff</color>"));
        assert!(e.detail_xml.contains("<PolyStyle><color>400000ff</color>"));
        let back = roundtrip(&c);
        assert_eq!(back.kind, ShapeKind::Circle);
        assert!((back.radius_m - 300.0).abs() < 1e-6);
        assert!((back.points[0].0 - 23.5).abs() < 1e-7);
    }

    #[test]
    fn kml_color_is_abgr() {
        assert_eq!(kml_color(0x80FF_0000), "800000ff");
    }

    #[test]
    fn foreign_shapes_parse() {
        let xml = r#"<event version="2.0" uid="u-1" type="u-d-f" how="h-e" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2026-01-02T00:00:00Z"><point lat="0" lon="0" hae="0" ce="9999999" le="9999999"/><detail><link point="1.0,2.0"/><link point="1.5,2.5"/><link point="2.0,2.0"/><link point="1.0,2.0"/><strokeColor value="-1"/><contact callsign="Shape 1"/></detail></event>"#;
        let s = cot_to_shape(&CotEvent::from_xml(xml).unwrap()).unwrap();
        assert_eq!(s.kind, ShapeKind::Polyline);
        assert_eq!(s.points.len(), 4);
        assert_eq!(s.stroke_argb, 0xFFFF_FFFF);
        assert_eq!(s.fill_argb, None);
        // 只有一個點的線、太大的圓都不接受。
        // 首尾相同但沒有 fillColor：是繞一圈的折線，不是多邊形。
        let ring = xml.replace(
            "<link point=\"1.0,2.0\"/><strokeColor",
            "<link point=\"1.0,2.0\"/><fillColor value=\"0\"/><strokeColor",
        );
        let p = cot_to_shape(&CotEvent::from_xml(&ring).unwrap()).unwrap();
        assert_eq!(p.kind, ShapeKind::Polygon);
        assert_eq!(p.fill_argb, None);
        let bad = xml.replace(
            r#"<link point="1.5,2.5"/><link point="2.0,2.0"/><link point="1.0,2.0"/>"#,
            "",
        );
        assert!(cot_to_shape(&CotEvent::from_xml(&bad).unwrap()).is_none());
    }
}
