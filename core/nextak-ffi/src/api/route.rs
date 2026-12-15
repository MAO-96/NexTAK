//! 路線規劃與導航 API（ADR-023）：離線道路資料匯入、離線／線上算路、導航進度、分享路線模型。
//!
//! 錯誤以 `anyhow` 回傳，訊息開頭是穩定錯誤碼（`ROUTE_*`），App 據此顯示 ARB 文字（ADR-017）。

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};

use nextak_model::{SharedRoute, TravelMode};
use nextak_route::graph::Bounds;
use nextak_route::import::{import_pbf, ImportStage};
use nextak_route::nav::NavConfig;
use nextak_route::{
    osrm, regions, router, simplify, Graph, Maneuver, ManeuverKind, Modifier, NavTracker, Route,
    RouteError, RouteSource,
};

use crate::api::map::BoundsDto;
use crate::frb_generated::StreamSink;

fn rerr(e: RouteError) -> anyhow::Error {
    anyhow::anyhow!("{}: {}", e.code(), e)
}

impl From<BoundsDto> for Bounds {
    fn from(b: BoundsDto) -> Self {
        Bounds {
            west: b.west,
            south: b.south,
            east: b.east,
            north: b.north,
        }
    }
}

impl From<Bounds> for BoundsDto {
    fn from(b: Bounds) -> Self {
        BoundsDto {
            west: b.west,
            south: b.south,
            east: b.east,
            north: b.north,
        }
    }
}

/// 移動方式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TravelModeDto {
    Drive,
    Walk,
}

impl From<TravelModeDto> for TravelMode {
    fn from(m: TravelModeDto) -> Self {
        match m {
            TravelModeDto::Drive => TravelMode::Drive,
            TravelModeDto::Walk => TravelMode::Walk,
        }
    }
}

impl From<TravelMode> for TravelModeDto {
    fn from(m: TravelMode) -> Self {
        match m {
            TravelMode::Drive => TravelModeDto::Drive,
            TravelMode::Walk => TravelModeDto::Walk,
        }
    }
}

/// 經緯度。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct GeoPointDto {
    pub lat: f64,
    pub lon: f64,
}

/// 指示種類（對應 `nextak_route::ManeuverKind`）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ManeuverKindDto {
    Depart,
    Turn,
    Continue,
    Roundabout,
    RampOn,
    RampOff,
    Merge,
    Fork,
    Arrive,
}

/// 轉向。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ModifierDto {
    None,
    Straight,
    SlightLeft,
    Left,
    SharpLeft,
    SlightRight,
    Right,
    SharpRight,
    UTurn,
}

/// 轉彎指示。
#[derive(Debug, Clone, PartialEq)]
pub struct ManeuverDto {
    pub kind: ManeuverKindDto,
    pub modifier: ModifierDto,
    pub road: Option<String>,
    pub exit: Option<u32>,
    pub point_index: u32,
    pub distance_m: f64,
}

/// 規劃好的路線。
#[derive(Debug, Clone, PartialEq)]
pub struct RouteDto {
    pub mode: TravelModeDto,
    /// true 為線上路線服務算的；false 為手機內的離線道路圖。
    pub online: bool,
    pub points: Vec<GeoPointDto>,
    pub cum_dist_m: Vec<f64>,
    pub cum_time_s: Vec<f64>,
    pub maneuvers: Vec<ManeuverDto>,
    pub distance_m: f64,
    pub duration_s: f64,
}

macro_rules! map_enum {
    ($from:ty => $to:ty { $($v:ident),* $(,)? }) => {
        impl From<$from> for $to {
            fn from(x: $from) -> Self {
                match x { $(<$from>::$v => <$to>::$v),* }
            }
        }
    };
}

map_enum!(ManeuverKind => ManeuverKindDto { Depart, Turn, Continue, Roundabout, RampOn, RampOff, Merge, Fork, Arrive });
map_enum!(ManeuverKindDto => ManeuverKind { Depart, Turn, Continue, Roundabout, RampOn, RampOff, Merge, Fork, Arrive });
map_enum!(Modifier => ModifierDto { None, Straight, SlightLeft, Left, SharpLeft, SlightRight, Right, SharpRight, UTurn });
map_enum!(ModifierDto => Modifier { None, Straight, SlightLeft, Left, SharpLeft, SlightRight, Right, SharpRight, UTurn });

impl From<Route> for RouteDto {
    fn from(r: Route) -> Self {
        let distance_m = r.distance_m();
        let duration_s = r.duration_s();
        RouteDto {
            mode: r.mode.into(),
            online: r.source == RouteSource::Online,
            points: r
                .points
                .iter()
                .map(|&(lat, lon)| GeoPointDto { lat, lon })
                .collect(),
            cum_dist_m: r.cum_dist_m,
            cum_time_s: r.cum_time_s,
            maneuvers: r
                .maneuvers
                .into_iter()
                .map(|m| ManeuverDto {
                    kind: m.kind.into(),
                    modifier: m.modifier.into(),
                    road: m.road,
                    exit: m.exit,
                    point_index: m.point_index as u32,
                    distance_m: m.distance_m,
                })
                .collect(),
            distance_m,
            duration_s,
        }
    }
}

impl From<RouteDto> for Route {
    fn from(r: RouteDto) -> Self {
        Route {
            mode: r.mode.into(),
            source: if r.online {
                RouteSource::Online
            } else {
                RouteSource::Offline
            },
            points: r.points.iter().map(|p| (p.lat, p.lon)).collect(),
            cum_dist_m: r.cum_dist_m,
            cum_time_s: r.cum_time_s,
            maneuvers: r
                .maneuvers
                .into_iter()
                .map(|m| Maneuver {
                    kind: m.kind.into(),
                    modifier: m.modifier.into(),
                    road: m.road,
                    exit: m.exit,
                    point_index: m.point_index as usize,
                    distance_m: m.distance_m,
                })
                .collect(),
        }
    }
}

// ------------------------------------------------------------ 離線道路資料

/// 離線道路資料檔的摘要。
#[derive(Debug, Clone, PartialEq)]
pub struct RouteGraphInfoDto {
    pub bounds: BoundsDto,
    pub nodes: u32,
    pub edges: u32,
}

fn info(g: &Graph) -> RouteGraphInfoDto {
    RouteGraphInfoDto {
        bounds: g.bounds.into(),
        nodes: g.node_count() as u32,
        edges: g.edges.len() as u32,
    }
}

/// 匯入進度。`stage`：1 讀道路、2 讀節點、3 建圖；`done` 時 `info` 有值。
#[derive(Debug, Clone, PartialEq)]
pub struct RouteImportEventDto {
    pub stage: u8,
    pub fraction: f64,
    pub done: bool,
    pub info: Option<RouteGraphInfoDto>,
}

static IMPORT_CANCEL: AtomicBool = AtomicBool::new(false);

/// 從 PBF 檔匯入 `bounds` 範圍的道路，寫到 `out_path`（`.nxrg`）。進度經 `sink` 回傳；
/// 完成時送出 `done = true` 的事件。失敗時串流以 `ROUTE_*` 錯誤結束。
pub fn route_import_pbf(
    pbf_path: String,
    bounds: BoundsDto,
    out_path: String,
    sink: StreamSink<RouteImportEventDto>,
) -> anyhow::Result<()> {
    IMPORT_CANCEL.store(false, Ordering::SeqCst);
    let mut last = (0u8, -1.0f64);
    let mut progress = |s: ImportStage, f: f64| {
        let stage = match s {
            ImportStage::Ways => 1,
            ImportStage::Nodes => 2,
            ImportStage::Build => 3,
        };
        // 進度變化至少 1% 才回報，減少跨語言呼叫。
        if stage != last.0 || f - last.1 >= 0.01 || f >= 1.0 {
            last = (stage, f);
            let _ = sink.add(RouteImportEventDto {
                stage,
                fraction: f,
                done: false,
                info: None,
            });
        }
    };
    let g = import_pbf(
        Path::new(&pbf_path),
        bounds.into(),
        &mut progress,
        &IMPORT_CANCEL,
    )
    .map_err(rerr)?;
    let out = PathBuf::from(&out_path);
    g.save(&out).map_err(rerr)?;
    let i = info(&g);
    // 新檔取代快取中的舊版。
    cache_remove(&out_path);
    let _ = sink.add(RouteImportEventDto {
        stage: 3,
        fraction: 1.0,
        done: true,
        info: Some(i),
    });
    Ok(())
}

/// 中止進行中的匯入。
#[flutter_rust_bridge::frb(sync)]
pub fn route_import_cancel() {
    IMPORT_CANCEL.store(true, Ordering::SeqCst);
}

/// 已載入的道路圖（最多保留 2 個，控制記憶體）。
static CACHE: Mutex<Option<HashMap<String, Arc<Graph>>>> = Mutex::new(None);

fn cache_remove(path: &str) {
    if let Some(c) = CACHE.lock().unwrap_or_else(|e| e.into_inner()).as_mut() {
        c.remove(path);
    }
}

fn load(path: &str) -> anyhow::Result<Arc<Graph>> {
    {
        let c = CACHE.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(g) = c.as_ref().and_then(|c| c.get(path)) {
            return Ok(g.clone());
        }
    }
    let g = Arc::new(Graph::load(Path::new(path)).map_err(rerr)?);
    let mut c = CACHE.lock().unwrap_or_else(|e| e.into_inner());
    let c = c.get_or_insert_with(HashMap::new);
    if c.len() >= 2 {
        c.clear();
    }
    c.insert(path.to_string(), g.clone());
    Ok(g)
}

/// 讀取離線道路資料檔的摘要（並載入記憶體）。
pub fn route_graph_info(path: String) -> anyhow::Result<RouteGraphInfoDto> {
    Ok(info(load(&path)?.as_ref()))
}

/// 從記憶體釋放（刪除檔案前呼叫）。
#[flutter_rust_bridge::frb(sync)]
pub fn route_graph_release(path: String) {
    cache_remove(&path);
}

/// 用離線道路資料算路。
pub fn route_compute_offline(
    graph_path: String,
    from: GeoPointDto,
    to: GeoPointDto,
    mode: TravelModeDto,
) -> anyhow::Result<RouteDto> {
    let g = load(&graph_path)?;
    router::route(
        &g,
        (from.lat, from.lon),
        (to.lat, to.lon),
        mode.into(),
        router::DEFAULT_SNAP_M,
    )
    .map(Into::into)
    .map_err(rerr)
}

// ------------------------------------------------------------ 線上路線服務

/// 線上路線請求的路徑與參數（接在服務網址後）。
#[flutter_rust_bridge::frb(sync)]
pub fn route_online_request_path(from: GeoPointDto, to: GeoPointDto) -> String {
    osrm::request_path((from.lat, from.lon), (to.lat, to.lon))
}

/// 解析線上路線服務的回應。
pub fn route_parse_online(json: String, mode: TravelModeDto) -> anyhow::Result<RouteDto> {
    osrm::parse_response(&json, mode.into())
        .map(Into::into)
        .map_err(rerr)
}

// ------------------------------------------------------------ 道路資料下載區域

/// 可下載的 PBF 區域。
#[derive(Debug, Clone, PartialEq)]
pub struct RouteRegionDto {
    pub id: String,
    pub name: String,
    pub pbf_url: String,
}

/// 從區域索引檔（GeoJSON）找出涵蓋 `bounds` 的區域，小的在前。
pub fn route_regions_covering(
    index_path: String,
    bounds: BoundsDto,
) -> anyhow::Result<Vec<RouteRegionDto>> {
    let json = std::fs::read_to_string(&index_path)
        .map_err(|e| rerr(RouteError::RegionIndexInvalid(e.to_string())))?;
    let list = regions::regions_covering(&json, &bounds.into()).map_err(rerr)?;
    Ok(list
        .into_iter()
        .map(|r| RouteRegionDto {
            id: r.id,
            name: r.name,
            pbf_url: r.pbf_url,
        })
        .collect())
}

/// 範圍是否可匯入；不行時回傳錯誤碼（`ROUTE_AREA_TOO_LARGE` 等）。
#[flutter_rust_bridge::frb(sync)]
pub fn route_check_bounds(bounds: BoundsDto) -> Option<String> {
    nextak_route::import::check_bounds(&bounds.into())
        .err()
        .map(|e| e.code().to_string())
}

// ------------------------------------------------------------ 導航

/// 導航進度。
#[derive(Debug, Clone, PartialEq)]
pub struct NavProgressDto {
    pub snapped: GeoPointDto,
    pub along_m: f64,
    pub remaining_m: f64,
    pub remaining_s: f64,
    pub next_maneuver: Option<u32>,
    pub distance_to_next_m: f64,
    pub deviation_m: f64,
    pub off_route: bool,
    pub arrived: bool,
}

static NAV: Mutex<Option<NavTracker>> = Mutex::new(None);

/// 開始導航（取代進行中的導航）。
#[flutter_rust_bridge::frb(sync)]
pub fn nav_start(route: RouteDto, arrive_radius_m: f64, off_route_m: f64) {
    let cfg = NavConfig {
        arrive_radius_m: arrive_radius_m.clamp(5.0, 1000.0),
        off_route_m: off_route_m.clamp(10.0, 500.0),
        ..NavConfig::default()
    };
    *NAV.lock().unwrap_or_else(|e| e.into_inner()) = Some(NavTracker::new(route.into(), cfg));
}

/// 處理一筆定位；沒有導航時回傳 None。
#[flutter_rust_bridge::frb(sync)]
pub fn nav_update(lat: f64, lon: f64, accuracy_m: Option<f64>) -> Option<NavProgressDto> {
    let mut g = NAV.lock().unwrap_or_else(|e| e.into_inner());
    let t = g.as_mut()?;
    let p = t.update((lat, lon), accuracy_m);
    Some(NavProgressDto {
        snapped: GeoPointDto {
            lat: p.snapped.0,
            lon: p.snapped.1,
        },
        along_m: p.along_m,
        remaining_m: p.remaining_m,
        remaining_s: p.remaining_s,
        next_maneuver: p.next_maneuver.map(|i| i as u32),
        distance_to_next_m: p.distance_to_next_m,
        deviation_m: p.deviation_m,
        off_route: p.off_route,
        arrived: p.arrived,
    })
}

/// 結束導航。
#[flutter_rust_bridge::frb(sync)]
pub fn nav_stop() {
    *NAV.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

/// 把路線簡化成最多 `max_points` 個點（分享給隊友用）。
#[flutter_rust_bridge::frb(sync)]
pub fn route_simplify(points: Vec<GeoPointDto>, max_points: u32) -> Vec<GeoPointDto> {
    let pts: Vec<(f64, f64)> = points.iter().map(|p| (p.lat, p.lon)).collect();
    simplify::simplify_to(&pts, max_points as usize)
        .into_iter()
        .map(|(lat, lon)| GeoPointDto { lat, lon })
        .collect()
}

// ------------------------------------------------------------ 分享路線模型

/// 分享給隊友（或隊友分享來）的路線與進度。
#[derive(Debug, Clone, PartialEq)]
pub struct SharedRouteDto {
    pub uid: String,
    pub name: String,
    pub owner_uid: String,
    pub owner_callsign: String,
    pub mode: TravelModeDto,
    pub points: Vec<GeoPointDto>,
    pub eta_ms: Option<i64>,
    pub remaining_m: Option<f64>,
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

impl From<SharedRoute> for SharedRouteDto {
    fn from(r: SharedRoute) -> Self {
        SharedRouteDto {
            uid: r.uid,
            name: r.name,
            owner_uid: r.owner_uid,
            owner_callsign: r.owner_callsign,
            mode: r.mode.into(),
            points: r
                .points
                .into_iter()
                .map(|(lat, lon)| GeoPointDto { lat, lon })
                .collect(),
            eta_ms: r.eta_ms,
            remaining_m: r.remaining_m,
            timestamp_ms: r.timestamp_ms,
            stale_ms: r.stale_ms,
        }
    }
}

impl From<SharedRouteDto> for SharedRoute {
    fn from(r: SharedRouteDto) -> Self {
        SharedRoute {
            uid: r.uid,
            name: r.name,
            owner_uid: r.owner_uid,
            owner_callsign: r.owner_callsign,
            mode: r.mode.into(),
            points: r.points.into_iter().map(|p| (p.lat, p.lon)).collect(),
            eta_ms: r.eta_ms,
            remaining_m: r.remaining_m,
            timestamp_ms: r.timestamp_ms,
            stale_ms: r.stale_ms,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn online_parse_nav_and_errors() {
        let json = r#"{"code":"Ok","routes":[{"legs":[{"steps":[
          {"distance":111.2,"duration":10,"name":"A","geometry":{"coordinates":[[121.0,25.0],[121.0,25.001]]},"maneuver":{"type":"depart"}},
          {"distance":0,"duration":0,"name":"A","geometry":{"coordinates":[[121.0,25.001],[121.0,25.001]]},"maneuver":{"type":"arrive"}}]}]}]}"#;
        let r = route_parse_online(json.into(), TravelModeDto::Walk).unwrap();
        assert!(r.online);
        assert_eq!(r.maneuvers.first().unwrap().kind, ManeuverKindDto::Depart);
        let back: Route = r.clone().into();
        assert_eq!(RouteDto::from(back), r);
        nav_start(r.clone(), 20.0, 30.0);
        let p = nav_update(25.0005, 121.0, Some(5.0)).unwrap();
        assert!((p.remaining_m - 55.6).abs() < 1.0, "{}", p.remaining_m);
        assert!(nav_update(25.001, 121.0, None).unwrap().arrived);
        nav_stop();
        assert!(nav_update(25.0, 121.0, None).is_none());
        let e = route_parse_online("{}".into(), TravelModeDto::Walk).unwrap_err();
        assert!(e.to_string().starts_with("ROUTE_ONLINE_NO_ROUTE"));
        let e = route_graph_info("/nonexistent.nxrg".into()).unwrap_err();
        assert!(e.to_string().starts_with("ROUTE_IO"));
        assert_eq!(
            route_check_bounds(BoundsDto {
                west: 0.0,
                south: 0.0,
                east: 10.0,
                north: 1.0
            })
            .as_deref(),
            Some("ROUTE_AREA_TOO_LARGE")
        );
        let s = route_simplify(
            (0..10)
                .map(|i| GeoPointDto {
                    lat: 25.0 + i as f64 * 0.001,
                    lon: 121.0,
                })
                .collect(),
            5,
        );
        assert_eq!(s.len(), 2);
    }

    #[test]
    fn shared_route_roundtrip() {
        let d = SharedRouteDto {
            uid: "r".into(),
            name: "n".into(),
            owner_uid: "o".into(),
            owner_callsign: "O".into(),
            mode: TravelModeDto::Drive,
            points: vec![
                GeoPointDto { lat: 1.0, lon: 2.0 },
                GeoPointDto { lat: 3.0, lon: 4.0 },
            ],
            eta_ms: Some(5),
            remaining_m: None,
            timestamp_ms: 1,
            stale_ms: 2,
        };
        let m: SharedRoute = d.clone().into();
        assert_eq!(SharedRouteDto::from(m), d);
    }
}
