//! 地形高程與通視分析（ROADMAP 1.24）。
//!
//! 高程來源為 Terrarium 編碼的 PNG 高程圖磚（每像素 `(R × 256 + G + B / 256) − 32768` 公尺），
//! 存在本機 MBTiles（[`TERRAIN_ZOOM`] 層）。App 負責下載缺少的圖磚，本模組只讀本機檔案，
//! 因此下載過的區域可離線分析。
//!
//! 通視計算：在兩點連線上每隔約一個像素取樣地面高程，視線為觀測點與目標點（各加上離地高度）
//! 的直線，並扣除地球曲率與大氣折射（等效地球半徑 `R / (1 − k)`，k = 0.13）。任何一點地面高於
//! 視線即為被遮蔽。高程資料多為地表模型，含部分建物與樹冠，結果只供參考。

use std::collections::{HashMap, HashSet};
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

    /// 全域像素（`TERRAIN_ZOOM` 層）的高程；缺圖磚時為 None。
    fn pixel(&mut self, gx: i64, gy: i64) -> Result<Option<f64>, MapDataError> {
        let Some((id, x, y)) = tile_of_pixel(gx, gy) else {
            return Ok(None);
        };
        Ok(self.tile(id)?.map(|t| t.at(x, y)))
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

/// 路線暴露檢查最多取樣點數。
pub const MAX_EXPOSURE_SAMPLES: usize = 1500;

/// 路線上的取樣點與是否被觀察點看到。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ExposureSample {
    pub lat: f64,
    pub lon: f64,
    /// 離路線起點的距離（公尺）。
    pub distance_m: f64,
    pub visible: bool,
    /// 離觀察點超過 [`MAX_LOS_DISTANCE_M`]，沒有檢查（`visible` 為 false）。
    pub out_of_range: bool,
}

/// 沿路線約每個高程像素取一點（太長時拉大間距，最多 [`MAX_EXPOSURE_SAMPLES`] 點）。
/// 取樣點：(緯度, 經度) 與離起點距離。
type RouteSample = ((f64, f64), f64);

fn route_samples(route: &[(f64, f64)]) -> Result<Vec<RouteSample>, MapDataError> {
    if route.len() < 2 {
        return Err(MapDataError::InvalidTerrain("route needs 2 points".into()));
    }
    for (lat, lon) in route {
        if !(-85.0..=85.0).contains(lat) || !(-180.0..=180.0).contains(lon) {
            return Err(MapDataError::InvalidTerrain(
                "coordinate out of range".into(),
            ));
        }
    }
    // 依累積距離等距取樣（不是每段各取），路線頂點再多也不超過上限。
    let segs: Vec<f64> = route.windows(2).map(|w| distance_m(w[0], w[1])).collect();
    let total: f64 = segs.iter().sum();
    let n = ((total / pixel_size_m(route[0].0)).ceil() as usize + 1).clamp(2, MAX_EXPOSURE_SAMPLES);
    let mut out = Vec::with_capacity(n);
    let (mut seg, mut seg_start) = (0usize, 0.0);
    for k in 0..n {
        let d = total * k as f64 / (n - 1) as f64;
        while seg + 1 < segs.len() && seg_start + segs[seg] < d {
            seg_start += segs[seg];
            seg += 1;
        }
        let t = if segs[seg] > 0.0 {
            ((d - seg_start) / segs[seg]).clamp(0.0, 1.0)
        } else {
            0.0
        };
        out.push((lerp(route[seg], route[seg + 1], t), d));
    }
    Ok(out)
}

/// 從 `observer` 檢查 `route` 需要的高程圖磚。
pub fn tiles_for_exposure(
    observer: (f64, f64),
    route: &[(f64, f64)],
) -> Result<Vec<TileId>, MapDataError> {
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    for (p, _) in route_samples(route)? {
        if distance_m(observer, p) > MAX_LOS_DISTANCE_M {
            continue;
        }
        for t in tiles_for_line(observer, p)? {
            if seen.insert(t) {
                out.push(t);
            }
        }
    }
    Ok(out)
}

/// 路線暴露檢查（ROADMAP 1.26）：路線上每個取樣點是否被觀察點（離地 `observer_height_m`）
/// 看到；路線上的人離地 `target_height_m`。
pub fn route_exposure(
    reader: &mut TerrainReader,
    observer: (f64, f64),
    route: &[(f64, f64)],
    observer_height_m: f64,
    target_height_m: f64,
) -> Result<Vec<ExposureSample>, MapDataError> {
    let samples = route_samples(route)?;
    let mut out = Vec::with_capacity(samples.len());
    for (p, along) in samples {
        let d = distance_m(observer, p);
        let out_of_range = d > MAX_LOS_DISTANCE_M;
        let visible = if out_of_range {
            false
        } else if d < 1.0 {
            true
        } else {
            line_of_sight(reader, observer, p, observer_height_m, target_height_m)?.visible
        };
        out.push(ExposureSample {
            lat: p.0,
            lon: p.1,
            distance_m: along,
            visible,
            out_of_range,
        });
    }
    Ok(out)
}

/// 可視範圍的最大半徑（公尺）。
pub const MAX_VIEWSHED_RADIUS_M: f64 = 10_000.0;
/// 可視範圍格網的最大半徑（像素）。高緯度像素較小，同樣公尺數需要更多像素，
/// 超過時回傳 [`MapDataError::TerrainTooLarge`]，避免手機記憶體不足。
const MAX_VIEWSHED_RADIUS_PX: i64 = 600;

/// 地面像素大小（公尺），`TERRAIN_ZOOM` 層、緯度 `lat`。
fn pixel_size_m(lat: f64) -> f64 {
    2.0 * PI * EARTH_RADIUS_M * lat.to_radians().cos() / (f64::from(1u32 << TERRAIN_ZOOM) * 256.0)
}

/// 全域像素 → 緯度、經度（像素左上角）。
fn pixel_to_latlon(gx: f64, gy: f64) -> (f64, f64) {
    let n = f64::from(1u32 << TERRAIN_ZOOM) * TILE_SIZE as f64;
    let lon = gx / n * 360.0 - 180.0;
    let lat = (PI * (1.0 - 2.0 * gy / n)).sinh().atan().to_degrees();
    (lat, lon)
}

/// 可視範圍格網：以觀測點所在像素為中心、半徑 `r` 像素的正方形。
struct Grid {
    cx: i64,
    cy: i64,
    r: i64,
}

fn viewshed_grid(center: (f64, f64), radius_m: f64) -> Result<Grid, MapDataError> {
    if !(-85.0..=85.0).contains(&center.0) || !(-180.0..=180.0).contains(&center.1) {
        return Err(MapDataError::InvalidTerrain(
            "coordinate out of range".into(),
        ));
    }
    if !radius_m.is_finite() || radius_m <= 0.0 {
        return Err(MapDataError::InvalidTerrain("radius out of range".into()));
    }
    if radius_m > MAX_VIEWSHED_RADIUS_M {
        return Err(MapDataError::TerrainTooFar(radius_m));
    }
    let (x, y) = global_pixel(center.0, center.1);
    let r = (radius_m / pixel_size_m(center.0)).ceil().max(1.0) as i64;
    if r > MAX_VIEWSHED_RADIUS_PX {
        return Err(MapDataError::TerrainTooLarge);
    }
    let (cx, cy) = (x.floor() as i64, y.floor() as i64);
    let world = i64::from(1u32 << TERRAIN_ZOOM) * TILE_SIZE as i64;
    // 格網超出地圖上下緣，或跨過 180° 經線（疊圖無法正確定位）時不支援。
    if cy - r < 0 || cy + r >= world || cx - r < 0 || cx + r >= world {
        return Err(MapDataError::TerrainUnsupportedArea);
    }
    Ok(Grid { cx, cy, r })
}

/// 以 `center` 為中心、半徑 `radius_m` 的可視範圍需要的高程圖磚。
pub fn tiles_for_area(center: (f64, f64), radius_m: f64) -> Result<Vec<TileId>, MapDataError> {
    let g = viewshed_grid(center, radius_m)?;
    let t = TILE_SIZE as i64;
    let mut out = Vec::new();
    let (y0, y1) = ((g.cy - g.r).div_euclid(t), (g.cy + g.r).div_euclid(t));
    let (x0, x1) = ((g.cx - g.r).div_euclid(t), (g.cx + g.r).div_euclid(t));
    for ty in y0..=y1 {
        for tx in x0..=x1 {
            if let Some((id, _, _)) = tile_of_pixel(tx * t, ty * t) {
                if !out.contains(&id) {
                    out.push(id);
                }
            }
        }
    }
    Ok(out)
}

/// 可視範圍結果：一張與高程像素對齊的 RGBA PNG 與其四邊經緯度。
#[derive(Debug, Clone, PartialEq)]
pub struct Viewshed {
    /// 看得到為半透明綠、看不到為半透明紅、半徑外透明。
    pub png: Vec<u8>,
    pub north: f64,
    pub south: f64,
    pub east: f64,
    pub west: f64,
    /// 半徑內看得到的比例（0–1）。
    pub visible_fraction: f64,
}

/// 從 `center`（離地 `observer_height_m`）看半徑 `radius_m` 內離地 `target_height_m` 的目標，
/// 哪些地方看得到。演算法：往方形邊界每一格射線，沿線記錄最大仰角（計入地球曲率與折射）。
pub fn viewshed(
    reader: &mut TerrainReader,
    center: (f64, f64),
    radius_m: f64,
    observer_height_m: f64,
    target_height_m: f64,
) -> Result<Viewshed, MapDataError> {
    for h in [observer_height_m, target_height_m] {
        if !h.is_finite() || !(0.0..=10_000.0).contains(&h) {
            return Err(MapDataError::InvalidTerrain("height out of range".into()));
        }
    }
    let g = viewshed_grid(center, radius_m)?;
    let size = (2 * g.r + 1) as usize;
    let px_m = pixel_size_m(center.0);
    let r_eff = EARTH_RADIUS_M / (1.0 - REFRACTION_K);
    // 先讀出整個格網的高程。
    let mut dem = vec![0f32; size * size];
    for j in 0..size {
        for i in 0..size {
            let (gx, gy) = (g.cx - g.r + i as i64, g.cy - g.r + j as i64);
            dem[j * size + i] = reader.pixel(gx, gy)?.ok_or(MapDataError::TerrainMissing)? as f32;
        }
    }
    let c = g.r as usize;
    let h0 = f64::from(dem[c * size + c]) + observer_height_m;
    // 0 = 尚未判定，1 = 看得到，2 = 看不到。
    let mut state = vec![0u8; size * size];
    state[c * size + c] = 1;
    let r = g.r as f64;
    let mut perimeter = Vec::new();
    for k in -g.r..=g.r {
        perimeter.push((k, -g.r));
        perimeter.push((k, g.r));
        perimeter.push((-g.r, k));
        perimeter.push((g.r, k));
    }
    for (ex, ey) in perimeter {
        let len = ((ex * ex + ey * ey) as f64).sqrt();
        let steps = (len * 2.0).ceil() as usize;
        let mut max_slope = f64::NEG_INFINITY;
        for s in 1..=steps {
            let t = s as f64 / steps as f64;
            let (fx, fy) = (ex as f64 * t, ey as f64 * t);
            let (ix, iy) = (fx.round() as i64, fy.round() as i64);
            let d_px = (fx * fx + fy * fy).sqrt();
            if d_px > r {
                break;
            }
            let idx = (iy + g.r) as usize * size + (ix + g.r) as usize;
            let d = d_px * px_m;
            let drop = d * d / (2.0 * r_eff);
            let ground = f64::from(dem[idx]) - drop - h0;
            let target = (ground + target_height_m) / d;
            let visible = target >= max_slope;
            // 同一格被多條射線經過時，任何一條看得到就算看得到。
            if visible {
                state[idx] = 1;
            } else if state[idx] == 0 {
                state[idx] = 2;
            }
            max_slope = max_slope.max(ground / d);
        }
    }
    let mut rgba = vec![0u8; size * size * 4];
    let (mut inside, mut seen) = (0usize, 0usize);
    for j in 0..size {
        for i in 0..size {
            let (dx, dy) = (i as f64 - r, j as f64 - r);
            if dx * dx + dy * dy > r * r {
                continue;
            }
            inside += 1;
            let k = (j * size + i) * 4;
            let px: [u8; 4] = if state[j * size + i] == 1 {
                seen += 1;
                [0, 200, 0, 110]
            } else {
                [220, 0, 0, 110]
            };
            rgba[k..k + 4].copy_from_slice(&px);
        }
    }
    let mut png_bytes = Vec::new();
    {
        let mut enc = png::Encoder::new(&mut png_bytes, size as u32, size as u32);
        enc.set_color(png::ColorType::Rgba);
        enc.set_depth(png::BitDepth::Eight);
        let mut w = enc
            .write_header()
            .map_err(|e| MapDataError::InvalidTerrain(e.to_string()))?;
        w.write_image_data(&rgba)
            .map_err(|e| MapDataError::InvalidTerrain(e.to_string()))?;
    }
    let (north, west) = pixel_to_latlon((g.cx - g.r) as f64, (g.cy - g.r) as f64);
    let (south, east) = pixel_to_latlon((g.cx + g.r + 1) as f64, (g.cy + g.r + 1) as f64);
    Ok(Viewshed {
        png: png_bytes,
        north,
        south,
        east,
        west,
        visible_fraction: if inside == 0 {
            0.0
        } else {
            seen as f64 / inside as f64
        },
    })
}

/// 直升機降落區檢查的最大半徑（公尺，ROADMAP 1.29）。
pub const MAX_HLZ_RADIUS_M: f64 = 200.0;

/// 降落區坡度與起伏（ROADMAP 1.29）。
#[derive(Debug, Clone, PartialEq)]
pub struct HlzResult {
    /// 中心點地面高程（公尺）。
    pub center_ground_m: f64,
    /// 相鄰格點間最大坡度（度）。
    pub max_slope_deg: f64,
    /// 平均坡度（度）。
    pub mean_slope_deg: f64,
    /// 範圍內最高與最低的落差（公尺）。
    pub relief_m: f64,
    /// 用到的高程格點數。
    pub samples: usize,
    /// 格點間距（公尺，約等於高程資料解析度）。
    pub spacing_m: f64,
}

fn hlz_grid(center: (f64, f64), radius_m: f64) -> Result<Grid, MapDataError> {
    if !radius_m.is_finite() || radius_m <= 0.0 || radius_m > MAX_HLZ_RADIUS_M {
        return Err(MapDataError::InvalidTerrain("radius out of range".into()));
    }
    // 多留一格：格網以點所在的像素為中心，取樣則以點本身為圓心。
    viewshed_grid(center, radius_m + pixel_size_m(center.0) * 1.5)
}

/// 降落區檢查需要的高程圖磚。
pub fn tiles_for_hlz(center: (f64, f64), radius_m: f64) -> Result<Vec<TileId>, MapDataError> {
    hlz_grid(center, radius_m)?;
    tiles_for_area(center, radius_m + pixel_size_m(center.0) * 1.5)
}

/// 以 `center` 為圓心、半徑 `radius_m` 內的坡度與起伏，直接用高程資料的格點
/// （不內插，避免低估坡度）。取樣中心距圓心不超過半徑加半格的格點，所以至少有
/// 圍住圓心的 2×2 格。每格的坡度用東西與南北兩個方向的差合成（任何朝向都不低估）。
pub fn hlz_check(
    reader: &mut TerrainReader,
    center: (f64, f64),
    radius_m: f64,
) -> Result<HlzResult, MapDataError> {
    let g = hlz_grid(center, radius_m)?;
    let px = pixel_size_m(center.0);
    let limit = radius_m + px * 0.5;
    let (ox, oy) = global_pixel(center.0, center.1);
    let size = (2 * g.r + 1) as usize;
    let mut dem: Vec<Option<f64>> = vec![None; size * size];
    let (mut lo, mut hi) = (f64::INFINITY, f64::NEG_INFINITY);
    let mut samples = 0;
    for j in 0..size {
        for i in 0..size {
            let (gx, gy) = (g.cx - g.r + i as i64, g.cy - g.r + j as i64);
            // 像素中心到圓心的距離（公尺）。
            let (dx, dy) = (gx as f64 + 0.5 - ox, gy as f64 + 0.5 - oy);
            if (dx * dx + dy * dy).sqrt() * px > limit {
                continue;
            }
            let h = reader.pixel(gx, gy)?.ok_or(MapDataError::TerrainMissing)?;
            dem[j * size + i] = Some(h);
            lo = lo.min(h);
            hi = hi.max(h);
            samples += 1;
        }
    }
    let at = |i: usize, j: usize, di: i64, dj: i64| -> Option<f64> {
        let (ni, nj) = (i as i64 + di, j as i64 + dj);
        if ni < 0 || nj < 0 || ni >= size as i64 || nj >= size as i64 {
            return None;
        }
        dem[nj as usize * size + ni as usize]
    };
    let (mut max, mut sum, mut cells) = (0.0f64, 0.0, 0usize);
    for j in 0..size {
        for i in 0..size {
            let Some(a) = dem[j * size + i] else { continue };
            let dzdx = at(i, j, 1, 0)
                .map(|b| b - a)
                .or_else(|| at(i, j, -1, 0).map(|b| a - b));
            let dzdy = at(i, j, 0, 1)
                .map(|b| b - a)
                .or_else(|| at(i, j, 0, -1).map(|b| a - b));
            let (Some(dx), Some(dy)) = (dzdx, dzdy) else {
                continue;
            };
            let deg = ((dx * dx + dy * dy).sqrt() / px).atan().to_degrees();
            max = max.max(deg);
            sum += deg;
            cells += 1;
        }
    }
    let center_ground_m = reader
        .elevation(center.0, center.1)?
        .ok_or(MapDataError::TerrainMissing)?;
    Ok(HlzResult {
        center_ground_m,
        max_slope_deg: max,
        mean_slope_deg: if cells == 0 { 0.0 } else { sum / cells as f64 },
        relief_m: hi - lo,
        samples,
        spacing_m: px,
    })
}

/// 單點高程一次最多查幾點（ROADMAP 1.28）。
pub const MAX_ELEVATION_POINTS: usize = 16;

fn check_point_list(points: &[(f64, f64)]) -> Result<(), MapDataError> {
    if points.is_empty() || points.len() > MAX_ELEVATION_POINTS {
        return Err(MapDataError::InvalidTerrain("bad point count".into()));
    }
    for &(lat, lon) in points {
        if !(-85.0..=85.0).contains(&lat) || !(-180.0..=180.0).contains(&lon) {
            return Err(MapDataError::InvalidTerrain(
                "coordinate out of range".into(),
            ));
        }
    }
    Ok(())
}

/// 查 `points` 各點高程需要的圖磚（含內插用的相鄰圖磚）。
pub fn tiles_for_points(points: &[(f64, f64)]) -> Result<Vec<TileId>, MapDataError> {
    check_point_list(points)?;
    let mut out: Vec<TileId> = Vec::new();
    for &(lat, lon) in points {
        let (px, _, _) = neighbours(lat, lon);
        for (gx, gy) in px {
            if let Some((id, _, _)) = tile_of_pixel(gx, gy) {
                if !out.contains(&id) {
                    out.push(id);
                }
            }
        }
    }
    Ok(out)
}

/// `points` 各點的地面高程（公尺）；缺圖磚的點為 None。
pub fn elevations(
    reader: &mut TerrainReader,
    points: &[(f64, f64)],
) -> Result<Vec<Option<f64>>, MapDataError> {
    check_point_list(points)?;
    points
        .iter()
        .map(|&(lat, lon)| reader.elevation(lat, lon))
        .collect()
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
    fn hlz_flat_and_slope() {
        let dir = tempfile::tempdir().unwrap();
        let c = (25.0, 121.5);
        let tiles = tiles_for_hlz(c, 50.0).unwrap();
        let flat = terrain_file(dir.path(), &tiles, |_, _| 300.0);
        let mut r = TerrainReader::open(&flat).unwrap();
        let h = hlz_check(&mut r, c, 50.0).unwrap();
        assert!(h.max_slope_deg < 0.01 && h.relief_m < 0.01, "{h:?}");
        assert!((h.center_ground_m - 300.0).abs() < 0.01);
        assert!(h.samples >= 4, "{h:?}");

        // 往北每公尺升高 0.3 公尺：坡度約 16.7°。
        let dir2 = tempfile::tempdir().unwrap();
        let slope = terrain_file(dir2.path(), &tiles, |lat, _| (lat - 25.0) * 111_000.0 * 0.3);
        let mut r = TerrainReader::open(&slope).unwrap();
        let h = hlz_check(&mut r, c, 50.0).unwrap();
        assert!((h.max_slope_deg - 16.7).abs() < 1.5, "{h:?}");
        assert!(h.relief_m > 10.0, "{h:?}");

        // 朝東北的同樣坡度不能被低估。
        let dir3 = tempfile::tempdir().unwrap();
        let k = 0.3 / 2f64.sqrt();
        let ne = terrain_file(dir3.path(), &tiles, |lat, lon| {
            (lat - 25.0) * 111_000.0 * k + (lon - 121.5) * 111_000.0 * 25f64.to_radians().cos() * k
        });
        let mut r3 = TerrainReader::open(&ne).unwrap();
        let h = hlz_check(&mut r3, c, 50.0).unwrap();
        assert!((h.max_slope_deg - 16.7).abs() < 1.5, "{h:?}");

        assert!(hlz_check(&mut r, c, 0.0).is_err());
        assert!(hlz_check(&mut r, c, MAX_HLZ_RADIUS_M + 1.0).is_err());
        // 沒下載過的地方。
        assert!(matches!(
            hlz_check(&mut r, (40.0, 10.0), 50.0),
            Err(MapDataError::TerrainMissing)
        ));
    }

    #[test]
    fn point_elevations() {
        let dir = tempfile::tempdir().unwrap();
        let pts = [(25.0, 121.5), (25.01, 121.52)];
        let tiles = tiles_for_points(&pts).unwrap();
        assert!(!tiles.is_empty() && tiles.len() <= 8);
        let file = terrain_file(dir.path(), &tiles, |lat, _| (lat - 25.0) * 10_000.0);
        let mut r = TerrainReader::open(&file).unwrap();
        let e = elevations(&mut r, &pts).unwrap();
        assert!(e[0].unwrap().abs() < 5.0, "{e:?}");
        assert!((e[1].unwrap() - 100.0).abs() < 5.0, "{e:?}");
        // 沒下載過的地方為 None。
        assert_eq!(elevations(&mut r, &[(40.0, 10.0)]).unwrap(), vec![None]);
        assert!(tiles_for_points(&[]).is_err());
        assert!(tiles_for_points(&[(89.0, 0.0)]).is_err());
        assert!(tiles_for_points(&[(0.0, 0.0); MAX_ELEVATION_POINTS + 1]).is_err());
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

    fn decode_rgba(png_bytes: &[u8]) -> (usize, Vec<u8>) {
        let dec = png::Decoder::new(std::io::Cursor::new(png_bytes));
        let mut r = dec.read_info().unwrap();
        let mut buf = vec![0; r.output_buffer_size().unwrap()];
        let info = r.next_frame(&mut buf).unwrap();
        (info.width as usize, buf)
    }

    #[test]
    fn viewshed_flat_and_behind_wall() {
        let dir = tempfile::tempdir().unwrap();
        let c = (25.0, 121.5);
        let tiles = tiles_for_area(c, 2000.0).unwrap();
        let flat = terrain_file(dir.path(), &tiles, |_, _| 50.0);
        let mut r = TerrainReader::open(&flat).unwrap();
        let v = viewshed(&mut r, c, 2000.0, 2.0, 2.0).unwrap();
        assert!(v.visible_fraction > 0.99, "{}", v.visible_fraction);
        assert!(v.north > c.0 && v.south < c.0 && v.east > c.1 && v.west < c.1);
        drop(r);
        std::fs::remove_file(&flat).unwrap();

        // 東邊 500 公尺處一道 100 公尺高的南北向牆：牆後看不到。
        let wall = terrain_file(dir.path(), &tiles, |_, lon| {
            if (lon - 121.505).abs() < 0.0006 {
                150.0
            } else {
                50.0
            }
        });
        let mut r = TerrainReader::open(&wall).unwrap();
        let v = viewshed(&mut r, c, 2000.0, 2.0, 2.0).unwrap();
        assert!(v.visible_fraction < 0.9 && v.visible_fraction > 0.5);
        let (w, rgba) = decode_rgba(&v.png);
        let mid = w / 2;
        let red_at = |i: usize| rgba[(mid * w + i) * 4] > 100;
        assert!(!red_at(mid + 3), "牆前看得到");
        assert!(red_at(w - 5), "牆後看不到");
        assert!(!red_at(5), "西邊看得到");
        assert!(matches!(
            tiles_for_area(c, 20_000.0),
            Err(MapDataError::TerrainTooFar(_))
        ));
        // 高緯度：同樣 10 公里需要太多像素。
        assert!(matches!(
            tiles_for_area((80.0, 10.0), 10_000.0),
            Err(MapDataError::TerrainTooLarge)
        ));
        // 跨 180° 經線不支援。
        assert!(matches!(
            tiles_for_area((0.0, 179.99), 2000.0),
            Err(MapDataError::TerrainUnsupportedArea)
        ));
    }

    #[test]
    fn route_exposure_marks_stretch_behind_ridge() {
        let dir = tempfile::tempdir().unwrap();
        // 觀察點在西邊；路線由南往北走在東邊 3 公里處，北段前面有山脊擋住。
        let obs = (25.0, 121.50);
        let route = [(24.99, 121.53), (25.01, 121.53)];
        let tiles = tiles_for_exposure(obs, &route).unwrap();
        let p = terrain_file(dir.path(), &tiles, |lat, lon| {
            if lat > 25.0 && (lon - 121.515).abs() < 0.002 {
                200.0
            } else {
                100.0
            }
        });
        let mut r = TerrainReader::open(&p).unwrap();
        let s = route_exposure(&mut r, obs, &route, 2.0, 2.0).unwrap();
        assert!(s.len() > 20);
        assert!(s.first().unwrap().visible, "南段看得到");
        assert!(!s.last().unwrap().visible, "北段被擋");
        assert!((s.last().unwrap().distance_m - 2224.0).abs() < 30.0);
        assert!(route_samples(&route[..1]).is_err());
        // 頂點很多的路線也不超過取樣上限。
        let dense: Vec<_> = (0..5000).map(|i| (25.0, 121.5 + i as f64 * 1e-5)).collect();
        assert!(route_samples(&dense).unwrap().len() <= MAX_EXPOSURE_SAMPLES);
        let s = route_samples(&dense).unwrap();
        assert!((s.last().unwrap().0 .1 - dense[4999].1).abs() < 1e-9);
        // 超過 50 公里的取樣點不檢查，其餘照算。
        drop(r);
        let far = [(25.0, 121.53), (25.0, 122.1)];
        let far_dir = tempfile::tempdir().unwrap();
        let fp = terrain_file(
            far_dir.path(),
            &tiles_for_exposure(obs, &far).unwrap(),
            |_, _| 0.0,
        );
        let mut r = TerrainReader::open(&fp).unwrap();
        let s = route_exposure(&mut r, obs, &far, 2.0, 2.0).unwrap();
        assert!(!s.first().unwrap().out_of_range && s.first().unwrap().visible);
        assert!(s.last().unwrap().out_of_range && !s.last().unwrap().visible);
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
