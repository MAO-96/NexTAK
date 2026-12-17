use thiserror::Error;

/// 圖資錯誤。訊息為英文開發者訊息；App 以 [`MapDataError::code`] 對應 ARB 文字（ADR-017）。
#[derive(Debug, Error)]
pub enum MapDataError {
    #[error("invalid XML: {0}")]
    InvalidXml(String),
    #[error("not an ATAK map source (customMapSource / customWmsMapSource)")]
    NotMapSource,
    #[error("map source is missing required element: {0}")]
    MissingElement(&'static str),
    #[error("unsupported map source: {0}")]
    UnsupportedSource(String),
    #[error("unsupported coordinate system EPSG:{0}")]
    UnsupportedCrs(u32),
    #[error("invalid value for {0}")]
    InvalidValue(&'static str),
    #[error("not a valid MBTiles file: {0}")]
    InvalidMbtiles(String),
    #[error("not a valid PMTiles v3 file")]
    InvalidPmtiles,
    #[error("invalid package: {0}")]
    InvalidPackage(String),
    #[error("package contains no map files")]
    EmptyPackage,
    #[error("invalid terrain tile: {0}")]
    InvalidTerrain(String),
    #[error("terrain tiles missing")]
    TerrainMissing,
    #[error("line of sight too long: {0} m")]
    TerrainTooFar(f64),
    #[error("area needs too much elevation data")]
    TerrainTooLarge,
    #[error("area crosses the map edge or the 180th meridian")]
    TerrainUnsupportedArea,
    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
    #[error("database error: {0}")]
    Db(#[from] rusqlite::Error),
}

impl MapDataError {
    /// 穩定的錯誤碼，App 依此顯示在地化訊息。
    pub fn code(&self) -> &'static str {
        match self {
            Self::InvalidXml(_) => "MAPDATA_INVALID_XML",
            Self::NotMapSource => "MAPDATA_NOT_MAP_SOURCE",
            Self::MissingElement(_) => "MAPDATA_MISSING_ELEMENT",
            Self::UnsupportedSource(_) => "MAPDATA_UNSUPPORTED_SOURCE",
            Self::UnsupportedCrs(_) => "MAPDATA_UNSUPPORTED_CRS",
            Self::InvalidValue(_) => "MAPDATA_INVALID_VALUE",
            Self::InvalidMbtiles(_) => "MAPDATA_INVALID_MBTILES",
            Self::InvalidPmtiles => "MAPDATA_INVALID_PMTILES",
            Self::InvalidPackage(_) => "MAPDATA_INVALID_PACKAGE",
            Self::EmptyPackage => "MAPDATA_EMPTY_PACKAGE",
            Self::InvalidTerrain(_) => "TERRAIN_INVALID",
            Self::TerrainMissing => "TERRAIN_MISSING",
            Self::TerrainTooFar(_) => "TERRAIN_TOO_FAR",
            Self::TerrainTooLarge => "TERRAIN_TOO_MANY_TILES",
            Self::TerrainUnsupportedArea => "TERRAIN_UNSUPPORTED_AREA",
            Self::Io(_) => "MAPDATA_IO",
            Self::Db(_) => "MAPDATA_DB",
        }
    }
}
