//! Phase 0 核心 API：版本查詢與位置回報的 CoT 編解碼。

use nextak_model::{PositionReport, TeamGroup};
use nextak_tak::mapping::{cot_to_position, position_to_cot};
use nextak_tak::{CotError, CotEvent};

/// 給 Dart 用的位置回報。欄位與 [`PositionReport`] 一一對應。
#[derive(Debug, Clone, PartialEq)]
pub struct PositionDto {
    pub uid: String,
    pub callsign: String,
    pub lat: f64,
    pub lon: f64,
    pub hae_m: Option<f64>,
    pub accuracy_m: Option<f64>,
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

impl From<PositionDto> for PositionReport {
    fn from(d: PositionDto) -> Self {
        PositionReport {
            uid: d.uid,
            callsign: d.callsign,
            lat: d.lat,
            lon: d.lon,
            hae_m: d.hae_m,
            accuracy_m: d.accuracy_m,
            timestamp_ms: d.timestamp_ms,
            stale_ms: d.stale_ms,
        }
    }
}

impl From<PositionReport> for PositionDto {
    fn from(p: PositionReport) -> Self {
        PositionDto {
            uid: p.uid,
            callsign: p.callsign,
            lat: p.lat,
            lon: p.lon,
            hae_m: p.hae_m,
            accuracy_m: p.accuracy_m,
            timestamp_ms: p.timestamp_ms,
            stale_ms: p.stale_ms,
        }
    }
}

/// 核心版本字串，用來確認 Flutter 與 Rust 已正確連結。
#[flutter_rust_bridge::frb(sync)]
pub fn core_version() -> String {
    format!("nextak-core {}", env!("CARGO_PKG_VERSION"))
}

/// 隊伍色與職務（TAK 名稱）→ 模型；不認得的值用預設 Cyan／Team Member。
pub(crate) fn group_of(team: &str, role: &str) -> TeamGroup {
    TeamGroup::from_tak_names(team, role)
}

/// 模型 → 隊伍色與職務（TAK 名稱）。
pub(crate) fn group_names(g: Option<TeamGroup>) -> (Option<String>, Option<String>) {
    match g {
        Some(g) => (
            Some(g.team.tak_name().into()),
            Some(g.role.tak_name().into()),
        ),
        None => (None, None),
    }
}

/// 錯誤訊息以 `錯誤碼: 英文說明` 傳給 Dart，UI 依錯誤碼顯示在地化文字（ADR-017）。
fn cerr(e: CotError) -> anyhow::Error {
    anyhow::anyhow!("{}: {}", e.code(), e)
}

/// 位置回報 → CoT XML。
#[flutter_rust_bridge::frb(sync)]
pub fn encode_position_cot(position: PositionDto) -> anyhow::Result<String> {
    Ok(position_to_cot(&position.into()).map_err(cerr)?.to_xml())
}

/// CoT XML → 位置回報。
#[flutter_rust_bridge::frb(sync)]
pub fn decode_position_cot(xml: String) -> anyhow::Result<PositionDto> {
    let event = CotEvent::from_xml(&xml).map_err(cerr)?;
    Ok(cot_to_position(&event).into())
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ffi_roundtrip() {
        let p = PositionDto {
            uid: "FFI-TEST".into(),
            callsign: "CHARLIE".into(),
            lat: 24.1,
            lon: 120.6,
            hae_m: None,
            accuracy_m: Some(5.0),
            timestamp_ms: 1_767_225_600_000,
            stale_ms: 1_767_225_660_000,
        };
        let xml = encode_position_cot(p.clone()).unwrap();
        assert_eq!(decode_position_cot(xml).unwrap(), p);
        let err = decode_position_cot("<bad".into()).unwrap_err().to_string();
        assert!(err.starts_with("COT_"), "{err}");
        assert!(core_version().starts_with("nextak-core "));
        let (team, role) = group_names(Some(group_of("Dark Blue", "RTO")));
        assert_eq!(team.as_deref(), Some("Dark Blue"));
        assert_eq!(role.as_deref(), Some("RTO"));
        assert_eq!(group_names(None), (None, None));
    }
}
