//! PMTiles v3 檔頭（固定 127 位元組）。
//!
//! 規格：<https://github.com/protomaps/PMTiles/blob/main/spec/v3/spec.md>。
//! 顯示交給 MapLibre 原生的 `pmtiles://` 協定；這裡只讀格式、縮放範圍與邊界，供 App 建樣式。

use std::io::Read;
use std::path::Path;

use crate::{Bounds, MapDataError, TileFormat, TilePackageInfo};

const HEADER_LEN: usize = 127;

pub fn read_info(path: &Path) -> Result<TilePackageInfo, MapDataError> {
    let mut buf = [0u8; HEADER_LEN];
    let mut f = std::fs::File::open(path)?;
    f.read_exact(&mut buf)
        .map_err(|_| MapDataError::InvalidPmtiles)?;
    parse_header(&buf)
}

pub fn parse_header(h: &[u8]) -> Result<TilePackageInfo, MapDataError> {
    if h.len() < HEADER_LEN || &h[0..7] != b"PMTiles" || h[7] != 3 {
        return Err(MapDataError::InvalidPmtiles);
    }
    let format = match h[99] {
        1 => TileFormat::Pbf,
        2 => TileFormat::Png,
        3 => TileFormat::Jpeg,
        4 => TileFormat::Webp,
        _ => TileFormat::Unknown,
    };
    let e7 = |o: usize| i32::from_le_bytes([h[o], h[o + 1], h[o + 2], h[o + 3]]) as f64 / 1e7;
    let (min_zoom, max_zoom) = (h[100].min(24), h[101].min(24));
    if min_zoom > max_zoom {
        return Err(MapDataError::InvalidPmtiles);
    }
    Ok(TilePackageInfo {
        name: None,
        format,
        min_zoom,
        max_zoom,
        bounds: Some(Bounds {
            west: e7(102),
            south: e7(106),
            east: e7(110),
            north: e7(114),
        }),
        attribution: None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn header(tile_type: u8, minz: u8, maxz: u8) -> Vec<u8> {
        let mut h = vec![0u8; HEADER_LEN];
        h[0..7].copy_from_slice(b"PMTiles");
        h[7] = 3;
        h[99] = tile_type;
        h[100] = minz;
        h[101] = maxz;
        for (o, v) in [
            (102, 1200000000i32),
            (106, 220000000),
            (110, 1220000000),
            (114, 250000000),
        ] {
            h[o..o + 4].copy_from_slice(&v.to_le_bytes());
        }
        h
    }

    #[test]
    fn parses_v3_header() {
        let i = parse_header(&header(2, 0, 14)).unwrap();
        assert_eq!(i.format, TileFormat::Png);
        assert_eq!((i.min_zoom, i.max_zoom), (0, 14));
        let b = i.bounds.unwrap();
        assert_eq!(
            (b.west, b.south, b.east, b.north),
            (120.0, 22.0, 122.0, 25.0)
        );
        assert!(parse_header(&header(1, 0, 14)).unwrap().format.is_vector());
    }

    #[test]
    fn rejects_other_files() {
        assert!(parse_header(b"SQLite format 3").is_err());
        let mut v2 = header(2, 0, 1);
        v2[7] = 2;
        assert_eq!(
            parse_header(&v2).unwrap_err().code(),
            "MAPDATA_INVALID_PMTILES"
        );
    }
}
