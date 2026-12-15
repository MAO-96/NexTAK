//! MBTiles 1.3（SQLite）讀寫。ATAK 可直接載入點陣 MBTiles，NexTAK 的離線下載也寫成
//! MBTiles，因此下載的區域可以原樣分享給 ATAK 使用者。
//!
//! 規格：<https://github.com/mapbox/mbtiles-spec/blob/master/1.3/spec.md>。
//! `tiles` 表的 `tile_row` 採 TMS（y 由南往北），本模組對外一律用 XYZ 的 y。

use std::path::Path;

use rusqlite::{params, Connection, OpenFlags, OptionalExtension};

use crate::{Bounds, MapDataError, TileFormat, TilePackageInfo};

/// 圖磚座標（XYZ，y 由北往南）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct TileId {
    pub z: u8,
    pub x: u32,
    pub y: u32,
}

impl TileId {
    fn tms_row(self) -> u32 {
        (1u32 << self.z) - 1 - self.y
    }
}

/// 讀取 MBTiles 中繼資料。缺 `minzoom`／`maxzoom` 時由 `tiles` 表推算。
pub fn read_info(path: &Path) -> Result<TilePackageInfo, MapDataError> {
    let conn = Connection::open_with_flags(path, OpenFlags::SQLITE_OPEN_READ_ONLY)
        .map_err(|e| MapDataError::InvalidMbtiles(e.to_string()))?;
    let meta = |key: &str| -> Result<Option<String>, MapDataError> {
        conn.query_row(
            "SELECT value FROM metadata WHERE name = ?1",
            params![key],
            |r| r.get::<_, String>(0),
        )
        .optional()
        .map_err(|e| MapDataError::InvalidMbtiles(e.to_string()))
    };

    let mut format = meta("format")?
        .map(|f| TileFormat::parse(&f))
        .unwrap_or(TileFormat::Unknown);
    let (db_min, db_max): (Option<i64>, Option<i64>) = conn
        .query_row(
            "SELECT MIN(zoom_level), MAX(zoom_level) FROM tiles",
            [],
            |r| Ok((r.get(0)?, r.get(1)?)),
        )
        .map_err(|e| MapDataError::InvalidMbtiles(e.to_string()))?;
    if format == TileFormat::Unknown {
        format = sniff_format(&conn)?;
    }
    let zoom = |key: &str, fallback: Option<i64>| -> Result<u8, MapDataError> {
        let v = meta(key)?
            .and_then(|s| s.trim().parse::<f64>().ok().map(|f| f as i64))
            .or(fallback)
            .unwrap_or(0);
        u8::try_from(v.clamp(0, 24)).map_err(|_| MapDataError::InvalidValue("zoom"))
    };
    let min_zoom = zoom("minzoom", db_min)?;
    let max_zoom = zoom("maxzoom", db_max)?.max(min_zoom);
    let bounds = meta("bounds")?.and_then(|b| parse_bounds(&b));

    Ok(TilePackageInfo {
        name: meta("name")?.filter(|s| !s.trim().is_empty()),
        format,
        min_zoom,
        max_zoom,
        bounds,
        attribution: meta("attribution")?.filter(|s| !s.trim().is_empty()),
    })
}

/// 沒有 `format` 中繼資料時，看第一張圖磚的檔頭判斷。
fn sniff_format(conn: &Connection) -> Result<TileFormat, MapDataError> {
    let data: Option<Vec<u8>> = conn
        .query_row("SELECT tile_data FROM tiles LIMIT 1", [], |r| r.get(0))
        .optional()
        .map_err(|e| MapDataError::InvalidMbtiles(e.to_string()))?;
    Ok(match data.as_deref() {
        Some([0x89, b'P', b'N', b'G', ..]) => TileFormat::Png,
        Some([0xFF, 0xD8, ..]) => TileFormat::Jpeg,
        Some([b'R', b'I', b'F', b'F', _, _, _, _, b'W', b'E', b'B', b'P', ..]) => TileFormat::Webp,
        // gzip 壓縮的向量圖磚。
        Some([0x1F, 0x8B, ..]) => TileFormat::Pbf,
        _ => TileFormat::Unknown,
    })
}

fn parse_bounds(s: &str) -> Option<Bounds> {
    let v: Vec<f64> = s
        .split(',')
        .filter_map(|p| p.trim().parse::<f64>().ok())
        .collect();
    match v.as_slice() {
        [west, south, east, north] => Some(Bounds {
            west: *west,
            south: *south,
            east: *east,
            north: *north,
        }),
        _ => None,
    }
}

/// 建立（或沿用）離線下載用的 MBTiles。已存在時保留既有圖磚，以便暫停後續傳。
pub fn create(path: &Path, info: &TilePackageInfo) -> Result<(), MapDataError> {
    let conn = Connection::open(path)?;
    conn.execute_batch(
        "CREATE TABLE IF NOT EXISTS metadata (name TEXT PRIMARY KEY, value TEXT);
         CREATE TABLE IF NOT EXISTS tiles (zoom_level INTEGER, tile_column INTEGER,
             tile_row INTEGER, tile_data BLOB,
             PRIMARY KEY (zoom_level, tile_column, tile_row));",
    )?;
    let put = |k: &str, v: String| -> Result<(), MapDataError> {
        conn.execute(
            "INSERT OR REPLACE INTO metadata (name, value) VALUES (?1, ?2)",
            params![k, v],
        )?;
        Ok(())
    };
    put("name", info.name.clone().unwrap_or_else(|| "NexTAK".into()))?;
    put("format", info.format.as_str().into())?;
    put("type", "baselayer".into())?;
    put("version", "1".into())?;
    put("minzoom", info.min_zoom.to_string())?;
    put("maxzoom", info.max_zoom.to_string())?;
    if let Some(b) = info.bounds {
        put(
            "bounds",
            format!("{},{},{},{}", b.west, b.south, b.east, b.north),
        )?;
    }
    if let Some(a) = &info.attribution {
        put("attribution", a.clone())?;
    }
    Ok(())
}

/// 批次寫入圖磚（單一交易）。
pub fn put_tiles(path: &Path, tiles: &[(TileId, Vec<u8>)]) -> Result<(), MapDataError> {
    let mut conn = Connection::open(path)?;
    let tx = conn.transaction()?;
    {
        let mut stmt = tx.prepare(
            "INSERT OR REPLACE INTO tiles (zoom_level, tile_column, tile_row, tile_data)
             VALUES (?1, ?2, ?3, ?4)",
        )?;
        for (id, data) in tiles {
            stmt.execute(params![id.z, id.x, id.tms_row(), data])?;
        }
    }
    tx.commit()?;
    Ok(())
}

/// 回傳 `tiles` 中尚未存在於檔案的圖磚（續傳用）。
pub fn missing_tiles(path: &Path, tiles: &[TileId]) -> Result<Vec<TileId>, MapDataError> {
    let conn = Connection::open_with_flags(path, OpenFlags::SQLITE_OPEN_READ_ONLY)?;
    let mut stmt = conn.prepare(
        "SELECT 1 FROM tiles WHERE zoom_level = ?1 AND tile_column = ?2 AND tile_row = ?3",
    )?;
    let mut out = Vec::new();
    for id in tiles {
        if !stmt.exists(params![id.z, id.x, id.tms_row()])? {
            out.push(*id);
        }
    }
    Ok(out)
}

/// 檔案內的圖磚數與總位元組數。
pub fn stats(path: &Path) -> Result<(u64, u64), MapDataError> {
    let conn = Connection::open_with_flags(path, OpenFlags::SQLITE_OPEN_READ_ONLY)?;
    let (n, bytes): (i64, Option<i64>) = conn.query_row(
        "SELECT COUNT(*), SUM(LENGTH(tile_data)) FROM tiles",
        [],
        |r| Ok((r.get(0)?, r.get(1)?)),
    )?;
    Ok((n as u64, bytes.unwrap_or(0) as u64))
}

#[cfg(test)]
mod tests {
    use super::*;

    const PNG: &[u8] = &[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A];

    #[test]
    fn write_then_read_and_resume() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("area.mbtiles");
        let info = TilePackageInfo {
            name: Some("區域 A".into()),
            format: TileFormat::Png,
            min_zoom: 1,
            max_zoom: 2,
            bounds: Some(Bounds {
                west: 120.0,
                south: 22.0,
                east: 122.0,
                north: 25.0,
            }),
            attribution: Some("© test".into()),
        };
        create(&path, &info).unwrap();
        let a = TileId { z: 1, x: 1, y: 0 };
        let b = TileId { z: 2, x: 3, y: 1 };
        assert_eq!(missing_tiles(&path, &[a, b]).unwrap(), vec![a, b]);
        put_tiles(&path, &[(a, PNG.to_vec())]).unwrap();
        assert_eq!(missing_tiles(&path, &[a, b]).unwrap(), vec![b]);
        assert_eq!(stats(&path).unwrap(), (1, PNG.len() as u64));

        // 重新建立（續傳）不清除既有圖磚。
        create(&path, &info).unwrap();
        assert_eq!(stats(&path).unwrap().0, 1);

        assert_eq!(read_info(&path).unwrap(), info);
        // y=0 在 z1 的 TMS 列為 1。
        let conn = Connection::open(&path).unwrap();
        let row: i64 = conn
            .query_row("SELECT tile_row FROM tiles", [], |r| r.get(0))
            .unwrap();
        assert_eq!(row, 1);
    }

    #[test]
    fn infer_missing_metadata() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("bare.mbtiles");
        let conn = Connection::open(&path).unwrap();
        conn.execute_batch(
            "CREATE TABLE metadata (name TEXT, value TEXT);
             CREATE TABLE tiles (zoom_level INTEGER, tile_column INTEGER, tile_row INTEGER, tile_data BLOB);",
        )
        .unwrap();
        conn.execute(
            "INSERT INTO tiles VALUES (3, 1, 1, ?1), (9, 1, 1, ?1)",
            params![vec![0xFFu8, 0xD8, 0xFF]],
        )
        .unwrap();
        drop(conn);
        let i = read_info(&path).unwrap();
        assert_eq!((i.min_zoom, i.max_zoom), (3, 9));
        assert_eq!(i.format, TileFormat::Jpeg);
        assert_eq!(i.name, None);
    }

    #[test]
    fn not_mbtiles() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("x.mbtiles");
        std::fs::write(&path, b"hello").unwrap();
        assert_eq!(
            read_info(&path).unwrap_err().code(),
            "MAPDATA_INVALID_MBTILES"
        );
    }
}
