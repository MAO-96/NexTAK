//! 任務資料包（ROADMAP 1.12）：把標記打包成 TAK 相容的 ZIP、讀取別人的資料包。

use std::fs::File;
use std::io::{BufReader, Read};

use anyhow::anyhow;
use nextak_model::MapMarker;
use nextak_tak::datapackage::{
    build_data_package, read_data_package, Attachment, MAX_ATTACHMENT_BYTES,
};

use super::core::MapMarkerDto;
use super::route::SharedRouteDto;
use super::shape::MapShapeDto;

/// 標記的附件檔（照片）。
#[derive(Debug, Clone, PartialEq)]
pub struct AttachmentFileDto {
    pub marker_uid: String,
    /// 本機檔案路徑。
    pub path: String,
}

/// 讀到的資料包。
#[derive(Debug, Clone, PartialEq)]
pub struct DataPackageDto {
    pub uid: String,
    pub name: String,
    pub markers: Vec<MapMarkerDto>,
    /// 繪圖圖形（ROADMAP 1.14）。
    pub shapes: Vec<MapShapeDto>,
    /// 路線（ROADMAP 1.18）。
    pub routes: Vec<SharedRouteDto>,
    /// 解出到 `attachment_dir` 的照片。
    pub attachments: Vec<AttachmentFileDto>,
    /// 沒有匯入的項目數（圖資、其他附件、其他 CoT 類型）。
    pub skipped: u32,
}

fn read_limited(path: &str) -> Option<Vec<u8>> {
    let f = File::open(path).ok()?;
    if f.metadata().ok()?.len() > MAX_ATTACHMENT_BYTES {
        return None;
    }
    let mut b = Vec::new();
    f.take(MAX_ATTACHMENT_BYTES).read_to_end(&mut b).ok()?;
    Some(b)
}

/// 把標記、圖形、路線與照片寫成資料包 ZIP 到 `path`。讀不到或超過 20 MB 的照片略過。
/// 錯誤訊息為錯誤碼（`DATAPACKAGE_*`）。
pub fn datapackage_build(
    path: String,
    package_uid: String,
    name: String,
    markers: Vec<MapMarkerDto>,
    shapes: Vec<MapShapeDto>,
    routes: Vec<SharedRouteDto>,
    attachments: Vec<AttachmentFileDto>,
) -> anyhow::Result<()> {
    let ms: Vec<MapMarker> = markers.into_iter().map(Into::into).collect();
    let ss: Vec<nextak_model::shape::MapShape> = shapes.into_iter().map(Into::into).collect();
    let rs: Vec<nextak_model::SharedRoute> = routes.into_iter().map(Into::into).collect();
    let atts: Vec<Attachment> = attachments
        .iter()
        .filter_map(|a| {
            Some(Attachment {
                marker_uid: a.marker_uid.clone(),
                file_name: std::path::Path::new(&a.path)
                    .file_name()?
                    .to_string_lossy()
                    .into_owned(),
                bytes: read_limited(&a.path)?,
            })
        })
        .collect();
    let bytes = build_data_package(&package_uid, &name, &ms, &ss, &rs, &atts)
        .map_err(|e| anyhow!(e.code()))?;
    std::fs::write(&path, bytes).map_err(|_| anyhow!("DATAPACKAGE_WRITE_FAILED"))?;
    Ok(())
}

/// 讀取資料包；已過期的標記改為從現在起 `marker_lifetime_ms` 有效。
/// 照片解出到 `attachment_dir`（檔名 `<序號>-<原檔名>`，不覆蓋既有檔案）。
pub fn datapackage_read(
    path: String,
    marker_lifetime_ms: i64,
    attachment_dir: String,
) -> anyhow::Result<DataPackageDto> {
    let f = File::open(&path).map_err(|_| anyhow!("DATAPACKAGE_NOT_ZIP"))?;
    let c =
        read_data_package(BufReader::new(f), marker_lifetime_ms).map_err(|e| anyhow!(e.code()))?;
    let mut attachments = Vec::new();
    let mut skipped = c.skipped;
    if !c.attachments.is_empty() {
        std::fs::create_dir_all(&attachment_dir)
            .map_err(|_| anyhow!("DATAPACKAGE_WRITE_FAILED"))?;
    }
    for (k, a) in c.attachments.into_iter().enumerate() {
        let out = std::path::Path::new(&attachment_dir).join(format!("{k:03}-{}", a.file_name));
        // create_new：不覆蓋既有檔案。
        let written = std::fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&out)
            .and_then(|mut f| std::io::Write::write_all(&mut f, &a.bytes));
        match written {
            Ok(()) => attachments.push(AttachmentFileDto {
                marker_uid: a.marker_uid,
                path: out.to_string_lossy().into_owned(),
            }),
            Err(_) => skipped += 1,
        }
    }
    Ok(DataPackageDto {
        uid: c.uid,
        name: c.name,
        markers: c.markers.into_iter().map(Into::into).collect(),
        shapes: c.shapes.into_iter().map(Into::into).collect(),
        routes: c.routes.into_iter().map(Into::into).collect(),
        attachments,
        skipped,
    })
}

/// 讀取照片（JPEG）EXIF 中的拍攝位置；沒有時為 None。只讀檔案開頭 256 KB。
pub fn photo_gps(path: String) -> Option<super::route::GeoPointDto> {
    let mut b = Vec::new();
    File::open(&path)
        .ok()?
        .take(256 * 1024)
        .read_to_end(&mut b)
        .ok()?;
    nextak_model::photo::jpeg_gps(&b).map(|(lat, lon)| super::route::GeoPointDto { lat, lon })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::api::core::MarkerAffiliationDto;

    #[test]
    fn writes_and_reads_file() {
        let dir = std::env::temp_dir().join(format!("nextak-dp-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("p.zip").to_string_lossy().into_owned();
        let now = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_millis() as i64;
        let m = MapMarkerDto {
            uid: "M-1".into(),
            name: "Gate".into(),
            affiliation: MarkerAffiliationDto::Neutral,
            lat: 25.0,
            lon: 121.0,
            remarks: String::new(),
            creator_uid: "NEXTAK-1".into(),
            creator_callsign: "A".into(),
            timestamp_ms: now,
            stale_ms: now + 1000 * 3600,
        };
        let photo = dir.join("p1.jpg").to_string_lossy().into_owned();
        std::fs::write(&photo, [0xFF, 0xD8, 0xFF, 0xD9]).unwrap();
        datapackage_build(
            path.clone(),
            "PKG".into(),
            "Plan".into(),
            vec![m.clone()],
            vec![],
            vec![SharedRouteDto {
                uid: "R-1".into(),
                name: "Route A".into(),
                owner_uid: "NEXTAK-1".into(),
                owner_callsign: "A".into(),
                mode: super::super::route::TravelModeDto::Drive,
                points: vec![
                    super::super::route::GeoPointDto {
                        lat: 25.0,
                        lon: 121.0,
                    },
                    super::super::route::GeoPointDto {
                        lat: 25.01,
                        lon: 121.02,
                    },
                ],
                eta_ms: None,
                remaining_m: None,
                timestamp_ms: now,
                stale_ms: now + 1000 * 3600,
            }],
            vec![
                AttachmentFileDto {
                    marker_uid: "M-1".into(),
                    path: photo,
                },
                AttachmentFileDto {
                    marker_uid: "M-1".into(),
                    path: "/nonexistent.jpg".into(),
                },
            ],
        )
        .unwrap();
        let out = dir.join("att").to_string_lossy().into_owned();
        let got = datapackage_read(path.clone(), 1, out.clone()).unwrap();
        assert_eq!(got.markers, vec![m]);
        assert_eq!(got.name, "Plan");
        assert_eq!(got.routes.len(), 1);
        assert_eq!(got.routes[0].name, "Route A");
        assert_eq!(got.routes[0].points.len(), 2);
        assert_eq!(got.attachments.len(), 1);
        assert_eq!(got.attachments[0].marker_uid, "M-1");
        assert_eq!(
            std::fs::read(&got.attachments[0].path).unwrap(),
            [0xFF, 0xD8, 0xFF, 0xD9]
        );
        // 再讀一次到同一個資料夾：既有檔案不覆蓋，計入略過。
        let again = datapackage_read(path, 1, out).unwrap();
        assert!(again.attachments.is_empty());
        assert_eq!(again.skipped, 1);
        assert_eq!(photo_gps("/nonexistent.jpg".into()), None);
        assert_eq!(
            datapackage_read("/nonexistent.zip".into(), 1, String::new())
                .unwrap_err()
                .to_string(),
            "DATAPACKAGE_NOT_ZIP"
        );
        std::fs::remove_dir_all(dir).ok();
    }
}
