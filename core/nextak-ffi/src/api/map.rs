//! 圖資 API：ATAK 地圖來源 XML、MBTiles／PMTiles 中繼資料、離線下載寫入 MBTiles、ZIP 地圖包。
//!
//! 錯誤一律以 `anyhow` 回傳，訊息開頭是穩定錯誤碼（`MAPDATA_*`），App 據此顯示 ARB 文字（ADR-017）。

use std::path::Path;

use nextak_mapdata::mbtiles::TileId;
use nextak_mapdata::package::MapFileKind;
use nextak_mapdata::{atak_source, mbtiles, package, pmtiles, MapDataError};

pub use nextak_mapdata::TileFormat;

#[flutter_rust_bridge::frb(mirror(TileFormat))]
pub enum _TileFormat {
    Png,
    Jpeg,
    Webp,
    Pbf,
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct BoundsDto {
    pub west: f64,
    pub south: f64,
    pub east: f64,
    pub north: f64,
}

impl From<nextak_mapdata::Bounds> for BoundsDto {
    fn from(b: nextak_mapdata::Bounds) -> Self {
        Self {
            west: b.west,
            south: b.south,
            east: b.east,
            north: b.north,
        }
    }
}

impl From<BoundsDto> for nextak_mapdata::Bounds {
    fn from(b: BoundsDto) -> Self {
        Self {
            west: b.west,
            south: b.south,
            east: b.east,
            north: b.north,
        }
    }
}

/// 線上圖磚來源（URL 樣板已是 MapLibre 寫法）。
#[derive(Debug, Clone, PartialEq)]
pub struct TileSourceDto {
    pub name: String,
    pub tile_urls: Vec<String>,
    pub tms: bool,
    pub min_zoom: u8,
    pub max_zoom: u8,
    pub format: TileFormat,
    pub background_color: Option<String>,
    pub bounds: Option<BoundsDto>,
    pub is_wms: bool,
}

/// MBTiles／PMTiles 中繼資料。
#[derive(Debug, Clone, PartialEq)]
pub struct TilePackageInfoDto {
    pub name: Option<String>,
    pub format: TileFormat,
    pub min_zoom: u8,
    pub max_zoom: u8,
    pub bounds: Option<BoundsDto>,
    pub attribution: Option<String>,
}

impl From<nextak_mapdata::TilePackageInfo> for TilePackageInfoDto {
    fn from(i: nextak_mapdata::TilePackageInfo) -> Self {
        Self {
            name: i.name,
            format: i.format,
            min_zoom: i.min_zoom,
            max_zoom: i.max_zoom,
            bounds: i.bounds.map(Into::into),
            attribution: i.attribution,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct TileIdDto {
    pub z: u8,
    pub x: u32,
    pub y: u32,
}

impl From<TileIdDto> for TileId {
    fn from(t: TileIdDto) -> Self {
        TileId {
            z: t.z,
            x: t.x,
            y: t.y,
        }
    }
}

impl From<TileId> for TileIdDto {
    fn from(t: TileId) -> Self {
        TileIdDto {
            z: t.z,
            x: t.x,
            y: t.y,
        }
    }
}

#[derive(Debug, Clone)]
pub struct TileDataDto {
    pub id: TileIdDto,
    pub data: Vec<u8>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MapFileKindDto {
    SourceXml,
    Mbtiles,
    Pmtiles,
}

#[derive(Debug, Clone, PartialEq)]
pub struct ExtractedMapFileDto {
    pub path: String,
    pub kind: MapFileKindDto,
}

/// 把核心錯誤轉成「錯誤碼: 英文說明」。
fn err(e: MapDataError) -> anyhow::Error {
    anyhow::anyhow!("{}: {}", e.code(), e)
}

#[flutter_rust_bridge::frb(sync)]
pub fn parse_atak_map_source(xml: String) -> anyhow::Result<TileSourceDto> {
    let s = atak_source::parse(&xml).map_err(err)?;
    Ok(TileSourceDto {
        name: s.name,
        tile_urls: s.tile_urls,
        tms: s.tms,
        min_zoom: s.min_zoom,
        max_zoom: s.max_zoom,
        format: s.format,
        background_color: s.background_color,
        bounds: s.bounds.map(Into::into),
        is_wms: s.is_wms,
    })
}

pub fn read_mbtiles_info(path: String) -> anyhow::Result<TilePackageInfoDto> {
    Ok(mbtiles::read_info(Path::new(&path)).map_err(err)?.into())
}

pub fn read_pmtiles_info(path: String) -> anyhow::Result<TilePackageInfoDto> {
    Ok(pmtiles::read_info(Path::new(&path)).map_err(err)?.into())
}

/// 建立離線下載用的 MBTiles；檔案已存在時保留圖磚（續傳）。
pub fn mbtiles_create(path: String, info: TilePackageInfoDto) -> anyhow::Result<()> {
    let info = nextak_mapdata::TilePackageInfo {
        name: info.name,
        format: info.format,
        min_zoom: info.min_zoom,
        max_zoom: info.max_zoom,
        bounds: info.bounds.map(Into::into),
        attribution: info.attribution,
    };
    mbtiles::create(Path::new(&path), &info).map_err(err)
}

pub fn mbtiles_put_tiles(path: String, tiles: Vec<TileDataDto>) -> anyhow::Result<()> {
    let tiles: Vec<(TileId, Vec<u8>)> = tiles.into_iter().map(|t| (t.id.into(), t.data)).collect();
    mbtiles::put_tiles(Path::new(&path), &tiles).map_err(err)
}

pub fn mbtiles_missing_tiles(
    path: String,
    tiles: Vec<TileIdDto>,
) -> anyhow::Result<Vec<TileIdDto>> {
    let ids: Vec<TileId> = tiles.into_iter().map(Into::into).collect();
    Ok(mbtiles::missing_tiles(Path::new(&path), &ids)
        .map_err(err)?
        .into_iter()
        .map(Into::into)
        .collect())
}

/// 回傳 `[圖磚數, 位元組數]`。
pub fn mbtiles_stats(path: String) -> anyhow::Result<Vec<u64>> {
    let (n, b) = mbtiles::stats(Path::new(&path)).map_err(err)?;
    Ok(vec![n, b])
}

pub fn extract_map_package(
    zip_path: String,
    dest_dir: String,
) -> anyhow::Result<Vec<ExtractedMapFileDto>> {
    Ok(package::extract(Path::new(&zip_path), Path::new(&dest_dir))
        .map_err(err)?
        .into_iter()
        .map(|(p, k)| ExtractedMapFileDto {
            path: p.to_string_lossy().into_owned(),
            kind: match k {
                MapFileKind::SourceXml => MapFileKindDto::SourceXml,
                MapFileKind::Mbtiles => MapFileKindDto::Mbtiles,
                MapFileKind::Pmtiles => MapFileKindDto::Pmtiles,
            },
        })
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors_carry_code_prefix() {
        let e = parse_atak_map_source("<kml/>".into()).unwrap_err();
        assert!(e.to_string().starts_with("MAPDATA_NOT_MAP_SOURCE: "));
    }

    #[test]
    fn mbtiles_roundtrip_via_ffi() {
        let dir = std::env::temp_dir().join(format!("nextak-ffi-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("t.mbtiles").to_string_lossy().into_owned();
        let _ = std::fs::remove_file(&path);
        let info = TilePackageInfoDto {
            name: Some("t".into()),
            format: TileFormat::Png,
            min_zoom: 0,
            max_zoom: 1,
            bounds: None,
            attribution: None,
        };
        mbtiles_create(path.clone(), info.clone()).unwrap();
        let id = TileIdDto { z: 0, x: 0, y: 0 };
        mbtiles_put_tiles(
            path.clone(),
            vec![TileDataDto {
                id,
                data: vec![1, 2, 3],
            }],
        )
        .unwrap();
        assert!(mbtiles_missing_tiles(path.clone(), vec![id])
            .unwrap()
            .is_empty());
        assert_eq!(mbtiles_stats(path.clone()).unwrap(), vec![1, 3]);
        assert_eq!(
            read_mbtiles_info(path.clone()).unwrap().format,
            TileFormat::Png
        );
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
