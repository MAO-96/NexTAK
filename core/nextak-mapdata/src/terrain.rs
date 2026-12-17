//! 地形高程與通視分析（ROADMAP 1.24）。
//!
//! 高程來源為 Terrarium 編碼的 PNG 高程圖磚（每像素 `(R × 256 + G + B / 256) − 32768` 公尺），
//! 存在本機 MBTiles（[`TERRAIN_ZOOM`] 層）。App 負責下載缺少的圖磚，本模組只讀本機檔案，
//! 因此下載過的區域可離線分析。
//!
//! 通視計算：在兩點連線上每隔約一個像素取樣地面高程，視線為觀測點與目標點（各加上離地高度）
//! 的直線，並扣除地球曲率與大氣折射（等效地球半徑 `R / (1 − k)`，k = 0.13）。任何一點地面高於
//! 視線即為被遮蔽。高程資料多為地表模型，含部分建物與樹冠，結果只供參考。

use std::collections::HashMap;
use std::f64::consts::PI;
use std::path::Path;

use rusqlite::{params, Connection, OpenFlags, OptionalExtension};

use crate::mbtiles::TileId;
use crate::MapDataError;

/// 高程圖磚使用的縮放層級（赤道約 38 公尺／像素）。
pub const TERRAIN_ZOOM: u8 = 12;
/// 通視分析的最大距離（公尺）。
pub const MAX_LOS_DISTANCE_M: f64 = 50_000.0;
/// 圖表用的剖面最多點數。
pub const MAX_PROFILE_POINTS: usize = 200;

const TILE_SIZE: usize = 256;
const EARTH_RADIUS_M: f64 = 6_371_008.8;
/// 大氣折射係數。
const REFRACTION_K: f64 = 0.13;

/// 一個解碼後的高程圖磚（256 × 256，公尺，列優先）。
#[derive(Debug, Clone)]
pub struct ElevationTile(Vec<f32>);

impl ElevationTile {
    fn at(&self, px: usize, py: usize) -> f64 {
        f64::from(self.0[py * TILE_SIZE + px])
    }
}

/// Terrarium PNG → 高程圖磚。
pub fn decode_terrarium(png_bytes: &[u8]) -> Result<ElevationTile, MapDataError> {
    let bad = |m: &str| MapDataError::InvalidTerrain(m.to_string());
    let mut decoder = png::Decoder::new(std::io::Cursor::new(png_bytes));
    decoder.set_transformations(png::Transformations::EXPAND | png::Transformations::STRIP_16);
    let mut reader = decoder.read_info().map_err(|e| bad(&e.to_string()))?;
    let size = reader
        .output_buffer_size()
        .ok_or_else(|| bad("image too large"))?;
    let mut buf = vec![0u8; size];
    let info = reader
        .next_frame(&mut buf)
        .map_err(|e| bad(&e.to_string()))?;
    if info.width as usize != TILE_SIZE || info.height as usize != TILE_SIZE {
        return Err(bad("tile must be 256x256"));
    }
    let channels = match info.color_type {
        png::ColorType::Rgb => 3,
        png::ColorType::Rgba => 4,
        _ => return Err(bad("tile must be RGB")),
    };
    let mut out = Vec::with_capacity(TILE_SIZE * TILE_SIZE);
    for row in buf[..info.buffer_size()].chunks(info.line_size) {
        for px in row[..TILE_SIZE * channels].chunks(channels) {
            let v = f64::from(px[0]) * 256.0 + f64::from(px[1]) + f64::from(px[2]) / 256.0;
            out.push((v - 32768.0) as f32);
        }
    }
    Ok(ElevationTile(out))
}

/// 高程 → Terrarium 像素（測試與產生假資料用）。
pub fn encode_terrarium_pixel(elevation_m: f64) -> [u8; 3] {
    let v = (elevation_m + 32768.0).clamp(0.0, 65535.996);
    let r = (v / 256.0).floor();
    let g = (v - r * 256.0).floor();
    let b = ((v - r * 256.0 - g) * 256.0).floor();
    [r as u8, g as u8, b as u8]
}

/// 全域像素座標（`TERRAIN_ZOOM` 層，像素中心為 .5）。
fn global_pixel(lat: f64, lon: f64) -> (f64, f64) {
    let n = f64::from(1u32 << TERRAIN_ZOOM) * TILE_SIZE as f64;
    let lat = lat.clamp(-85.05112878, 85.05112878).to_radians();
    let x = (lon + 180.0) / 360.0 * n;
    let y = (1.0 - (lat.tan() + 1.0 / lat.cos()).ln() / PI) / 2.0 * n;
    (x, y)
}

fn tile_of_pixel(gx: i64, gy: i64) -> Option<(TileId, usize, usize)> {
    let max = i64::from(1u32 << TERRAIN_ZOOM) * TILE_SIZE as i64;
    if gy < 0 || gy >= max {
        return None;
    }
    let gx = gx.rem_euclid(max);
    let t = TILE_SIZE as i64;
    Some((
        TileId {
            z: TERRAIN_ZOOM,
            x: (gx / t) as u32,
            y: (gy / t) as u32,
        },
        (gx % t) as usize,
        (gy % t) as usize,
    ))
}

/// 雙線性內插會用到的四個像素。
fn neighbours(lat: f64, lon: f64) -> ([(i64, i64); 4], f64, f64) {
    let (x, y) = global_pixel(lat, lon);
    let (x0, y0) = ((x - 0.5).floor(), (y - 0.5).floor());
    let (fx, fy) = (x - 0.5 - x0, y - 0.5 - y0);
    let (x0, y0) = (x0 as i64, y0 as i64);
    (
        [(x0, y0), (x0 + 1, y0), (x0, y0 + 1), (x0 + 1, y0 + 1)],
        fx,
        fy,
    )
}

/// 兩點間的大圓距離（公尺）。
pub fn distance_m(a: (f64, f64), b: (f64, f64)) -> f64 {
    let (la1, la2) = (a.0.to_radians(), b.0.to_radians());
    let dla = la2 - la1;
    let dlo = (b.1 - a.1).to_radians();
    let h = (dla / 2.0).sin().powi(2) + la1.cos() * la2.cos() * (dlo / 2.0).sin().powi(2);
    2.0 * EARTH_RADIUS_M * h.sqrt().asin()
}

fn sample_count(dist: f64, lat: f64) -> usize {
    // 約每半個像素取樣一次。
    let pixel_m = 2.0 * PI * EARTH_RADIUS_M * lat.to_radians().cos()
        / (f64::from(1u32 << TERRAIN_ZOOM) * 256.0);
    ((dist / (pixel_m / 2.0)).ceil() as usize).clamp(2, 4000)
}

/// 兩點連線上的點；經度走短邊（跨 180° 經線時不繞地球一圈）。
fn lerp(a: (f64, f64), b: (f64, f64), t: f64) -> (f64, f64) {
    let mut dlon = b.1 - a.1;
    if dlon > 180.0 {
        dlon -= 360.0;
    } else if dlon < -180.0 {
        dlon += 360.0;
    }
    let mut lon = a.1 + dlon * t;
    if lon > 180.0 {
        lon -= 360.0;
    } else if lon < -180.0 {
        lon += 360.0;
    }
    (a.0 + (b.0 - a.0) * t, lon)
}

fn check_points(a: (f64, f64), b: (f64, f64)) -> Result<f64, MapDataError> {
    for (lat, lon) in [a, b] {
        if !(-85.0..=85.0).contains(&lat) || !(-180.0..=180.0).contains(&lon) {
            return Err(MapDataError::InvalidTerrain(
                "coordinate out of range".into(),
            ));
        }
    }
    let d = distance_m(a, b);
    if d > MAX_LOS_DISTANCE_M {
        return Err(MapDataError::TerrainTooFar(d));
    }
    Ok(d)
}

/// 計算 `a`→`b` 通視需要的高程圖磚（含內插用的相鄰圖磚）。
pub fn tiles_for_line(a: (f64, f64), b: (f64, f64)) -> Result<Vec<TileId>, MapDataError> {
    let d = check_points(a, b)?;
    let n = sample_count(d, (a.0 + b.0) / 2.0);
    let mut out: Vec<TileId> = Vec::new();
    for i in 0..=n {
        let (lat, lon) = lerp(a, b, i as f64 / n as f64);
        for (gx, gy) in neighbours(lat, lon).0 {
            if let Some((t, _, _)) = tile_of_pixel(gx, gy) {
                if !out.contains(&t) {
                    out.push(t);
                }
            }
        }
    }
    Ok(out)
}

/// 從本機 MBTiles 讀高程的查詢器（快取解碼後的圖磚）。
pub struct TerrainReader {
    conn: Connection,
    cache: HashMap<TileId, Option<ElevationTile>>,
}

impl TerrainReader {
    pub fn open(path: &Path) -> Result<Self, MapDataError> {
        let conn = Connection::open_with_flags(path, OpenFlags::SQLITE_OPEN_READ_ONLY)?;
        Ok(Self {
            conn,
            cache: HashMap::new(),
        })
    }

    fn tile(&mut self, id: TileId) -> Result<Option<&ElevationTile>, MapDataError> {
        if !self.cache.contains_key(&id) {
            let row = (1u32 << id.z) - 1 - id.y;
            let data: Option<Vec<u8>> = self
                .conn
                .query_row(
                    "SELECT tile_data FROM tiles WHERE zoom_level = ?1 AND tile_column = ?2 AND tile_row = ?3",
                    params![id.z, id.x, row],
                    |r| r.get(0),
                )
                .optional()?;
            let tile = data.map(|d| decode_terrarium(&d)).transpose()?;
            self.cache.insert(id, tile);
        }
        Ok(self.cache[&id].as_ref())
    }

    /// 某點的地面高程（公尺，雙線性內插）；缺圖磚時為 None。
    pub fn elevation(&mut self, lat: f64, lon: f64) -> Result<Option<f64>, MapDataError> {
        let (px, fx, fy) = neighbours(lat, lon);
        let mut v = [0.0; 4];
        for (i, (gx, gy)) in px.into_iter().enumerate() {
            let Some((id, x, y)) = tile_of_pixel(gx, gy) else {
                return Ok(None);
            };
            match self.tile(id)? {
                Some(t) => v[i] = t.at(x, y),
                None => return Ok(None),
            }
        }
        let top = v[0] * (1.0 - fx) + v[1] * fx;
        let bottom = v[2] * (1.0 - fx) + v[3] * fx;
        Ok(Some(top * (1.0 - fy) + bottom * fy))
    }
}

/// 剖面上的一點。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ProfilePoint {
    /// 離觀測點的距離（公尺）。
    pub distance_m: f64,
    /// 地面高程（公尺）。
    pub ground_m: f64,
    /// 該處的視線高度（公尺，已扣除地球曲率與折射，可直接與地面比較）。
    pub sight_m: f64,
}

/// 通視結果。
#[derive(Debug, Clone, PartialEq)]
pub struct LosResult {
    pub visible: bool,
    pub distance_m: f64,
    /// 觀測點與目標點的地面高程。
    pub observer_ground_m: f64,
    pub target_ground_m: f64,
    /// 第一個遮蔽點（緯度、經度、離觀測點距離）；看得到時為 None。
    pub blocked_at: Option<(f64, f64, f64)>,
    /// 視線最低餘裕（視線高度減地面，負值表示被遮蔽的最大深度）。
    pub min_clearance_m: f64,
    /// 圖表用剖面（最多 [`MAX_PROFILE_POINTS`] 點，包含兩端與第一個遮蔽點附近）。
    pub profile: Vec<ProfilePoint>,
}

/// `a` 觀測、`b` 目標的通視分析。`observer_height_m`、`target_height_m` 為離地高度。
/// 缺高程圖磚時回傳 [`MapDataError::TerrainMissing`]。
pub fn line_of_sight(
    reader: &mut TerrainReader,
    a: (f64, f64),
    b: (f64, f64),
    observer_height_m: f64,
    target_height_m: f64,
) -> Result<LosResult, MapDataError> {
    let d = check_points(a, b)?;
    for h in [observer_height_m, target_height_m] {
        if !h.is_finite() || !(0.0..=10_000.0).contains(&h) {
            return Err(MapDataError::InvalidTerrain("height out of range".into()));
        }
    }
    let n = sample_count(d, (a.0 + b.0) / 2.0);
    let mut ground = Vec::with_capacity(n + 1);
    for i in 0..=n {
        let (lat, lon) = lerp(a, b, i as f64 / n as f64);
        match reader.elevation(lat, lon)? {
            Some(h) => ground.push(h),
            None => return Err(MapDataError::TerrainMissing),
        }
    }
    let h0 = ground[0] + observer_height_m;
    let h1 = ground[n] + target_height_m;
    let r_eff = EARTH_RADIUS_M / (1.0 - REFRACTION_K);
    let mut points = Vec::with_capacity(n + 1);
    let mut blocked: Option<usize> = None;
    let mut min_clear = f64::INFINITY;
    for (i, g) in ground.iter().enumerate() {
        let t = i as f64 / n as f64;
        let dist = d * t;
        // 地球曲率：中間地面相對於兩端連線隆起 d1·d2 / 2R'。
        let bulge = dist * (d - dist) / (2.0 * r_eff);
        let sight = h0 + (h1 - h0) * t - bulge;
        points.push(ProfilePoint {
            distance_m: dist,
            ground_m: *g,
            sight_m: sight,
        });
        // 兩端點本身不算遮蔽。
        if i == 0 || i == n {
            continue;
        }
        let clear = sight - g;
        min_clear = min_clear.min(clear);
        if clear < 0.0 && blocked.is_none() {
            blocked = Some(i);
        }
    }
    if !min_clear.is_finite() {
        min_clear = 0.0;
    }
    let blocked_at = blocked.map(|i| {
        let (lat, lon) = lerp(a, b, i as f64 / n as f64);
        (lat, lon, points[i].distance_m)
    });
    Ok(LosResult {
        visible: blocked.is_none(),
        distance_m: d,
        observer_ground_m: ground[0],
        target_ground_m: ground[n],
        blocked_at,
        min_clearance_m: min_clear,
        profile: downsample(&points, blocked),
    })
}

/// 等距取樣到最多 [`MAX_PROFILE_POINTS`] 點；保留兩端與第一個遮蔽點。
fn downsample(points: &[ProfilePoint], keep: Option<usize>) -> Vec<ProfilePoint> {
    if points.len() <= MAX_PROFILE_POINTS {
        return points.to_vec();
    }
    let last = points.len() - 1;
    let step = last as f64 / (MAX_PROFILE_POINTS - 1) as f64;
    let mut idx: Vec<usize> = (0..MAX_PROFILE_POINTS)
        .map(|i| ((i as f64 * step).round() as usize).min(last))
        .collect();
    // 每一段取地面最高點，避免山脊被取樣漏掉。
    for w in 1..idx.len() {
        let (s, e) = (idx[w - 1] + 1, idx[w]);
        if e > s && w < idx.len() - 1 {
            if let Some(best) = (s..=e).max_by(|&i, &j| {
                points[i]
                    .ground_m
                    .partial_cmp(&points[j].ground_m)
                    .unwrap_or(std::cmp::Ordering::Equal)
            }) {
                idx[w] = best;
            }
        }
    }
    if let Some(k) = keep {
        if !idx.contains(&k) {
            idx.push(k);
        }
    }
    idx.sort_unstable();
    idx.dedup();
    idx.into_iter().map(|i| points[i]).collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::mbtiles::{create, put_tiles};
    use crate::{TileFormat, TilePackageInfo};

    fn png_tile(f: impl Fn(usize, usize) -> f64) -> Vec<u8> {
        let mut data = Vec::with_capacity(TILE_SIZE * TILE_SIZE * 3);
        for y in 0..TILE_SIZE {
            for x in 0..TILE_SIZE {
                data.extend_from_slice(&encode_terrarium_pixel(f(x, y)));
            }
        }
        let mut out = Vec::new();
        {
            let mut enc = png::Encoder::new(&mut out, TILE_SIZE as u32, TILE_SIZE as u32);
            enc.set_color(png::ColorType::Rgb);
            enc.set_depth(png::BitDepth::Eight);
            let mut w = enc.write_header().unwrap();
            w.write_image_data(&data).unwrap();
        }
        out
    }

    #[test]
    fn terrarium_roundtrip() {
        for h in [-412.0, 0.0, 3952.5, 8848.25] {
            let p = encode_terrarium_pixel(h);
            let v = f64::from(p[0]) * 256.0 + f64::from(p[1]) + f64::from(p[2]) / 256.0 - 32768.0;
            assert!((v - h).abs() < 0.01, "{h} → {v}");
        }
        let t = decode_terrarium(&png_tile(|x, _| x as f64)).unwrap();
        assert_eq!(t.at(10, 3), 10.0);
    }

    /// 建一個 MBTiles：`f(緯度, 經度)` 給地面高程。
    fn terrain_file(
        dir: &Path,
        tiles: &[TileId],
        f: impl Fn(f64, f64) -> f64,
    ) -> std::path::PathBuf {
        let path = dir.join("terrain.mbtiles");
        create(
            &path,
            &TilePackageInfo {
                name: Some("terrain".into()),
                format: TileFormat::Png,
                min_zoom: TERRAIN_ZOOM,
                max_zoom: TERRAIN_ZOOM,
                bounds: None,
                attribution: None,
            },
        )
        .unwrap();
        let n = f64::from(1u32 << TERRAIN_ZOOM) * TILE_SIZE as f64;
        let data: Vec<_> = tiles
            .iter()
            .map(|t| {
                let png = png_tile(|px, py| {
                    let gx = f64::from(t.x) * 256.0 + px as f64 + 0.5;
                    let gy = f64::from(t.y) * 256.0 + py as f64 + 0.5;
                    let lon = gx / n * 360.0 - 180.0;
                    let lat = (PI * (1.0 - 2.0 * gy / n)).sinh().atan().to_degrees();
                    f(lat, lon)
                });
                (*t, png)
            })
            .collect();
        put_tiles(&path, &data).unwrap();
        path
    }

    #[test]
    fn flat_ground_is_visible_and_ridge_blocks() {
        let dir = tempfile::tempdir().unwrap();
        let a = (25.0, 121.50);
        let b = (25.0, 121.55); // 約 5 公里
        let tiles = tiles_for_line(a, b).unwrap();
        assert!(!tiles.is_empty());

        let flat = terrain_file(dir.path(), &tiles, |_, _| 100.0);
        let mut r = TerrainReader::open(&flat).unwrap();
        let res = line_of_sight(&mut r, a, b, 2.0, 2.0).unwrap();
        assert!(res.visible, "{res:?}");
        assert!((res.observer_ground_m - 100.0).abs() < 0.5);
        assert!((res.distance_m - 5045.0).abs() < 50.0);
        assert!(res.profile.len() <= MAX_PROFILE_POINTS);
        drop(r);
        std::fs::remove_file(&flat).unwrap();

        // 中間有一道 60 公尺高的山脊。
        let ridge = terrain_file(dir.path(), &tiles, |_, lon| {
            if (lon - 121.525).abs() < 0.002 {
                160.0
            } else {
                100.0
            }
        });
        let mut r = TerrainReader::open(&ridge).unwrap();
        let res = line_of_sight(&mut r, a, b, 2.0, 2.0).unwrap();
        assert!(!res.visible);
        let (_, lon, dist) = res.blocked_at.unwrap();
        assert!((lon - 121.523).abs() < 0.003, "{lon}");
        assert!(dist > 2000.0 && dist < 2600.0);
        assert!(res.min_clearance_m < -50.0);
        // 遮蔽點保留在剖面中。
        assert!(res
            .profile
            .iter()
            .any(|p| (p.distance_m - dist).abs() < 1.0));
        // 觀測點升高到 200 公尺就看得到。
        let res = line_of_sight(&mut r, a, b, 200.0, 2.0).unwrap();
        assert!(res.visible);
    }

    #[test]
    fn earth_curvature_hides_far_low_target() {
        let dir = tempfile::tempdir().unwrap();
        // 約 40 公里平地、雙方離地 2 公尺：地球曲率擋住。
        let a = (25.0, 121.0);
        let b = (25.0, 121.4);
        let tiles = tiles_for_line(a, b).unwrap();
        let p = terrain_file(dir.path(), &tiles, |_, _| 0.0);
        let mut r = TerrainReader::open(&p).unwrap();
        assert!(!line_of_sight(&mut r, a, b, 2.0, 2.0).unwrap().visible);
        // 觀測點在 100 公尺高（約 41 + 5.4 公里視距）就看得到。
        assert!(line_of_sight(&mut r, a, b, 150.0, 2.0).unwrap().visible);
    }

    #[test]
    fn crossing_antimeridian_takes_short_way() {
        let tiles = tiles_for_line((65.0, 179.95), (65.0, -179.95)).unwrap();
        assert!(tiles.len() <= 4, "{tiles:?}");
        let (_, lon) = lerp((65.0, 179.95), (65.0, -179.95), 0.75);
        assert!((lon - -179.975).abs() < 1e-9);
    }

    #[test]
    fn rejects_bad_heights() {
        let dir = tempfile::tempdir().unwrap();
        let a = (25.0, 121.50);
        let b = (25.0, 121.51);
        let tiles = tiles_for_line(a, b).unwrap();
        let p = terrain_file(dir.path(), &tiles, |_, _| 0.0);
        let mut r = TerrainReader::open(&p).unwrap();
        for h in [f64::NAN, -1.0, f64::INFINITY] {
            assert!(matches!(
                line_of_sight(&mut r, a, b, h, 2.0),
                Err(MapDataError::InvalidTerrain(_))
            ));
        }
    }

    #[test]
    fn missing_tiles_and_too_far() {
        let dir = tempfile::tempdir().unwrap();
        let a = (25.0, 121.50);
        let b = (25.0, 121.70);
        let tiles = tiles_for_line(a, b).unwrap();
        assert!(tiles.len() > 1);
        let p = terrain_file(dir.path(), &tiles[..1], |_, _| 0.0);
        let mut r = TerrainReader::open(&p).unwrap();
        assert!(matches!(
            line_of_sight(&mut r, a, b, 2.0, 2.0),
            Err(MapDataError::TerrainMissing)
        ));
        assert!(matches!(
            tiles_for_line((25.0, 121.0), (25.0, 122.0)),
            Err(MapDataError::TerrainTooFar(_))
        ));
    }
}
