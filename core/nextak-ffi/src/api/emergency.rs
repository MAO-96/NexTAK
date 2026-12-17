//! 緊急求救（ADR-027）：警報型別。經 [`crate::api::tak::tak_send_emergency`] 與
//! [`crate::api::mesh::mesh_emergency_packets`] 送出。

use nextak_model::emergency::{EmergencyAlert, EmergencyKind};

/// 警報種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EmergencyKindDto {
    Alert911,
    RingTheBell,
    InContact,
    GeoFenceBreached,
    Custom,
}

/// 一則緊急警報（發出或取消）。
#[derive(Debug, Clone, PartialEq)]
pub struct EmergencyAlertDto {
    /// 警報 uid（發出者 uid 加 `-9-1-1`）；取消時沿用。
    pub uid: String,
    pub author_uid: String,
    pub callsign: String,
    pub kind: EmergencyKindDto,
    pub cancelled: bool,
    pub lat: f64,
    pub lon: f64,
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

impl From<EmergencyKind> for EmergencyKindDto {
    fn from(k: EmergencyKind) -> Self {
        match k {
            EmergencyKind::Alert911 => Self::Alert911,
            EmergencyKind::RingTheBell => Self::RingTheBell,
            EmergencyKind::InContact => Self::InContact,
            EmergencyKind::GeoFenceBreached => Self::GeoFenceBreached,
            EmergencyKind::Custom => Self::Custom,
        }
    }
}

impl From<EmergencyKindDto> for EmergencyKind {
    fn from(k: EmergencyKindDto) -> Self {
        match k {
            EmergencyKindDto::Alert911 => Self::Alert911,
            EmergencyKindDto::RingTheBell => Self::RingTheBell,
            EmergencyKindDto::InContact => Self::InContact,
            EmergencyKindDto::GeoFenceBreached => Self::GeoFenceBreached,
            EmergencyKindDto::Custom => Self::Custom,
        }
    }
}

impl From<EmergencyAlert> for EmergencyAlertDto {
    fn from(a: EmergencyAlert) -> Self {
        Self {
            uid: a.uid,
            author_uid: a.author_uid,
            callsign: a.callsign,
            kind: a.kind.into(),
            cancelled: a.cancelled,
            lat: a.lat,
            lon: a.lon,
            timestamp_ms: a.timestamp_ms,
            stale_ms: a.stale_ms,
        }
    }
}

impl From<EmergencyAlertDto> for EmergencyAlert {
    fn from(a: EmergencyAlertDto) -> Self {
        Self {
            uid: a.uid,
            author_uid: a.author_uid,
            callsign: a.callsign,
            kind: a.kind.into(),
            cancelled: a.cancelled,
            lat: a.lat,
            lon: a.lon,
            timestamp_ms: a.timestamp_ms,
            stale_ms: a.stale_ms,
        }
    }
}
