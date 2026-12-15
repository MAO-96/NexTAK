//! 離線道路圖：記憶體結構、檔案格式（`.nxrg`）與最近道路查詢。
//!
//! 每段道路存成兩條有向邊（a→b、b→a），各自記錄開車速度（0 = 此方向不可開車）與可否步行，
//! 所以一個節點的出邊數就是相連的道路段數，產生轉彎指示時用來判斷路口。

use std::collections::HashMap;
use std::io::{Read, Write};
use std::path::Path;

use crate::error::RouteError;
use crate::geo;
use crate::profile::{RoadClass, WALK_SPEED_MPS};
use nextak_model::TravelMode;

const MAGIC: &[u8; 4] = b"NXRG";
const VERSION: u32 = 1;
/// 空間索引的格子大小（度，約 1 km）。
const CELL_DEG: f64 = 0.01;
/// 沒有道路名稱。
pub const NO_NAME: u32 = u32::MAX;

/// 邊旗標：可步行。
pub const FLAG_FOOT: u8 = 1;
/// 邊旗標：圓環。
pub const FLAG_ROUNDABOUT: u8 = 2;

/// 經緯度範圍。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Bounds {
    pub west: f64,
    pub south: f64,
    pub east: f64,
    pub north: f64,
}

impl Bounds {
    pub fn contains(&self, lat: f64, lon: f64) -> bool {
        lat >= self.south && lat <= self.north && lon >= self.west && lon <= self.east
    }

    pub fn is_valid(&self) -> bool {
        [self.west, self.south, self.east, self.north]
            .iter()
            .all(|v| v.is_finite())
            && self.west < self.east
            && self.south < self.north
            && (-90.0..=90.0).contains(&self.south)
            && (-90.0..=90.0).contains(&self.north)
            && (-180.0..=180.0).contains(&self.west)
            && (-180.0..=180.0).contains(&self.east)
    }

    pub fn expanded(&self, deg: f64) -> Bounds {
        Bounds {
            west: self.west - deg,
            south: self.south - deg,
            east: self.east + deg,
            north: self.north + deg,
        }
    }
}

/// 一條有向邊。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Edge {
    pub to: u32,
    /// 長度（公尺）。
    pub length_m: f32,
    /// 道路名稱索引；[`NO_NAME`] 表示沒有名稱。
    pub name: u32,
    pub class: u8,
    /// 開車速度（km/h）；0 表示此方向不可開車。
    pub car_kmh: u8,
    pub flags: u8,
}

impl Edge {
    pub fn allows(&self, mode: TravelMode) -> bool {
        match mode {
            TravelMode::Drive => self.car_kmh > 0,
            TravelMode::Walk => self.flags & FLAG_FOOT != 0,
        }
    }

    /// 通過此邊的時間（秒）。不可通行時為無限大。
    pub fn cost_s(&self, mode: TravelMode) -> f64 {
        if !self.allows(mode) {
            return f64::INFINITY;
        }
        match mode {
            TravelMode::Drive => f64::from(self.length_m) / (f64::from(self.car_kmh) / 3.6),
            TravelMode::Walk => f64::from(self.length_m) / WALK_SPEED_MPS,
        }
    }

    pub fn road_class(&self) -> RoadClass {
        RoadClass::from_u8(self.class)
    }

    pub fn roundabout(&self) -> bool {
        self.flags & FLAG_ROUNDABOUT != 0
    }
}

/// 離線道路圖。
#[derive(Debug, Clone)]
pub struct Graph {
    pub bounds: Bounds,
    /// 節點緯度（1e-7 度）。
    pub lat: Vec<i32>,
    /// 節點經度（1e-7 度）。
    pub lon: Vec<i32>,
    /// CSR：節點 i 的出邊為 `edges[first_edge[i]..first_edge[i+1]]`。
    pub first_edge: Vec<u32>,
    pub edges: Vec<Edge>,
    pub names: Vec<String>,
    /// 每條邊的起點（載入時建立）。
    edge_from: Vec<u32>,
    /// 空間索引：格子 → 邊（每段道路只放 from < to 的那一條）。
    grid: HashMap<(i32, i32), Vec<u32>>,
    max_car_kmh: u8,
}

/// 把座標吸附到最近道路的結果。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Snap {
    /// 邊索引（from < to 的那一條）。
    pub edge: u32,
    /// 在邊上的比例（0 = from，1 = to）。
    pub t: f64,
    pub point: (f64, f64),
    pub distance_m: f64,
}

impl Graph {
    /// 由 CSR 陣列建立（會建立空間索引）。
    pub fn new(
        bounds: Bounds,
        lat: Vec<i32>,
        lon: Vec<i32>,
        first_edge: Vec<u32>,
        edges: Vec<Edge>,
        names: Vec<String>,
    ) -> Result<Graph, RouteError> {
        let n = lat.len();
        if lon.len() != n || first_edge.len() != n + 1 {
            return Err(RouteError::DataInvalid("array sizes"));
        }
        if first_edge.last().copied() != Some(edges.len() as u32)
            || first_edge.windows(2).any(|w| w[0] > w[1])
        {
            return Err(RouteError::DataInvalid("edge index"));
        }
        if edges
            .iter()
            .any(|e| e.to as usize >= n || (e.name != NO_NAME && e.name as usize >= names.len()))
        {
            return Err(RouteError::DataInvalid("edge target"));
        }
        let mut g = Graph {
            bounds,
            lat,
            lon,
            first_edge,
            edges,
            names,
            edge_from: Vec::new(),
            grid: HashMap::new(),
            max_car_kmh: 0,
        };
        g.index();
        Ok(g)
    }

    fn index(&mut self) {
        let n = self.lat.len();
        let mut from = vec![0u32; self.edges.len()];
        for u in 0..n {
            for e in self.first_edge[u]..self.first_edge[u + 1] {
                from[e as usize] = u as u32;
            }
        }
        self.edge_from = from;
        self.max_car_kmh = self.edges.iter().map(|e| e.car_kmh).max().unwrap_or(0);
        let mut grid: HashMap<(i32, i32), Vec<u32>> = HashMap::new();
        for (i, e) in self.edges.iter().enumerate() {
            let u = self.edge_from[i];
            if u >= e.to {
                continue;
            }
            let a = self.coord(u);
            let b = self.coord(e.to);
            let (c0, r0) = cell(a);
            let (c1, r1) = cell(b);
            for c in c0.min(c1)..=c0.max(c1) {
                for r in r0.min(r1)..=r0.max(r1) {
                    grid.entry((c, r)).or_default().push(i as u32);
                }
            }
        }
        self.grid = grid;
    }

    pub fn node_count(&self) -> usize {
        self.lat.len()
    }

    /// 節點座標（緯度, 經度）。
    pub fn coord(&self, node: u32) -> (f64, f64) {
        (
            f64::from(self.lat[node as usize]) / 1e7,
            f64::from(self.lon[node as usize]) / 1e7,
        )
    }

    pub fn edge_from(&self, edge: u32) -> u32 {
        self.edge_from[edge as usize]
    }

    pub fn out_edges(&self, node: u32) -> std::ops::Range<u32> {
        self.first_edge[node as usize]..self.first_edge[node as usize + 1]
    }

    /// 節點相連的道路段數。
    pub fn degree(&self, node: u32) -> usize {
        self.out_edges(node).len()
    }

    /// 找 a→b 的邊。
    pub fn find_edge(&self, a: u32, b: u32) -> Option<u32> {
        self.out_edges(a).find(|&e| self.edges[e as usize].to == b)
    }

    pub fn name(&self, idx: u32) -> Option<&str> {
        if idx == NO_NAME {
            None
        } else {
            self.names.get(idx as usize).map(String::as_str)
        }
    }

    /// 最高車速（km/h），A* 估計值用。
    pub fn max_car_kmh(&self) -> u8 {
        self.max_car_kmh
    }

    /// 找 `max_m` 公尺內最近、且 `mode` 至少能單向通行的道路段。
    pub fn snap(&self, p: (f64, f64), mode: TravelMode, max_m: f64) -> Option<Snap> {
        let (c, r) = cell(p);
        let cells_lat = (max_m / 111_000.0 / CELL_DEG).ceil() as i32;
        let k = p.0.to_radians().cos().max(0.05);
        let cells_lon = (max_m / (111_000.0 * k) / CELL_DEG).ceil() as i32;
        let mut best: Option<Snap> = None;
        // 由內往外一圈一圈找，找到後再多看一圈即可停止。
        let rings = cells_lat.max(cells_lon).max(1);
        let mut found_ring = None;
        for ring in 0..=rings {
            if let Some(f) = found_ring {
                if ring > f + 1 {
                    break;
                }
            }
            for dc in -ring..=ring {
                for dr in -ring..=ring {
                    if dc.abs() != ring && dr.abs() != ring {
                        continue;
                    }
                    if dc.abs() > cells_lon || dr.abs() > cells_lat {
                        continue;
                    }
                    let Some(list) = self.grid.get(&(c + dc, r + dr)) else {
                        continue;
                    };
                    for &ei in list {
                        let e = &self.edges[ei as usize];
                        let u = self.edge_from[ei as usize];
                        let rev_ok = self
                            .find_edge(e.to, u)
                            .map(|x| self.edges[x as usize].allows(mode))
                            .unwrap_or(false);
                        if !e.allows(mode) && !rev_ok {
                            continue;
                        }
                        let pr = geo::project(p, self.coord(u), self.coord(e.to));
                        if pr.distance_m <= max_m
                            && best.is_none_or(|b| pr.distance_m < b.distance_m)
                        {
                            best = Some(Snap {
                                edge: ei,
                                t: pr.t,
                                point: pr.point,
                                distance_m: pr.distance_m,
                            });
                        }
                    }
                }
            }
            if best.is_some() && found_ring.is_none() {
                found_ring = Some(ring);
            }
        }
        best
    }

    /// 寫入 `.nxrg` 檔。
    pub fn write_to(&self, w: &mut impl Write) -> Result<(), RouteError> {
        w.write_all(MAGIC)?;
        w.write_all(&VERSION.to_le_bytes())?;
        for v in [
            self.bounds.west,
            self.bounds.south,
            self.bounds.east,
            self.bounds.north,
        ] {
            w.write_all(&v.to_le_bytes())?;
        }
        w.write_all(&(self.lat.len() as u32).to_le_bytes())?;
        w.write_all(&(self.edges.len() as u32).to_le_bytes())?;
        w.write_all(&(self.names.len() as u32).to_le_bytes())?;
        for v in &self.lat {
            w.write_all(&v.to_le_bytes())?;
        }
        for v in &self.lon {
            w.write_all(&v.to_le_bytes())?;
        }
        for v in &self.first_edge {
            w.write_all(&v.to_le_bytes())?;
        }
        for e in &self.edges {
            w.write_all(&e.to.to_le_bytes())?;
            w.write_all(&e.length_m.to_le_bytes())?;
            w.write_all(&e.name.to_le_bytes())?;
            w.write_all(&[e.class, e.car_kmh, e.flags])?;
        }
        for s in &self.names {
            w.write_all(&(s.len() as u32).to_le_bytes())?;
            w.write_all(s.as_bytes())?;
        }
        Ok(())
    }

    /// 讀取 `.nxrg` 檔。
    pub fn read_from(r: &mut impl Read) -> Result<Graph, RouteError> {
        let mut magic = [0u8; 4];
        r.read_exact(&mut magic)
            .map_err(|_| RouteError::DataInvalid("header"))?;
        if &magic != MAGIC {
            return Err(RouteError::DataInvalid("magic"));
        }
        if read_u32(r)? != VERSION {
            return Err(RouteError::DataInvalid("version"));
        }
        let mut b = [0f64; 4];
        for v in &mut b {
            let mut buf = [0u8; 8];
            r.read_exact(&mut buf)
                .map_err(|_| RouteError::DataInvalid("bounds"))?;
            *v = f64::from_le_bytes(buf);
        }
        let n = read_u32(r)? as usize;
        let m = read_u32(r)? as usize;
        let names = read_u32(r)? as usize;
        // 防止損壞檔案要求過大的記憶體（上限約 2 億條邊）。
        if n > 100_000_000 || m > 200_000_000 || names > 50_000_000 {
            return Err(RouteError::DataInvalid("too large"));
        }
        let lat = read_i32s(r, n)?;
        let lon = read_i32s(r, n)?;
        let first_edge = read_i32s(r, n + 1)?.into_iter().map(|v| v as u32).collect();
        let mut edges = Vec::with_capacity(m);
        let mut buf = [0u8; 15];
        for _ in 0..m {
            r.read_exact(&mut buf)
                .map_err(|_| RouteError::DataInvalid("edges"))?;
            edges.push(Edge {
                to: u32::from_le_bytes(buf[0..4].try_into().unwrap()),
                length_m: f32::from_le_bytes(buf[4..8].try_into().unwrap()),
                name: u32::from_le_bytes(buf[8..12].try_into().unwrap()),
                class: buf[12],
                car_kmh: buf[13],
                flags: buf[14],
            });
        }
        let mut name_list = Vec::with_capacity(names);
        for _ in 0..names {
            let len = read_u32(r)? as usize;
            if len > 4096 {
                return Err(RouteError::DataInvalid("name"));
            }
            let mut s = vec![0u8; len];
            r.read_exact(&mut s)
                .map_err(|_| RouteError::DataInvalid("name"))?;
            name_list.push(String::from_utf8(s).map_err(|_| RouteError::DataInvalid("name"))?);
        }
        let bounds = Bounds {
            west: b[0],
            south: b[1],
            east: b[2],
            north: b[3],
        };
        Graph::new(bounds, lat, lon, first_edge, edges, name_list)
    }

    pub fn save(&self, path: &Path) -> Result<(), RouteError> {
        let tmp = path.with_extension("tmp");
        {
            let f = std::fs::File::create(&tmp)?;
            let mut w = std::io::BufWriter::new(f);
            self.write_to(&mut w)?;
            w.flush()?;
        }
        std::fs::rename(&tmp, path)?;
        Ok(())
    }

    pub fn load(path: &Path) -> Result<Graph, RouteError> {
        let f = std::fs::File::open(path)?;
        Graph::read_from(&mut std::io::BufReader::new(f))
    }
}

fn cell(p: (f64, f64)) -> (i32, i32) {
    (
        (p.1 / CELL_DEG).floor() as i32,
        (p.0 / CELL_DEG).floor() as i32,
    )
}

fn read_u32(r: &mut impl Read) -> Result<u32, RouteError> {
    let mut buf = [0u8; 4];
    r.read_exact(&mut buf)
        .map_err(|_| RouteError::DataInvalid("truncated"))?;
    Ok(u32::from_le_bytes(buf))
}

fn read_i32s(r: &mut impl Read, n: usize) -> Result<Vec<i32>, RouteError> {
    let mut raw = vec![0u8; n * 4];
    r.read_exact(&mut raw)
        .map_err(|_| RouteError::DataInvalid("truncated"))?;
    Ok(raw
        .chunks_exact(4)
        .map(|c| i32::from_le_bytes(c.try_into().unwrap()))
        .collect())
}

/// 測試與匯入用：由「節點座標＋無向道路段」建立道路圖。
pub struct GraphBuilder {
    bounds: Bounds,
    lat: Vec<i32>,
    lon: Vec<i32>,
    /// (from, edge)
    edges: Vec<(u32, Edge)>,
    names: Vec<String>,
    name_index: HashMap<String, u32>,
}

/// 一段無向道路的屬性。
#[derive(Debug, Clone, Copy)]
pub struct SegmentAttrs {
    pub class: RoadClass,
    pub car_forward_kmh: u8,
    pub car_backward_kmh: u8,
    pub foot: bool,
    pub roundabout: bool,
}

impl GraphBuilder {
    pub fn new(bounds: Bounds) -> Self {
        Self {
            bounds,
            lat: Vec::new(),
            lon: Vec::new(),
            edges: Vec::new(),
            names: Vec::new(),
            name_index: HashMap::new(),
        }
    }

    pub fn add_node(&mut self, lat: f64, lon: f64) -> u32 {
        self.lat.push((lat * 1e7).round() as i32);
        self.lon.push((lon * 1e7).round() as i32);
        (self.lat.len() - 1) as u32
    }

    pub fn node_count(&self) -> usize {
        self.lat.len()
    }

    pub fn intern_name(&mut self, name: Option<&str>) -> u32 {
        let Some(name) = name.filter(|s| !s.is_empty()) else {
            return NO_NAME;
        };
        if let Some(&i) = self.name_index.get(name) {
            return i;
        }
        let i = self.names.len() as u32;
        self.names.push(name.to_string());
        self.name_index.insert(name.to_string(), i);
        i
    }

    fn coord(&self, n: u32) -> (f64, f64) {
        (
            f64::from(self.lat[n as usize]) / 1e7,
            f64::from(self.lon[n as usize]) / 1e7,
        )
    }

    /// 加入一段 a–b 道路（同時建立兩個方向的邊）。
    pub fn add_segment(&mut self, a: u32, b: u32, name: u32, s: SegmentAttrs) {
        if a == b {
            return;
        }
        let len = geo::distance_m(self.coord(a), self.coord(b)) as f32;
        let mut flags = 0;
        if s.foot {
            flags |= FLAG_FOOT;
        }
        if s.roundabout {
            flags |= FLAG_ROUNDABOUT;
        }
        let base = Edge {
            to: b,
            length_m: len,
            name,
            class: s.class as u8,
            car_kmh: s.car_forward_kmh,
            flags,
        };
        self.edges.push((a, base));
        self.edges.push((
            b,
            Edge {
                to: a,
                car_kmh: s.car_backward_kmh,
                ..base
            },
        ));
    }

    /// 移除節點數少於 `min_nodes` 的連通區塊（裁切邊界產生的零碎道路），然後建立道路圖。
    pub fn build(self, min_nodes: usize) -> Result<Graph, RouteError> {
        let n = self.lat.len();
        // 併查集找連通區塊。
        let mut parent: Vec<u32> = (0..n as u32).collect();
        fn find(p: &mut [u32], mut x: u32) -> u32 {
            while p[x as usize] != x {
                p[x as usize] = p[p[x as usize] as usize];
                x = p[x as usize];
            }
            x
        }
        for (a, e) in &self.edges {
            let ra = find(&mut parent, *a);
            let rb = find(&mut parent, e.to);
            if ra != rb {
                parent[ra as usize] = rb;
            }
        }
        let mut size = vec![0u32; n];
        let mut used = vec![false; n];
        for (a, e) in &self.edges {
            used[*a as usize] = true;
            used[e.to as usize] = true;
        }
        for (i, &u) in used.iter().enumerate() {
            if u {
                let r = find(&mut parent, i as u32);
                size[r as usize] += 1;
            }
        }
        let mut remap = vec![u32::MAX; n];
        let mut lat = Vec::new();
        let mut lon = Vec::new();
        for (i, &u) in used.iter().enumerate() {
            if !u {
                continue;
            }
            let r = find(&mut parent, i as u32);
            if (size[r as usize] as usize) < min_nodes {
                continue;
            }
            remap[i] = lat.len() as u32;
            lat.push(self.lat[i]);
            lon.push(self.lon[i]);
        }
        if lat.is_empty() {
            return Err(RouteError::EmptyArea);
        }
        let mut edges: Vec<(u32, Edge)> = self
            .edges
            .into_iter()
            .filter_map(|(a, mut e)| {
                let na = remap[a as usize];
                let nb = remap[e.to as usize];
                if na == u32::MAX || nb == u32::MAX {
                    return None;
                }
                e.to = nb;
                Some((na, e))
            })
            .collect();
        edges.sort_by_key(|(a, e)| (*a, e.to));
        let mut first_edge = vec![0u32; lat.len() + 1];
        for (a, _) in &edges {
            first_edge[*a as usize + 1] += 1;
        }
        for i in 0..lat.len() {
            first_edge[i + 1] += first_edge[i];
        }
        let edges = edges.into_iter().map(|(_, e)| e).collect();
        Graph::new(self.bounds, lat, lon, first_edge, edges, self.names)
    }
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    pub fn attrs(class: RoadClass, kmh: u8, oneway: bool) -> SegmentAttrs {
        SegmentAttrs {
            class,
            car_forward_kmh: kmh,
            car_backward_kmh: if oneway { 0 } else { kmh },
            foot: true,
            roundabout: false,
        }
    }

    /// 測試用格狀街道：`size`×`size` 個路口，間距約 111 m（0.001 度）。
    #[allow(clippy::needless_range_loop)]
    pub fn grid_graph(size: usize) -> Graph {
        let bounds = Bounds {
            west: 121.0,
            south: 25.0,
            east: 121.0 + size as f64 * 0.001,
            north: 25.0 + size as f64 * 0.001,
        };
        let mut b = GraphBuilder::new(bounds);
        let mut ids = vec![vec![0u32; size]; size];
        for (r, row) in ids.iter_mut().enumerate() {
            for (c, id) in row.iter_mut().enumerate() {
                *id = b.add_node(25.0 + r as f64 * 0.001, 121.0 + c as f64 * 0.001);
            }
        }
        for r in 0..size {
            let name = b.intern_name(Some(&format!("Row {r}")));
            for c in 0..size - 1 {
                b.add_segment(
                    ids[r][c],
                    ids[r][c + 1],
                    name,
                    attrs(RoadClass::Residential, 30, false),
                );
            }
        }
        for c in 0..size {
            let name = b.intern_name(Some(&format!("Col {c}")));
            for r in 0..size - 1 {
                b.add_segment(
                    ids[r][c],
                    ids[r + 1][c],
                    name,
                    attrs(RoadClass::Residential, 30, false),
                );
            }
        }
        b.build(1).unwrap()
    }

    #[test]
    fn roundtrip_file_format() {
        let g = grid_graph(4);
        let mut buf = Vec::new();
        g.write_to(&mut buf).unwrap();
        let h = Graph::read_from(&mut buf.as_slice()).unwrap();
        assert_eq!(h.lat, g.lat);
        assert_eq!(h.edges, g.edges);
        assert_eq!(h.names, g.names);
        assert_eq!(h.bounds, g.bounds);
        // 損壞的檔案回報錯誤而不是崩潰。
        assert!(Graph::read_from(&mut &buf[..buf.len() / 2]).is_err());
        let mut bad = buf.clone();
        bad[0] = b'X';
        assert!(matches!(
            Graph::read_from(&mut bad.as_slice()),
            Err(RouteError::DataInvalid(_))
        ));
    }

    #[test]
    fn snaps_to_nearest_road() {
        let g = grid_graph(4);
        // 在 Row 1 與 Row 2 之間、靠近 Row 1。
        let s = g
            .snap((25.0012, 121.0015), TravelMode::Drive, 500.0)
            .unwrap();
        let e = g.edges[s.edge as usize];
        let a = g.coord(g.edge_from(s.edge));
        let b = g.coord(e.to);
        assert!((a.0 - 25.001).abs() < 1e-9 && (b.0 - 25.001).abs() < 1e-9);
        assert!((s.distance_m - 22.2).abs() < 1.0, "{}", s.distance_m);
        assert!(g.snap((26.0, 122.0), TravelMode::Drive, 500.0).is_none());
    }

    #[test]
    fn drops_small_fragments() {
        let bounds = Bounds {
            west: 0.0,
            south: 0.0,
            east: 1.0,
            north: 1.0,
        };
        let mut b = GraphBuilder::new(bounds);
        let n: Vec<u32> = (0..5)
            .map(|i| b.add_node(0.1, 0.1 + i as f64 * 0.001))
            .collect();
        for w in n.windows(2) {
            b.add_segment(
                w[0],
                w[1],
                NO_NAME,
                attrs(RoadClass::Residential, 30, false),
            );
        }
        let x = b.add_node(0.5, 0.5);
        let y = b.add_node(0.5, 0.501);
        b.add_segment(x, y, NO_NAME, attrs(RoadClass::Service, 15, false));
        let g = b.build(3).unwrap();
        assert_eq!(g.node_count(), 5);
    }
}
