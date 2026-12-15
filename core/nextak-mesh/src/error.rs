//! 錯誤。`code()` 回傳穩定錯誤碼（`MESH_*`），App 據此顯示 ARB 文字（ADR-017）。

/// Mesh 模組錯誤。
#[derive(Debug, thiserror::Error, PartialEq, Eq)]
pub enum MeshError {
    #[error("malformed data: {0}")]
    Malformed(&'static str),
    #[error("unsupported: {0}")]
    Unsupported(&'static str),
    #[error("packet too large: {0} bytes")]
    TooLarge(usize),
    #[error("invalid channel URL")]
    InvalidChannelUrl,
    #[error("radio not ready")]
    NotReady,
    #[error("no free channel slot")]
    NoFreeChannel,
}

impl MeshError {
    pub fn code(&self) -> &'static str {
        match self {
            Self::Malformed(_) => "MESH_MALFORMED",
            Self::Unsupported(_) => "MESH_UNSUPPORTED",
            Self::TooLarge(_) => "MESH_TOO_LARGE",
            Self::InvalidChannelUrl => "MESH_CHANNEL_URL_INVALID",
            Self::NotReady => "MESH_NOT_READY",
            Self::NoFreeChannel => "MESH_NO_FREE_CHANNEL",
        }
    }
}
