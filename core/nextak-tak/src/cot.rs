//! CoT XML 事件的資料結構與編解碼。
//!
//! 一個 CoT 事件的公開格式：
//!
//! ```xml
//! <event version="2.0" uid="..." type="a-f-G-U-C" how="m-g"
//!        time="2026-01-01T00:00:00.000Z" start="..." stale="...">
//!   <point lat="25.0" lon="121.5" hae="10.0" ce="5.0" le="9999999.0"/>
//!   <detail> ...任意子元素... </detail>
//! </event>
//! ```
//!
//! `<detail>` 內容以原始 XML 字串保存，未知的子元素在解碼後再編碼時原樣保留。

use chrono::{DateTime, SecondsFormat, Utc};
use quick_xml::escape::escape;
use quick_xml::events::{BytesStart, Event};
use quick_xml::Reader;

use crate::error::CotError;

/// CoT 慣例中表示「未知」的誤差值。
pub const UNKNOWN_ERROR: f64 = 9_999_999.0;

/// `<point>` 元素。
#[derive(Debug, Clone, PartialEq)]
pub struct CotPoint {
    pub lat: f64,
    pub lon: f64,
    /// 橢球高（公尺）。
    pub hae: f64,
    /// 圓誤差（公尺）。
    pub ce: f64,
    /// 線誤差（公尺）。
    pub le: f64,
}

/// 一個 CoT 事件。
#[derive(Debug, Clone, PartialEq)]
pub struct CotEvent {
    pub version: String,
    pub uid: String,
    /// CoT 類型，例如 `a-f-G-U-C`。
    pub cot_type: String,
    /// 產生方式，例如 `m-g`（機器 GPS）、`h-e`（人工輸入）。
    pub how: String,
    pub time: DateTime<Utc>,
    pub start: DateTime<Utc>,
    pub stale: DateTime<Utc>,
    pub point: CotPoint,
    /// `<detail>` 的內部 XML（不含 `<detail>` 標籤本身），原樣保存；沒有 detail 為空字串。
    pub detail_xml: String,
}

impl CotEvent {
    /// 從 XML 字串解碼。可接受前置的 `<?xml ...?>` 宣告。
    pub fn from_xml(xml: &str) -> Result<Self, CotError> {
        let mut reader = Reader::from_str(xml);
        reader.config_mut().trim_text(true);

        let mut header: Option<EventHeader> = None;
        let mut point: Option<CotPoint> = None;
        let mut detail_xml = String::new();

        loop {
            match reader.read_event()? {
                Event::Start(e) if e.name().as_ref() == b"event" => {
                    header = Some(EventHeader::from_start(&e)?);
                }
                Event::Empty(e) if e.name().as_ref() == b"event" => {
                    // <event .../> 沒有 point，必定無效，但先讀屬性以回報更精確的錯誤。
                    EventHeader::from_start(&e)?;
                    return Err(CotError::MissingPoint);
                }
                Event::Start(e) | Event::Empty(e)
                    if e.name().as_ref() == b"point" && header.is_some() =>
                {
                    point = Some(parse_point(&e)?);
                }
                Event::Start(e) if e.name().as_ref() == b"detail" && header.is_some() => {
                    let span = reader.read_to_end(e.name())?;
                    let raw = &xml[span.start as usize..span.end as usize];
                    detail_xml = raw.trim().to_string();
                }
                Event::Empty(e) if e.name().as_ref() == b"detail" => {
                    detail_xml.clear();
                }
                Event::End(e) if e.name().as_ref() == b"event" => break,
                Event::Eof => {
                    if header.is_none() {
                        return Err(CotError::MissingEvent);
                    }
                    return Err(CotError::Xml("未預期的檔案結尾，<event> 未關閉".into()));
                }
                _ => {}
            }
        }

        let h = header.ok_or(CotError::MissingEvent)?;
        let point = point.ok_or(CotError::MissingPoint)?;
        Ok(CotEvent {
            version: h.version,
            uid: h.uid,
            cot_type: h.cot_type,
            how: h.how,
            time: h.time,
            start: h.start,
            stale: h.stale,
            point,
            detail_xml,
        })
    }

    /// 編碼為 XML 字串（含 `<?xml?>` 宣告，單行）。
    pub fn to_xml(&self) -> String {
        let p = &self.point;
        let mut out = String::with_capacity(256 + self.detail_xml.len());
        out.push_str("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>");
        out.push_str(&format!(
            "<event version=\"{}\" uid=\"{}\" type=\"{}\" how=\"{}\" time=\"{}\" start=\"{}\" stale=\"{}\">",
            escape(&self.version),
            escape(&self.uid),
            escape(&self.cot_type),
            escape(&self.how),
            format_time(&self.time),
            format_time(&self.start),
            format_time(&self.stale),
        ));
        out.push_str(&format!(
            "<point lat=\"{}\" lon=\"{}\" hae=\"{}\" ce=\"{}\" le=\"{}\"/>",
            fmt_num(p.lat),
            fmt_num(p.lon),
            fmt_num(p.hae),
            fmt_num(p.ce),
            fmt_num(p.le),
        ));
        if self.detail_xml.is_empty() {
            out.push_str("<detail/>");
        } else {
            out.push_str("<detail>");
            out.push_str(&self.detail_xml);
            out.push_str("</detail>");
        }
        out.push_str("</event>");
        out
    }

    /// 從 detail 讀出 `<contact callsign="..."/>` 的呼號。
    pub fn callsign(&self) -> Option<String> {
        detail_attr(&self.detail_xml, b"contact", b"callsign")
    }
}

struct EventHeader {
    version: String,
    uid: String,
    cot_type: String,
    how: String,
    time: DateTime<Utc>,
    start: DateTime<Utc>,
    stale: DateTime<Utc>,
}

impl EventHeader {
    fn from_start(e: &BytesStart<'_>) -> Result<Self, CotError> {
        let mut version = None;
        let mut uid = None;
        let mut cot_type = None;
        let mut how = None;
        let mut time = None;
        let mut start = None;
        let mut stale = None;
        for attr in e.attributes() {
            let attr = attr?;
            let value = attr.unescape_value()?.into_owned();
            match attr.key.as_ref() {
                b"version" => version = Some(value),
                b"uid" => uid = Some(value),
                b"type" => cot_type = Some(value),
                b"how" => how = Some(value),
                b"time" => time = Some(parse_time("time", &value)?),
                b"start" => start = Some(parse_time("start", &value)?),
                b"stale" => stale = Some(parse_time("stale", &value)?),
                _ => {}
            }
        }
        let uid = uid.ok_or(CotError::MissingAttribute("uid"))?;
        if uid.is_empty() {
            return Err(CotError::InvalidValue {
                name: "uid",
                value: uid,
            });
        }
        Ok(EventHeader {
            version: version.unwrap_or_else(|| "2.0".into()),
            uid,
            cot_type: cot_type.ok_or(CotError::MissingAttribute("type"))?,
            // how 在部分實作中省略，預設為空字串。
            how: how.unwrap_or_default(),
            time: time.ok_or(CotError::MissingAttribute("time"))?,
            start: start.ok_or(CotError::MissingAttribute("start"))?,
            stale: stale.ok_or(CotError::MissingAttribute("stale"))?,
        })
    }
}

fn parse_point(e: &BytesStart<'_>) -> Result<CotPoint, CotError> {
    let mut lat = None;
    let mut lon = None;
    let mut hae = UNKNOWN_ERROR;
    let mut ce = UNKNOWN_ERROR;
    let mut le = UNKNOWN_ERROR;
    for attr in e.attributes() {
        let attr = attr?;
        let value = attr.unescape_value()?;
        match attr.key.as_ref() {
            b"lat" => lat = Some(parse_f64("lat", &value)?),
            b"lon" => lon = Some(parse_f64("lon", &value)?),
            b"hae" => hae = parse_f64("hae", &value)?,
            b"ce" => ce = parse_f64("ce", &value)?,
            b"le" => le = parse_f64("le", &value)?,
            _ => {}
        }
    }
    let lat = lat.ok_or(CotError::MissingAttribute("lat"))?;
    let lon = lon.ok_or(CotError::MissingAttribute("lon"))?;
    if !(-90.0..=90.0).contains(&lat) {
        return Err(CotError::InvalidValue {
            name: "lat",
            value: lat.to_string(),
        });
    }
    if !(-180.0..=180.0).contains(&lon) {
        return Err(CotError::InvalidValue {
            name: "lon",
            value: lon.to_string(),
        });
    }
    Ok(CotPoint {
        lat,
        lon,
        hae,
        ce,
        le,
    })
}

fn parse_f64(name: &'static str, value: &str) -> Result<f64, CotError> {
    value
        .trim()
        .parse::<f64>()
        .ok()
        .filter(|v| v.is_finite())
        .ok_or_else(|| CotError::InvalidValue {
            name,
            value: value.to_string(),
        })
}

fn parse_time(name: &'static str, value: &str) -> Result<DateTime<Utc>, CotError> {
    DateTime::parse_from_rfc3339(value.trim())
        .map(|t| t.with_timezone(&Utc))
        .map_err(|_| CotError::InvalidValue {
            name,
            value: value.to_string(),
        })
}

/// CoT 時間一律以 UTC、毫秒精度、`Z` 結尾輸出。
pub fn format_time(t: &DateTime<Utc>) -> String {
    t.to_rfc3339_opts(SecondsFormat::Millis, true)
}

fn fmt_num(v: f64) -> String {
    // Rust 的 f64 Display 是最短可還原表示，不會輸出科學記號以外的歧義格式。
    let s = v.to_string();
    if s.contains('.') || s.contains('e') {
        s
    } else {
        format!("{s}.0")
    }
}

/// 在 detail 內找第一個名為 `element` 的元素，回傳其 `attr` 屬性值。
pub(crate) fn detail_attr(detail_xml: &str, element: &[u8], attr_name: &[u8]) -> Option<String> {
    if detail_xml.is_empty() {
        return None;
    }
    let mut reader = Reader::from_str(detail_xml);
    loop {
        match reader.read_event().ok()? {
            Event::Start(e) | Event::Empty(e) if e.name().as_ref() == element => {
                return e
                    .attributes()
                    .flatten()
                    .find(|a| a.key.as_ref() == attr_name)
                    .and_then(|a| a.unescape_value().ok().map(|v| v.into_owned()));
            }
            Event::Eof => return None,
            _ => {}
        }
    }
}

/// 在 detail 內找第一個名為 `element` 的元素，回傳其文字內容（已解開實體字元）。
pub(crate) fn detail_text(detail_xml: &str, element: &[u8]) -> Option<String> {
    if detail_xml.is_empty() {
        return None;
    }
    let mut reader = Reader::from_str(detail_xml);
    loop {
        match reader.read_event().ok()? {
            Event::Empty(e) if e.name().as_ref() == element => return Some(String::new()),
            Event::Start(e) if e.name().as_ref() == element => {
                let mut text = String::new();
                loop {
                    match reader.read_event().ok()? {
                        Event::Text(t) => text.push_str(&t.unescape().ok()?),
                        Event::CData(c) => text.push_str(&String::from_utf8_lossy(&c)),
                        Event::End(end) if end.name().as_ref() == element => return Some(text),
                        Event::Eof => return None,
                        _ => {}
                    }
                }
            }
            Event::Eof => return None,
            _ => {}
        }
    }
}
