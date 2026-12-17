//! 任務資料包（Data Package，ROADMAP 1.12）：把標記打包成 TAK 用戶端可匯入的 ZIP，
//! 以及讀取別人的資料包。
//!
//! 格式：`MANIFEST/manifest.xml`（`MissionPackageManifest version="2"`，含資料包 uid 與名稱、
//! 每個內容檔的 `zipEntry`）＋每個標記一個 CoT 檔 `<uid>/<uid>.cot`。
//! 讀取時依 manifest 列出的內容（沒有 manifest 時掃描所有 `.cot`），只收位置類 CoT
//! （`a-*`、`b-m-p-*`）為標記；其他檔案（圖資、附件）計數後略過。

use std::io::{Cursor, Read, Seek, Write};

use chrono::Utc;
use nextak_model::{MapMarker, MarkerAffiliation};
use quick_xml::escape::escape;
use quick_xml::events::Event;
use quick_xml::Reader;
use zip::write::SimpleFileOptions;

use crate::cot::{detail_attr, detail_text, CotEvent};
use crate::marker::marker_to_cot;

/// 單一 CoT 檔上限。
const MAX_COT_BYTES: u64 = 256 * 1024;

/// 一個資料包最多讀幾個項目（避免惡意 ZIP 拖垮 App）。
const MAX_ENTRIES: usize = 5000;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum DataPackageError {
    /// 不是 ZIP 或 ZIP 損壞。
    NotZip,
    /// 寫入失敗。
    Write,
    /// 沒有可以打包的內容。
    Empty,
}

impl DataPackageError {
    pub fn code(&self) -> &'static str {
        match self {
            Self::NotZip => "DATAPACKAGE_NOT_ZIP",
            Self::Write => "DATAPACKAGE_WRITE_FAILED",
            Self::Empty => "DATAPACKAGE_EMPTY",
        }
    }
}

impl std::fmt::Display for DataPackageError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(self.code())
    }
}

impl std::error::Error for DataPackageError {}

/// zip 路徑只留英數、`-`、`_`（不會出現 `..` 或斜線）。
fn safe_name(s: &str) -> String {
    let out: String = s
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || c == '-' || c == '_' {
                c
            } else {
                '_'
            }
        })
        .collect();
    if out.is_empty() {
        "item".into()
    } else {
        out
    }
}

/// 把標記打包成資料包 ZIP。`package_uid` 讓對方辨認同一個資料包（重複匯入時覆蓋）。
pub fn build_data_package(
    package_uid: &str,
    name: &str,
    markers: &[MapMarker],
) -> Result<Vec<u8>, DataPackageError> {
    let events: Vec<CotEvent> = markers
        .iter()
        .filter_map(|m| marker_to_cot(m).ok())
        .collect();
    if events.is_empty() {
        return Err(DataPackageError::Empty);
    }
    let mut zip = zip::ZipWriter::new(Cursor::new(Vec::new()));
    let opts = SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated);
    let mut contents = String::new();
    for (i, e) in events.iter().enumerate() {
        // 不同 uid 換成安全字元後可能相同：資料夾加序號避免重名。
        let id = safe_name(&e.uid);
        let path = format!("{i:04}-{id}/{id}.cot");
        zip.start_file(path.as_str(), opts)
            .map_err(|_| DataPackageError::Write)?;
        zip.write_all(e.to_xml().as_bytes())
            .map_err(|_| DataPackageError::Write)?;
        contents.push_str(&format!(
            "<Content ignore=\"false\" zipEntry=\"{}\"><Parameter name=\"uid\" value=\"{}\"/></Content>",
            escape(path.as_str()),
            escape(e.uid.as_str())
        ));
    }
    let manifest = format!(
        "<MissionPackageManifest version=\"2\"><Configuration>\
         <Parameter name=\"uid\" value=\"{}\"/><Parameter name=\"name\" value=\"{}\"/>\
         <Parameter name=\"onReceiveDelete\" value=\"false\"/></Configuration>\
         <Contents>{contents}</Contents></MissionPackageManifest>",
        escape(package_uid),
        escape(name)
    );
    zip.start_file("MANIFEST/manifest.xml", opts)
        .map_err(|_| DataPackageError::Write)?;
    zip.write_all(manifest.as_bytes())
        .map_err(|_| DataPackageError::Write)?;
    let cursor = zip.finish().map_err(|_| DataPackageError::Write)?;
    Ok(cursor.into_inner())
}

/// 讀到的資料包內容。
#[derive(Debug, Clone, PartialEq)]
pub struct DataPackageContent {
    pub uid: String,
    pub name: String,
    pub markers: Vec<MapMarker>,
    /// 沒有匯入的項目數（圖資、附件、其他 CoT 類型）。
    pub skipped: u32,
}

struct Manifest {
    uid: String,
    name: String,
    entries: Vec<String>,
}

fn read_manifest(xml: &str) -> Manifest {
    let mut m = Manifest {
        uid: String::new(),
        name: String::new(),
        entries: Vec::new(),
    };
    let mut r = Reader::from_str(xml);
    let mut in_config = false;
    loop {
        match r.read_event() {
            Ok(Event::Start(e)) | Ok(Event::Empty(e)) => {
                let attr = |key: &[u8]| {
                    e.attributes()
                        .flatten()
                        .find(|a| a.key.as_ref() == key)
                        .and_then(|a| a.unescape_value().ok().map(|v| v.into_owned()))
                };
                match e.name().as_ref() {
                    b"Configuration" => in_config = true,
                    b"Content" => {
                        if attr(b"ignore").as_deref() != Some("true") {
                            if let Some(z) = attr(b"zipEntry") {
                                m.entries.push(z);
                            }
                        }
                    }
                    b"Parameter" if in_config => match attr(b"name").as_deref() {
                        Some("uid") => m.uid = attr(b"value").unwrap_or_default(),
                        Some("name") => m.name = attr(b"value").unwrap_or_default(),
                        _ => {}
                    },
                    _ => {}
                }
            }
            Ok(Event::End(e)) if e.name().as_ref() == b"Configuration" => in_config = false,
            Ok(Event::Eof) | Err(_) => break,
            _ => {}
        }
    }
    m
}

/// 位置類 CoT → 標記；不是點位（例如聊天、路線、圖形）時為 None。
pub fn cot_to_marker(e: &CotEvent) -> Option<MapMarker> {
    let t = e.cot_type.as_str();
    if !(t.starts_with("a-") || t.starts_with("b-m-p-")) {
        return None;
    }
    // 有通訊端點的是人員位置，不是標記。
    if detail_attr(&e.detail_xml, b"contact", b"endpoint").is_some() {
        return None;
    }
    let m = MapMarker {
        uid: e.uid.clone(),
        name: e.callsign().unwrap_or_else(|| e.uid.clone()),
        affiliation: MarkerAffiliation::from_cot_type(t).unwrap_or(MarkerAffiliation::Unknown),
        lat: e.point.lat,
        lon: e.point.lon,
        remarks: detail_text(&e.detail_xml, b"remarks").unwrap_or_default(),
        creator_uid: detail_attr(&e.detail_xml, b"link", b"uid").unwrap_or_default(),
        creator_callsign: detail_attr(&e.detail_xml, b"link", b"parent_callsign")
            .unwrap_or_default(),
        timestamp_ms: e.time.timestamp_millis(),
        stale_ms: e.stale.timestamp_millis(),
    };
    m.is_valid().then_some(m)
}

fn read_entry<R: Read + Seek>(zip: &mut zip::ZipArchive<R>, name: &str) -> Option<String> {
    let f = zip.by_name(name).ok()?;
    if f.size() > MAX_COT_BYTES {
        return None;
    }
    let mut s = String::new();
    f.take(MAX_COT_BYTES).read_to_string(&mut s).ok()?;
    Some(s)
}

/// 讀取資料包。過期的標記（stale 已過）改為從現在起有效，讓匯入的標記不會馬上消失。
pub fn read_data_package<R: Read + Seek>(
    reader: R,
    marker_lifetime_ms: i64,
) -> Result<DataPackageContent, DataPackageError> {
    let mut zip = zip::ZipArchive::new(reader).map_err(|_| DataPackageError::NotZip)?;
    let names: Vec<String> = zip.file_names().map(str::to_owned).collect();
    let manifest_name = names
        .iter()
        .find(|n| n.eq_ignore_ascii_case("MANIFEST/manifest.xml"))
        .cloned();
    let manifest = manifest_name
        .and_then(|n| read_entry(&mut zip, &n))
        .map(|x| read_manifest(&x));
    let entries: Vec<String> = match &manifest {
        Some(m) if !m.entries.is_empty() => m.entries.clone(),
        _ => names
            .iter()
            .filter(|n| !n.ends_with('/') && !n.to_ascii_uppercase().starts_with("MANIFEST/"))
            .cloned()
            .collect(),
    };
    let now = Utc::now().timestamp_millis();
    let mut markers = Vec::new();
    let mut skipped = 0u32;
    for name in entries.iter().take(MAX_ENTRIES) {
        let marker = name
            .to_ascii_lowercase()
            .ends_with(".cot")
            .then(|| read_entry(&mut zip, name))
            .flatten()
            .and_then(|xml| CotEvent::from_xml(&xml).ok())
            .and_then(|e| cot_to_marker(&e));
        match marker {
            Some(mut m) => {
                // 保留原本的時間（匯入時用來比較新舊），只延長過期時間。
                if m.stale_ms <= now {
                    m.stale_ms = now + marker_lifetime_ms;
                }
                markers.push(m);
            }
            None => skipped += 1,
        }
    }
    skipped += entries.len().saturating_sub(MAX_ENTRIES) as u32;
    let (uid, name) = manifest.map(|m| (m.uid, m.name)).unwrap_or_default();
    Ok(DataPackageContent {
        uid,
        name,
        markers,
        skipped,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn marker(uid: &str, name: &str) -> MapMarker {
        let now = Utc::now().timestamp_millis();
        MapMarker {
            uid: uid.into(),
            name: name.into(),
            affiliation: MarkerAffiliation::Hostile,
            lat: 25.03,
            lon: 121.56,
            remarks: "a < b & c".into(),
            creator_uid: "NEXTAK-0011223344556677".into(),
            creator_callsign: "ALPHA".into(),
            timestamp_ms: now,
            stale_ms: now + 3_600_000,
        }
    }

    #[test]
    fn round_trip() {
        let ms = [marker("M-1", "OP <1>"), marker("../evil", "Gate")];
        let zip = build_data_package("PKG-1", "Patrol & plan", &ms).unwrap();
        let got = read_data_package(Cursor::new(zip.clone()), 86_400_000).unwrap();
        assert_eq!(got.uid, "PKG-1");
        assert_eq!(got.name, "Patrol & plan");
        assert_eq!(got.skipped, 0);
        assert_eq!(got.markers, ms.to_vec());
        // zip 路徑不含 `..` 或斜線注入。
        let archive = zip::ZipArchive::new(Cursor::new(zip)).unwrap();
        assert!(archive.file_names().all(|n| !n.contains("..")));
    }

    #[test]
    fn reads_package_without_manifest_and_skips_other_files() {
        let mut w = zip::ZipWriter::new(Cursor::new(Vec::new()));
        let o = SimpleFileOptions::default();
        w.start_file("a/spot.cot", o).unwrap();
        w.write_all(br#"<event version="2.0" uid="S-1" type="b-m-p-s-m" how="h-g-i-g-o" time="2020-01-01T00:00:00Z" start="2020-01-01T00:00:00Z" stale="2020-01-02T00:00:00Z"><point lat="25.02" lon="121.5" hae="0" ce="5" le="9999999"/><detail><contact callsign="SPOT 1"/><remarks>bridge out</remarks></detail></event>"#).unwrap();
        w.start_file("b/person.cot", o).unwrap();
        w.write_all(br#"<event version="2.0" uid="P-1" type="a-f-G-U-C" how="m-g" time="2020-01-01T00:00:00Z" start="2020-01-01T00:00:00Z" stale="2020-01-02T00:00:00Z"><point lat="25.02" lon="121.5" hae="0" ce="5" le="9999999"/><detail><contact callsign="B" endpoint="*:-1:stcp"/></detail></event>"#).unwrap();
        w.start_file("map.mbtiles", o).unwrap();
        w.write_all(b"x").unwrap();
        let bytes = w.finish().unwrap().into_inner();
        let got = read_data_package(Cursor::new(bytes), 3_600_000).unwrap();
        assert_eq!(got.markers.len(), 1);
        let m = &got.markers[0];
        assert_eq!(
            (m.uid.as_str(), m.name.as_str(), m.remarks.as_str()),
            ("S-1", "SPOT 1", "bridge out")
        );
        assert_eq!(m.affiliation, MarkerAffiliation::Unknown);
        assert!(
            m.stale_ms > Utc::now().timestamp_millis(),
            "過期標記改為從現在起有效"
        );
        assert_eq!(
            m.timestamp_ms, 1_577_836_800_000,
            "保留原本的時間供比較新舊"
        );
        assert_eq!(got.skipped, 2);
    }

    #[test]
    fn errors() {
        assert_eq!(
            read_data_package(Cursor::new(b"not a zip".to_vec()), 1).unwrap_err(),
            DataPackageError::NotZip
        );
        assert_eq!(
            build_data_package("P", "n", &[]).unwrap_err(),
            DataPackageError::Empty
        );
    }
}
