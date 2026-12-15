//! 錯誤與穩定錯誤碼。

use thiserror::Error;

#[derive(Debug, Error)]
pub enum RouteError {
    #[error("I/O: {0}")]
    Io(#[from] std::io::Error),
    #[error("invalid PBF: {0}")]
    Pbf(String),
    #[error("routing data file is invalid: {0}")]
    DataInvalid(&'static str),
    #[error("area too large")]
    AreaTooLarge,
    #[error("no roads in the selected area")]
    EmptyArea,
    #[error("cancelled")]
    Cancelled,
    #[error("no road near the point")]
    NoRoadNear,
    #[error("no route between the points")]
    NotFound,
    #[error("invalid online routing response: {0}")]
    OnlineInvalid(String),
    #[error("online routing service returned {0}")]
    OnlineStatus(String),
    #[error("invalid region index: {0}")]
    RegionIndexInvalid(String),
}

impl RouteError {
    /// 穩定錯誤碼，App 依此顯示 ARB 文字。
    pub fn code(&self) -> &'static str {
        match self {
            RouteError::Io(_) => "ROUTE_IO",
            RouteError::Pbf(_) => "ROUTE_PBF_INVALID",
            RouteError::DataInvalid(_) => "ROUTE_DATA_INVALID",
            RouteError::AreaTooLarge => "ROUTE_AREA_TOO_LARGE",
            RouteError::EmptyArea => "ROUTE_EMPTY_AREA",
            RouteError::Cancelled => "ROUTE_CANCELLED",
            RouteError::NoRoadNear => "ROUTE_NO_ROAD_NEAR",
            RouteError::NotFound => "ROUTE_NOT_FOUND",
            RouteError::OnlineInvalid(_) => "ROUTE_ONLINE_INVALID",
            RouteError::OnlineStatus(_) => "ROUTE_ONLINE_NO_ROUTE",
            RouteError::RegionIndexInvalid(_) => "ROUTE_REGION_INDEX_INVALID",
        }
    }
}

impl From<osmpbf::Error> for RouteError {
    fn from(e: osmpbf::Error) -> Self {
        RouteError::Pbf(e.to_string())
    }
}
