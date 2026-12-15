//! 把 OpenStreetMap PBF 檔（`.osm.pbf`）裁切成指定範圍，建成離線道路圖。
//!
//! 讀兩遍檔案，記憶體只跟「區域內的道路」有關，不必把整個檔案的節點放進記憶體：
//! 1. 讀所有 way，留下開車或步行可通行的道路與它們用到的節點 ID；
//! 2. 讀所有節點，只記下第 1 步需要的節點座標；
//! 3. 只保留落在範圍內的道路段，移除零碎的小區塊，建成 [`Graph`]。

use std::io::Read;
use std::path::Path;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Arc;

use osmpbf::{BlobDecode, BlobReader};

use crate::error::RouteError;
use crate::graph::{Bounds, Graph, GraphBuilder, SegmentAttrs};
use crate::profile::way_access;

/// 範圍邊長上限（度）。
pub const MAX_SPAN_DEG: f64 = 3.0;
/// 移除節點數少於此值的連通區塊。
pub const MIN_COMPONENT_NODES: usize = 20;
/// 裁切時往外多留的邊界（度，約 500 m），讓範圍邊緣的道路仍能接上。
const MARGIN_DEG: f64 = 0.005;

/// 匯入階段。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ImportStage {
    /// 第 1 遍：讀道路。
    Ways,
    /// 第 2 遍：讀節點座標。
    Nodes,
    /// 建立道路圖。
    Build,
}

struct WayRec {
    start: usize,
    len: u32,
    name: u32,
    attrs: SegmentAttrs,
}

struct CountingReader<R> {
    inner: R,
    count: Arc<AtomicU64>,
}

impl<R: Read> Read for CountingReader<R> {
    fn read(&mut self, buf: &mut [u8]) -> std::io::Result<usize> {
        let n = self.inner.read(buf)?;
        self.count.fetch_add(n as u64, Ordering::Relaxed);
        Ok(n)
    }
}

/// 檢查範圍是否可匯入。
pub fn check_bounds(b: &Bounds) -> Result<(), RouteError> {
    if !b.is_valid() {
        return Err(RouteError::EmptyArea);
    }
    if b.east - b.west > MAX_SPAN_DEG || b.north - b.south > MAX_SPAN_DEG {
        return Err(RouteError::AreaTooLarge);
    }
    Ok(())
}

/// 從 PBF 檔匯入 `bounds` 範圍內的道路。`progress(stage, 0..1)`；`cancel` 設為 true 時中止。
pub fn import_pbf(
    path: &Path,
    bounds: Bounds,
    progress: &mut dyn FnMut(ImportStage, f64),
    cancel: &AtomicBool,
) -> Result<Graph, RouteError> {
    check_bounds(&bounds)?;
    let total = std::fs::metadata(path)?.len().max(1);
    let clip = bounds.expanded(MARGIN_DEG);
    let mut builder = GraphBuilder::new(bounds);

    // 第 1 遍：道路。
    let mut ways: Vec<WayRec> = Vec::new();
    let mut refs: Vec<i64> = Vec::new();
    for_each_block(path, total, ImportStage::Ways, progress, cancel, |block| {
        for group in block.groups() {
            for way in group.ways() {
                let Some(acc) = way_access(way.tags()) else {
                    continue;
                };
                let mut name = None;
                let mut reference = None;
                for (k, v) in way.tags() {
                    match k {
                        "name" => name = Some(v),
                        "ref" => reference = Some(v),
                        _ => {}
                    }
                }
                let start = refs.len();
                refs.extend(way.refs());
                let len = (refs.len() - start) as u32;
                if len < 2 {
                    refs.truncate(start);
                    continue;
                }
                ways.push(WayRec {
                    start,
                    len,
                    name: builder.intern_name(name.or(reference)),
                    attrs: SegmentAttrs {
                        class: acc.class,
                        car_forward_kmh: acc.car_forward_kmh,
                        car_backward_kmh: acc.car_backward_kmh,
                        foot: acc.foot,
                        roundabout: acc.roundabout,
                    },
                });
            }
        }
    })?;
    if ways.is_empty() {
        return Err(RouteError::EmptyArea);
    }

    // 第 2 遍：節點座標（只記需要的）。
    let mut needed = refs.clone();
    needed.sort_unstable();
    needed.dedup();
    let mut coords: Vec<(i32, i32)> = vec![(i32::MIN, i32::MIN); needed.len()];
    for_each_block(path, total, ImportStage::Nodes, progress, cancel, |block| {
        let mut put = |id: i64, lat: i32, lon: i32| {
            if let Ok(i) = needed.binary_search(&id) {
                coords[i] = (lat, lon);
            }
        };
        for group in block.groups() {
            for n in group.dense_nodes() {
                put(n.id(), n.decimicro_lat(), n.decimicro_lon());
            }
            for n in group.nodes() {
                put(n.id(), n.decimicro_lat(), n.decimicro_lon());
            }
        }
    })?;

    // 建圖：只保留兩端都有座標、且至少一端在範圍內的道路段。
    progress(ImportStage::Build, 0.0);
    let inside = |c: (i32, i32)| {
        c.0 != i32::MIN && clip.contains(f64::from(c.0) / 1e7, f64::from(c.1) / 1e7)
    };
    let mut node_of: Vec<u32> = vec![u32::MAX; needed.len()];
    let way_count = ways.len();
    for (wi, w) in ways.iter().enumerate() {
        if wi % 50_000 == 0 {
            if cancel.load(Ordering::Relaxed) {
                return Err(RouteError::Cancelled);
            }
            progress(ImportStage::Build, wi as f64 / way_count as f64 * 0.8);
        }
        let ids = &refs[w.start..w.start + w.len as usize];
        let mut prev: Option<(usize, bool)> = None;
        for id in ids {
            let Ok(i) = needed.binary_search(id) else {
                prev = None;
                continue;
            };
            let c = coords[i];
            let ok = c.0 != i32::MIN;
            let ins = ok && inside(c);
            if let Some((pi, pins)) = prev {
                if ok && (ins || pins) {
                    let pc = coords[pi];
                    if inside(pc) || inside(c) {
                        let a = node_id(&mut builder, &mut node_of, pi, pc);
                        let b = node_id(&mut builder, &mut node_of, i, c);
                        builder.add_segment(a, b, w.name, w.attrs);
                    }
                }
            }
            prev = if ok { Some((i, ins)) } else { None };
        }
    }
    drop(refs);
    drop(needed);
    if builder.node_count() == 0 {
        return Err(RouteError::EmptyArea);
    }
    progress(ImportStage::Build, 0.9);
    let g = builder.build(MIN_COMPONENT_NODES)?;
    progress(ImportStage::Build, 1.0);
    Ok(g)
}

fn node_id(b: &mut GraphBuilder, node_of: &mut [u32], i: usize, c: (i32, i32)) -> u32 {
    if node_of[i] == u32::MAX {
        node_of[i] = b.add_node(f64::from(c.0) / 1e7, f64::from(c.1) / 1e7);
    }
    node_of[i]
}

fn for_each_block(
    path: &Path,
    total: u64,
    stage: ImportStage,
    progress: &mut dyn FnMut(ImportStage, f64),
    cancel: &AtomicBool,
    mut f: impl FnMut(&osmpbf::PrimitiveBlock),
) -> Result<(), RouteError> {
    let count = Arc::new(AtomicU64::new(0));
    let file = std::fs::File::open(path)?;
    let reader = BlobReader::new(CountingReader {
        inner: std::io::BufReader::with_capacity(1 << 20, file),
        count: count.clone(),
    });
    progress(stage, 0.0);
    let mut last = 0u64;
    for blob in reader {
        if cancel.load(Ordering::Relaxed) {
            return Err(RouteError::Cancelled);
        }
        let blob = blob?;
        if let BlobDecode::OsmData(block) = blob.decode()? {
            f(&block);
        }
        let done = count.load(Ordering::Relaxed);
        if done - last > total / 200 {
            last = done;
            progress(stage, (done as f64 / total as f64).min(1.0));
        }
    }
    progress(stage, 1.0);
    Ok(())
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use crate::router;
    use nextak_model::TravelMode;

    // ---- 測試用的極簡 PBF 產生器（未壓縮 blob） ----

    /// (way id, 節點 id, 標籤)
    pub type TestWay = (i64, Vec<i64>, Vec<(&'static str, &'static str)>);

    fn varint(out: &mut Vec<u8>, mut v: u64) {
        loop {
            let b = (v & 0x7f) as u8;
            v >>= 7;
            if v == 0 {
                out.push(b);
                break;
            }
            out.push(b | 0x80);
        }
    }

    fn key(out: &mut Vec<u8>, field: u32, wire: u32) {
        varint(out, u64::from((field << 3) | wire));
    }

    fn bytes(out: &mut Vec<u8>, field: u32, b: &[u8]) {
        key(out, field, 2);
        varint(out, b.len() as u64);
        out.extend_from_slice(b);
    }

    fn zig(v: i64) -> u64 {
        ((v << 1) ^ (v >> 63)) as u64
    }

    fn packed_sint(out: &mut Vec<u8>, field: u32, vals: &[i64]) {
        let mut p = Vec::new();
        for v in vals {
            varint(&mut p, zig(*v));
        }
        bytes(out, field, &p);
    }

    fn packed_uint(out: &mut Vec<u8>, field: u32, vals: &[u64]) {
        let mut p = Vec::new();
        for v in vals {
            varint(&mut p, *v);
        }
        bytes(out, field, &p);
    }

    fn blob(kind: &str, data: &[u8]) -> Vec<u8> {
        let mut b = Vec::new();
        bytes(&mut b, 1, data); // raw
        let mut h = Vec::new();
        bytes(&mut h, 1, kind.as_bytes());
        key(&mut h, 3, 0);
        varint(&mut h, b.len() as u64);
        let mut out = Vec::new();
        out.extend_from_slice(&(h.len() as u32).to_be_bytes());
        out.extend_from_slice(&h);
        out.extend_from_slice(&b);
        out
    }

    /// 一個節點區塊與一個道路區塊。`nodes` 為 (id, lat, lon)；`ways` 為 (id, refs, tags)。
    pub fn make_pbf(nodes: &[(i64, f64, f64)], ways: &[TestWay]) -> Vec<u8> {
        let mut out = Vec::new();
        let mut header = Vec::new();
        bytes(&mut header, 4, b"OsmSchema-V0.6");
        out.extend(blob("OSMHeader", &header));

        // 字串表：第 0 個必須是空字串。
        let mut strings: Vec<String> = vec![String::new()];
        let sid = |s: &str, strings: &mut Vec<String>| -> u64 {
            if let Some(i) = strings.iter().position(|x| x == s) {
                return i as u64;
            }
            strings.push(s.to_string());
            (strings.len() - 1) as u64
        };

        // 節點區塊（DenseNodes，granularity 100 → 單位 1e-7 度）。
        let mut dense = Vec::new();
        let (mut pid, mut plat, mut plon) = (0i64, 0i64, 0i64);
        let (mut ids, mut lats, mut lons) = (vec![], vec![], vec![]);
        for (id, lat, lon) in nodes {
            let la = (lat * 1e7).round() as i64;
            let lo = (lon * 1e7).round() as i64;
            ids.push(id - pid);
            lats.push(la - plat);
            lons.push(lo - plon);
            pid = *id;
            plat = la;
            plon = lo;
        }
        packed_sint(&mut dense, 1, &ids);
        packed_sint(&mut dense, 8, &lats);
        packed_sint(&mut dense, 9, &lons);
        let mut group = Vec::new();
        bytes(&mut group, 2, &dense);
        let mut st = Vec::new();
        bytes(&mut st, 1, b"");
        let mut block = Vec::new();
        bytes(&mut block, 1, &st);
        bytes(&mut block, 2, &group);
        out.extend(blob("OSMData", &block));

        // 道路區塊。
        let mut group = Vec::new();
        for (id, refs, tags) in ways {
            let mut w = Vec::new();
            key(&mut w, 1, 0);
            varint(&mut w, *id as u64);
            let ks: Vec<u64> = tags.iter().map(|(k, _)| sid(k, &mut strings)).collect();
            let vs: Vec<u64> = tags.iter().map(|(_, v)| sid(v, &mut strings)).collect();
            packed_uint(&mut w, 2, &ks);
            packed_uint(&mut w, 3, &vs);
            let mut prev = 0;
            let deltas: Vec<i64> = refs
                .iter()
                .map(|r| {
                    let d = r - prev;
                    prev = *r;
                    d
                })
                .collect();
            packed_sint(&mut w, 8, &deltas);
            bytes(&mut group, 3, &w);
        }
        let mut st = Vec::new();
        for s in &strings {
            bytes(&mut st, 1, s.as_bytes());
        }
        let mut block = Vec::new();
        bytes(&mut block, 1, &st);
        bytes(&mut block, 2, &group);
        out.extend(blob("OSMData", &block));
        out
    }

    /// L 形道路：往北 3 個節點後往東 3 個節點，另有一條範圍外的路與一棟建築。
    pub fn sample_pbf() -> Vec<u8> {
        let nodes = vec![
            (1, 25.000, 121.000),
            (2, 25.001, 121.000),
            (3, 25.002, 121.000),
            (4, 25.002, 121.001),
            (5, 25.002, 121.002),
            (6, 26.000, 122.000),
            (7, 26.001, 122.000),
            (8, 25.0005, 121.0005),
        ];
        let mut ways: Vec<TestWay> = vec![
            (
                10,
                vec![1, 2, 3],
                vec![("highway", "residential"), ("name", "北路")],
            ),
            (
                11,
                vec![3, 4, 5],
                vec![("highway", "residential"), ("name", "東路")],
            ),
            (12, vec![6, 7], vec![("highway", "primary")]),
            (13, vec![8, 2], vec![("building", "yes")]),
        ];
        // 讓連通區塊大於 MIN_COMPONENT_NODES：在東路後面接一段長路。
        let mut nodes = nodes;
        let mut tail = vec![5i64];
        for i in 0..MIN_COMPONENT_NODES as i64 {
            let id = 100 + i;
            nodes.push((id, 25.002, 121.003 + i as f64 * 0.0005));
            tail.push(id);
        }
        ways.push((14, tail, vec![("highway", "residential"), ("name", "東路")]));
        make_pbf(&nodes, &ways)
    }

    /// 8×8 格狀街道（合成資料，間距約 111 m），供 App 端綁定測試使用。
    pub fn grid_pbf() -> Vec<u8> {
        let mut nodes = Vec::new();
        let id = |r: i64, c: i64| 1000 + r * 8 + c;
        for r in 0..8 {
            for c in 0..8 {
                nodes.push((id(r, c), 25.0 + r as f64 * 0.001, 121.0 + c as f64 * 0.001));
            }
        }
        let mut ways: Vec<TestWay> = Vec::new();
        const ROWS: [&str; 8] = [
            "Row 0", "Row 1", "Row 2", "Row 3", "Row 4", "Row 5", "Row 6", "Row 7",
        ];
        const COLS: [&str; 8] = [
            "Col 0", "Col 1", "Col 2", "Col 3", "Col 4", "Col 5", "Col 6", "Col 7",
        ];
        for r in 0..8 {
            ways.push((
                10 + r,
                (0..8).map(|c| id(r, c)).collect(),
                vec![("highway", "residential"), ("name", ROWS[r as usize])],
            ));
        }
        for c in 0..8 {
            ways.push((
                20 + c,
                (0..8).map(|r| id(r, c)).collect(),
                vec![("highway", "residential"), ("name", COLS[c as usize])],
            ));
        }
        make_pbf(&nodes, &ways)
    }

    /// 測試資料檔與產生器一致（設定 NEXTAK_WRITE_FIXTURES=1 時重新產生）。
    #[test]
    fn grid_fixture_up_to_date() {
        let path =
            std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/grid.osm.pbf");
        let bytes = grid_pbf();
        if std::env::var_os("NEXTAK_WRITE_FIXTURES").is_some() {
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(&path, &bytes).unwrap();
        }
        assert_eq!(std::fs::read(&path).unwrap(), bytes);
    }

    #[test]
    fn imports_and_routes() {
        let dir = std::env::temp_dir().join(format!("nextak-route-test-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let pbf = dir.join("sample.osm.pbf");
        std::fs::write(&pbf, sample_pbf()).unwrap();
        let bounds = Bounds {
            west: 120.99,
            south: 24.99,
            east: 121.05,
            north: 25.01,
        };
        let mut stages = Vec::new();
        let g = import_pbf(
            &pbf,
            bounds,
            &mut |s, _| stages.push(s),
            &AtomicBool::new(false),
        )
        .unwrap();
        assert!(stages.contains(&ImportStage::Ways));
        assert!(stages.contains(&ImportStage::Build));
        // 建築與範圍外的道路不在圖裡。
        assert_eq!(g.node_count(), 5 + MIN_COMPONENT_NODES);
        assert!(g.names.iter().any(|n| n == "北路"));

        let file = dir.join("g.nxrg");
        g.save(&file).unwrap();
        let g = Graph::load(&file).unwrap();
        let r = router::route(
            &g,
            (25.0, 121.0),
            (25.002, 121.002),
            TravelMode::Drive,
            100.0,
        )
        .unwrap();
        let turn = r
            .maneuvers
            .iter()
            .find(|m| m.kind == crate::maneuver::ManeuverKind::Turn)
            .expect("turn");
        assert_eq!(turn.modifier, crate::maneuver::Modifier::Right);
        assert_eq!(turn.road.as_deref(), Some("東路"));

        // 範圍內沒有道路。
        let empty = Bounds {
            west: 100.0,
            south: 10.0,
            east: 100.1,
            north: 10.1,
        };
        assert!(matches!(
            import_pbf(&pbf, empty, &mut |_, _| {}, &AtomicBool::new(false)),
            Err(RouteError::EmptyArea)
        ));
        // 取消。
        assert!(matches!(
            import_pbf(&pbf, bounds, &mut |_, _| {}, &AtomicBool::new(true)),
            Err(RouteError::Cancelled)
        ));
        // 範圍太大。
        let big = Bounds {
            west: 100.0,
            south: 10.0,
            east: 110.0,
            north: 11.0,
        };
        assert!(matches!(check_bounds(&big), Err(RouteError::AreaTooLarge)));
        // 不是 PBF。
        let junk = dir.join("junk.pbf");
        std::fs::write(&junk, b"not a pbf file at all").unwrap();
        assert!(import_pbf(&junk, bounds, &mut |_, _| {}, &AtomicBool::new(false)).is_err());
        std::fs::remove_dir_all(&dir).ok();
    }
}
