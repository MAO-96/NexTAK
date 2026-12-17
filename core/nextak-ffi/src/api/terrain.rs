//! 地形與通視分析 API（ROADMAP 1.24）。高程圖磚由 App 下載後寫入本機 MBTiles，
//! 這裡只讀本機檔案計算。錯誤訊息開頭是穩定錯誤碼（`TERRAIN_*`、`MAPDATA_*`）。

use std::path::Path;

use nextak_mapdata::terrain::{self, TerrainReader};
use nextak_mapdata::MapDataError;

use crate::api::map::TileIdDto;
use crate::api::route::GeoPointDto;

fn err(e: MapDataError) -> anyhow::Error {
    anyhow::anyhow!("{}: {}", e.code(), e)
}

/// 剖面上的一點。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct TerrainProfilePointDto {
    pub distance_m: f64,
    pub ground_m: f64,
    /// 視線高度（已扣地球曲率與折射，可直接與地面比較）。
    pub sight_m: f64,
}

/// 通視結果。
#[derive(Debug, Clone, PartialEq)]
pub struct LineOfSightDto {
    pub visible: bool,
    pub distance_m: f64,
    pub observer_ground_m: f64,
    pub target_ground_m: f64,
    /// 第一個遮蔽點；看得到時為 None。
    pub blocked_lat: Option<f64>,
    pub blocked_lon: Option<f64>,
    pub blocked_distance_m: Option<f64>,
    /// 視線最低餘裕（負值為被遮蔽的最大深度）。
    pub min_clearance_m: f64,
    pub profile: Vec<TerrainProfilePointDto>,
}

/// 高程圖磚的縮放層級。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_zoom() -> u8 {
    terrain::TERRAIN_ZOOM
}

/// 通視分析的最大距離（公尺）。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_max_distance_m() -> f64 {
    terrain::MAX_LOS_DISTANCE_M
}

/// `a`→`b` 通視需要的高程圖磚。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_tiles_for_line(
    lat1: f64,
    lon1: f64,
    lat2: f64,
    lon2: f64,
) -> anyhow::Result<Vec<TileIdDto>> {
    Ok(terrain::tiles_for_line((lat1, lon1), (lat2, lon2))
        .map_err(err)?
        .into_iter()
        .map(Into::into)
        .collect())
}

/// 下載的檔案是否為有效的 Terrarium 高程圖磚（避免把錯誤頁面存進快取）。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_tile_valid(data: Vec<u8>) -> bool {
    terrain::decode_terrarium(&data).is_ok()
}

/// 用本機高程檔 `path` 計算通視。`observer_height_m`、`target_height_m` 為離地高度。
pub fn terrain_line_of_sight(
    path: String,
    lat1: f64,
    lon1: f64,
    lat2: f64,
    lon2: f64,
    observer_height_m: f64,
    target_height_m: f64,
) -> anyhow::Result<LineOfSightDto> {
    let mut reader = TerrainReader::open(Path::new(&path)).map_err(err)?;
    let r = terrain::line_of_sight(
        &mut reader,
        (lat1, lon1),
        (lat2, lon2),
        observer_height_m,
        target_height_m,
    )
    .map_err(err)?;
    Ok(LineOfSightDto {
        visible: r.visible,
        distance_m: r.distance_m,
        observer_ground_m: r.observer_ground_m,
        target_ground_m: r.target_ground_m,
        blocked_lat: r.blocked_at.map(|b| b.0),
        blocked_lon: r.blocked_at.map(|b| b.1),
        blocked_distance_m: r.blocked_at.map(|b| b.2),
        min_clearance_m: r.min_clearance_m,
        profile: r
            .profile
            .into_iter()
            .map(|p| TerrainProfilePointDto {
                distance_m: p.distance_m,
                ground_m: p.ground_m,
                sight_m: p.sight_m,
            })
            .collect(),
    })
}

/// 可視範圍結果：疊在地圖上的 PNG 與四邊經緯度。
#[derive(Debug, Clone, PartialEq)]
pub struct ViewshedDto {
    pub png: Vec<u8>,
    pub north: f64,
    pub south: f64,
    pub east: f64,
    pub west: f64,
    /// 半徑內看得到的比例（0–1）。
    pub visible_fraction: f64,
}

/// 可視範圍的最大半徑（公尺）。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_max_viewshed_radius_m() -> f64 {
    terrain::MAX_VIEWSHED_RADIUS_M
}

/// 以 (lat, lon) 為中心、半徑 `radius_m` 的可視範圍需要的高程圖磚。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_tiles_for_area(lat: f64, lon: f64, radius_m: f64) -> anyhow::Result<Vec<TileIdDto>> {
    Ok(terrain::tiles_for_area((lat, lon), radius_m)
        .map_err(err)?
        .into_iter()
        .map(Into::into)
        .collect())
}

/// 用本機高程檔 `path` 計算可視範圍。
pub fn terrain_viewshed(
    path: String,
    lat: f64,
    lon: f64,
    radius_m: f64,
    observer_height_m: f64,
    target_height_m: f64,
) -> anyhow::Result<ViewshedDto> {
    let mut reader = TerrainReader::open(Path::new(&path)).map_err(err)?;
    let v = terrain::viewshed(
        &mut reader,
        (lat, lon),
        radius_m,
        observer_height_m,
        target_height_m,
    )
    .map_err(err)?;
    Ok(ViewshedDto {
        png: v.png,
        north: v.north,
        south: v.south,
        east: v.east,
        west: v.west,
        visible_fraction: v.visible_fraction,
    })
}

/// 路線暴露檢查的一個取樣點。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ExposureSampleDto {
    pub lat: f64,
    pub lon: f64,
    /// 離路線起點的距離（公尺）。
    pub distance_m: f64,
    pub visible: bool,
    /// 離觀察點超過 50 公里，沒有檢查。
    pub out_of_range: bool,
}

fn pts(route: &[GeoPointDto]) -> Vec<(f64, f64)> {
    route.iter().map(|p| (p.lat, p.lon)).collect()
}

/// 從觀察點檢查路線需要的高程圖磚（計算量較大，不在 UI 執行緒跑）。
pub fn terrain_tiles_for_exposure(
    lat: f64,
    lon: f64,
    route: Vec<GeoPointDto>,
) -> anyhow::Result<Vec<TileIdDto>> {
    Ok(terrain::tiles_for_exposure((lat, lon), &pts(&route))
        .map_err(err)?
        .into_iter()
        .map(Into::into)
        .collect())
}

/// 路線暴露檢查（ROADMAP 1.26）：路線上哪些點會被觀察點看到。
pub fn terrain_route_exposure(
    path: String,
    lat: f64,
    lon: f64,
    route: Vec<GeoPointDto>,
    observer_height_m: f64,
    target_height_m: f64,
) -> anyhow::Result<Vec<ExposureSampleDto>> {
    let mut reader = TerrainReader::open(Path::new(&path)).map_err(err)?;
    Ok(terrain::route_exposure(
        &mut reader,
        (lat, lon),
        &pts(&route),
        observer_height_m,
        target_height_m,
    )
    .map_err(err)?
    .into_iter()
    .map(|s| ExposureSampleDto {
        lat: s.lat,
        lon: s.lon,
        distance_m: s.distance_m,
        visible: s.visible,
        out_of_range: s.out_of_range,
    })
    .collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors_carry_code_prefix() {
        let e = terrain_tiles_for_line(25.0, 121.0, 25.0, 122.0).unwrap_err();
        assert!(e.to_string().starts_with("TERRAIN_TOO_FAR: "));
        assert!(!terrain_tile_valid(b"<html>".to_vec()));
    }
}

/// 查單點高程需要的高程圖磚（ROADMAP 1.28），最多 16 點。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_tiles_for_points(points: Vec<GeoPointDto>) -> anyhow::Result<Vec<TileIdDto>> {
    let pts: Vec<(f64, f64)> = points.iter().map(|p| (p.lat, p.lon)).collect();
    Ok(terrain::tiles_for_points(&pts)
        .map_err(err)?
        .into_iter()
        .map(Into::into)
        .collect())
}

/// 用本機高程檔 `path` 查各點地面高程（公尺）；缺資料的點為 None。
pub fn terrain_elevations(
    path: String,
    points: Vec<GeoPointDto>,
) -> anyhow::Result<Vec<Option<f64>>> {
    let pts: Vec<(f64, f64)> = points.iter().map(|p| (p.lat, p.lon)).collect();
    let mut reader = TerrainReader::open(Path::new(&path)).map_err(err)?;
    terrain::elevations(&mut reader, &pts).map_err(err)
}

/// 直升機降落區坡度檢查結果（ROADMAP 1.29）。
#[derive(Debug, Clone, PartialEq)]
pub struct HlzDto {
    pub center_ground_m: f64,
    pub max_slope_deg: f64,
    pub mean_slope_deg: f64,
    pub relief_m: f64,
    pub samples: u32,
    pub spacing_m: f64,
}

/// 降落區檢查的最大半徑（公尺）。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_max_hlz_radius_m() -> f64 {
    terrain::MAX_HLZ_RADIUS_M
}

/// 降落區檢查需要的高程圖磚。
#[flutter_rust_bridge::frb(sync)]
pub fn terrain_tiles_for_hlz(lat: f64, lon: f64, radius_m: f64) -> anyhow::Result<Vec<TileIdDto>> {
    Ok(terrain::tiles_for_hlz((lat, lon), radius_m)
        .map_err(err)?
        .into_iter()
        .map(Into::into)
        .collect())
}

/// 用本機高程檔 `path` 檢查以 (`lat`, `lon`) 為圓心、半徑 `radius_m` 的坡度與起伏。
pub fn terrain_hlz(path: String, lat: f64, lon: f64, radius_m: f64) -> anyhow::Result<HlzDto> {
    let mut reader = TerrainReader::open(Path::new(&path)).map_err(err)?;
    let r = terrain::hlz_check(&mut reader, (lat, lon), radius_m).map_err(err)?;
    Ok(HlzDto {
        center_ground_m: r.center_ground_m,
        max_slope_deg: r.max_slope_deg,
        mean_slope_deg: r.mean_slope_deg,
        relief_m: r.relief_m,
        samples: r.samples as u32,
        spacing_m: r.spacing_m,
    })
}
