//! 任務資料包（ROADMAP 1.12）：把標記打包成 TAK 相容的 ZIP、讀取別人的資料包。

use std::fs::File;
use std::io::BufReader;

use anyhow::anyhow;
use nextak_model::MapMarker;
use nextak_tak::datapackage::{build_data_package, read_data_package};

use super::core::MapMarkerDto;

/// 讀到的資料包。
#[derive(Debug, Clone, PartialEq)]
pub struct DataPackageDto {
    pub uid: String,
    pub name: String,
    pub markers: Vec<MapMarkerDto>,
    /// 沒有匯入的項目數（圖資、附件、其他 CoT 類型）。
    pub skipped: u32,
}

/// 把標記寫成資料包 ZIP 到 `path`。錯誤訊息為錯誤碼（`DATAPACKAGE_*`）。
pub fn datapackage_build(
    path: String,
    package_uid: String,
    name: String,
    markers: Vec<MapMarkerDto>,
) -> anyhow::Result<()> {
    let ms: Vec<MapMarker> = markers.into_iter().map(Into::into).collect();
    let bytes = build_data_package(&package_uid, &name, &ms).map_err(|e| anyhow!(e.code()))?;
    std::fs::write(&path, bytes).map_err(|_| anyhow!("DATAPACKAGE_WRITE_FAILED"))?;
    Ok(())
}

/// 讀取資料包；已過期的標記改為從現在起 `marker_lifetime_ms` 有效。
pub fn datapackage_read(path: String, marker_lifetime_ms: i64) -> anyhow::Result<DataPackageDto> {
    let f = File::open(&path).map_err(|_| anyhow!("DATAPACKAGE_NOT_ZIP"))?;
    let c =
        read_data_package(BufReader::new(f), marker_lifetime_ms).map_err(|e| anyhow!(e.code()))?;
    Ok(DataPackageDto {
        uid: c.uid,
        name: c.name,
        markers: c.markers.into_iter().map(Into::into).collect(),
        skipped: c.skipped,
    })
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
        datapackage_build(path.clone(), "PKG".into(), "Plan".into(), vec![m.clone()]).unwrap();
        let got = datapackage_read(path, 1).unwrap();
        assert_eq!(got.markers, vec![m]);
        assert_eq!(got.name, "Plan");
        assert_eq!(
            datapackage_read("/nonexistent.zip".into(), 1)
                .unwrap_err()
                .to_string(),
            "DATAPACKAGE_NOT_ZIP"
        );
        std::fs::remove_dir_all(dir).ok();
    }
}
