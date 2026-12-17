//! NexTAK 圖資模組：讀取與 ATAK 相同的地圖來源與圖資包，並寫入離線 MBTiles。
//!
//! - [`atak_source`]：ATAK／MOBAC 地圖來源 XML（`customMapSource`、`customWmsMapSource`）
//!   轉成與地圖引擎無關的 [`TileSource`]（URL 樣板已換成 MapLibre 的 `{z}/{x}/{y}` 寫法）。
//! - [`mbtiles`]：MBTiles 1.3 讀取中繼資料、建立與寫入圖磚（離線下載用）。
//! - [`pmtiles`]：PMTiles v3 檔頭。
//! - [`package`]：ZIP 地圖包（含 ATAK Data Package）取出地圖檔。
//! - [`terrain`]：Terrarium 高程圖磚與通視分析（ROADMAP 1.24）。
//!
//! 只回傳錯誤碼（[`MapDataError::code`]），使用者看得到的文字由 App 的 ARB 提供（ADR-017）。

pub mod atak_source;
pub mod error;
pub mod mbtiles;
pub mod package;
pub mod pmtiles;
pub mod terrain;

pub use error::MapDataError;

/// 經緯度範圍（WGS84，度）。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Bounds {
    pub west: f64,
    pub south: f64,
    pub east: f64,
    pub north: f64,
}

/// 圖磚格式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TileFormat {
    Png,
    Jpeg,
    Webp,
    /// 向量圖磚（Mapbox Vector Tile）。
    Pbf,
    Unknown,
}

impl TileFormat {
    /// 由 MBTiles `format`、ATAK `tileType` 等字串判斷。
    pub fn parse(s: &str) -> Self {
        match s.trim().to_ascii_lowercase().as_str() {
            "png" | "image/png" => Self::Png,
            "jpg" | "jpeg" | "image/jpeg" => Self::Jpeg,
            "webp" | "image/webp" => Self::Webp,
            "pbf" | "mvt" | "application/x-protobuf" => Self::Pbf,
            _ => Self::Unknown,
        }
    }

    /// MBTiles `format` 中繼資料的寫法。
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Png => "png",
            Self::Jpeg => "jpg",
            Self::Webp => "webp",
            Self::Pbf => "pbf",
            Self::Unknown => "unknown",
        }
    }

    pub fn is_vector(self) -> bool {
        self == Self::Pbf
    }
}

/// 線上圖磚來源（由 ATAK 地圖來源 XML 轉換而來）。
#[derive(Debug, Clone, PartialEq)]
pub struct TileSource {
    pub name: String,
    /// MapLibre 圖磚 URL 樣板，可能多個（ATAK `serverParts` 展開）。
    pub tile_urls: Vec<String>,
    /// `true` 表示 y 軸由南往北（TMS，ATAK `invertYCoordinate`）。
    pub tms: bool,
    pub min_zoom: u8,
    pub max_zoom: u8,
    pub format: TileFormat,
    /// `#RRGGBB`，無則 `None`。
    pub background_color: Option<String>,
    pub bounds: Option<Bounds>,
    /// 是否為 WMS 來源（影響是否能離線下載：WMS 一律可下，但每格都是動態產生）。
    pub is_wms: bool,
}

/// 離線圖資包（MBTiles、PMTiles）的中繼資料。
#[derive(Debug, Clone, PartialEq)]
pub struct TilePackageInfo {
    pub name: Option<String>,
    pub format: TileFormat,
    pub min_zoom: u8,
    pub max_zoom: u8,
    pub bounds: Option<Bounds>,
    pub attribution: Option<String>,
}
