//! 在離線道路圖上以 A* 算路。
//!
//! 起點與終點先吸附到最近可通行的道路段（[`Graph::snap`]），從吸附點沿道路出發、抵達。
//! 成本為行駛時間（秒）；估計值為直線距離除以圖上最高速度，所以結果是最短時間路線。

use std::cmp::Ordering;
use std::collections::BinaryHeap;

use crate::error::RouteError;
use crate::geo;
use crate::graph::{Graph, Snap};
use crate::maneuver::{build_route, PathSeg, Route, RouteSource};
use crate::profile::WALK_SPEED_MPS;
use nextak_model::TravelMode;

/// 起終點離道路的最大吸附距離（公尺）。
pub const DEFAULT_SNAP_M: f64 = 1_000.0;

#[derive(Clone, Copy, PartialEq)]
struct Item {
    f: f64,
    node: u32,
}

impl Eq for Item {}

impl Ord for Item {
    fn cmp(&self, other: &Self) -> Ordering {
        other
            .f
            .partial_cmp(&self.f)
            .unwrap_or(Ordering::Equal)
            .then_with(|| other.node.cmp(&self.node))
    }
}

impl PartialOrd for Item {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

const NONE: u32 = u32::MAX;
const SEED: u32 = u32::MAX - 1;

/// 路線終點的接法。
#[derive(Clone, Copy)]
enum Finish {
    /// 起終點在同一段道路上，直接沿道路走。
    Direct,
    /// 從節點 `node` 沿 `edge` 走到終點吸附點，`frac` 為該邊比例。
    Via { node: u32, edge: u32, frac: f64 },
}

/// 從 `from` 到 `to` 算出路線。
pub fn route(
    g: &Graph,
    from: (f64, f64),
    to: (f64, f64),
    mode: TravelMode,
    snap_max_m: f64,
) -> Result<Route, RouteError> {
    let s = g
        .snap(from, mode, snap_max_m)
        .ok_or(RouteError::NoRoadNear)?;
    let d = g.snap(to, mode, snap_max_m).ok_or(RouteError::NoRoadNear)?;
    let n = g.node_count();
    let vmax = match mode {
        TravelMode::Drive => f64::from(g.max_car_kmh().max(5)) / 3.6,
        TravelMode::Walk => WALK_SPEED_MPS,
    };
    let goal = d.point;
    let h = |node: u32| geo::distance_m(g.coord(node), goal) / vmax;

    let mut dist = vec![f64::INFINITY; n];
    let mut prev = vec![NONE; n];
    let mut heap = BinaryHeap::new();

    // 起點吸附在 u→v（u < v）上，比例 t。
    let (u, e) = (g.edge_from(s.edge), g.edges[s.edge as usize]);
    let v = e.to;
    let rev_s = g.find_edge(v, u);
    let mut seed = |node: u32, cost: f64, dist: &mut Vec<f64>, prev: &mut Vec<u32>| {
        if cost < dist[node as usize] {
            dist[node as usize] = cost;
            prev[node as usize] = SEED;
            heap.push(Item {
                f: cost + h(node),
                node,
            });
        }
    };
    if e.allows(mode) {
        seed(v, (1.0 - s.t) * e.cost_s(mode), &mut dist, &mut prev);
    }
    if let Some(r) = rev_s {
        let re = g.edges[r as usize];
        if re.allows(mode) {
            seed(u, s.t * re.cost_s(mode), &mut dist, &mut prev);
        }
    }

    // 終點吸附在 a→b（a < b）上，比例 dt。
    let (a, fe) = (g.edge_from(d.edge), g.edges[d.edge as usize]);
    let b = fe.to;
    let rev_d = g.find_edge(b, a);

    let mut best = f64::INFINITY;
    let mut finish: Option<Finish> = None;
    if s.edge == d.edge {
        if s.t <= d.t && e.allows(mode) {
            best = (d.t - s.t) * e.cost_s(mode);
            finish = Some(Finish::Direct);
        } else if let Some(r) = rev_s.filter(|&r| g.edges[r as usize].allows(mode)) {
            if s.t >= d.t {
                best = (s.t - d.t) * g.edges[r as usize].cost_s(mode);
                finish = Some(Finish::Direct);
            }
        }
    }

    while let Some(Item { f, node }) = heap.pop() {
        if f >= best {
            break;
        }
        let gd = dist[node as usize];
        if f > gd + h(node) + 1e-9 {
            continue;
        }
        if node == a && fe.allows(mode) {
            let c = gd + d.t * fe.cost_s(mode);
            if c < best {
                best = c;
                finish = Some(Finish::Via {
                    node: a,
                    edge: d.edge,
                    frac: d.t,
                });
            }
        }
        if node == b {
            if let Some(r) = rev_d.filter(|&r| g.edges[r as usize].allows(mode)) {
                let c = gd + (1.0 - d.t) * g.edges[r as usize].cost_s(mode);
                if c < best {
                    best = c;
                    finish = Some(Finish::Via {
                        node: b,
                        edge: r,
                        frac: 1.0 - d.t,
                    });
                }
            }
        }
        for ei in g.out_edges(node) {
            let ed = g.edges[ei as usize];
            if !ed.allows(mode) {
                continue;
            }
            let nd = gd + ed.cost_s(mode);
            if nd < dist[ed.to as usize] {
                dist[ed.to as usize] = nd;
                prev[ed.to as usize] = ei;
                heap.push(Item {
                    f: nd + h(ed.to),
                    node: ed.to,
                });
            }
        }
    }

    let finish = finish.ok_or(RouteError::NotFound)?;
    let segs = match finish {
        Finish::Direct => vec![partial_seg(g, &s, s.point, d.point, mode, 2)],
        Finish::Via { node, edge, frac } => {
            let mut edges = Vec::new();
            let mut cur = node;
            while prev[cur as usize] != SEED {
                let ei = prev[cur as usize];
                if ei == NONE {
                    return Err(RouteError::NotFound);
                }
                edges.push(ei);
                cur = g.edge_from(ei);
            }
            edges.reverse();
            let start_node = cur;
            let mut segs = Vec::with_capacity(edges.len() + 2);
            segs.push(partial_seg(
                g,
                &s,
                s.point,
                g.coord(start_node),
                mode,
                g.degree(start_node),
            ));
            for ei in edges {
                let ed = g.edges[ei as usize];
                segs.push(PathSeg {
                    from: g.coord(g.edge_from(ei)),
                    to: g.coord(ed.to),
                    name: g.name(ed.name).map(str::to_string),
                    class: ed.road_class(),
                    roundabout: ed.roundabout(),
                    length_m: f64::from(ed.length_m),
                    time_s: ed.cost_s(mode),
                    end_degree: g.degree(ed.to),
                });
            }
            let fe2 = g.edges[edge as usize];
            let len = f64::from(fe2.length_m) * frac;
            segs.push(PathSeg {
                from: g.coord(node),
                to: d.point,
                name: g.name(fe2.name).map(str::to_string),
                class: fe2.road_class(),
                roundabout: fe2.roundabout(),
                length_m: len,
                time_s: fe2.cost_s(mode) * frac,
                end_degree: 2,
            });
            segs
        }
    };
    // 去掉長度幾乎為 0 的段（吸附點剛好在節點上）。
    let mut segs: Vec<PathSeg> = segs.into_iter().filter(|s| s.length_m > 0.05).collect();
    if segs.is_empty() {
        // 起終點幾乎重合。
        segs.push(partial_seg(g, &s, s.point, d.point, mode, 2));
    }
    Ok(build_route(mode, RouteSource::Offline, &segs))
}

fn partial_seg(
    g: &Graph,
    s: &Snap,
    from: (f64, f64),
    to: (f64, f64),
    mode: TravelMode,
    end_degree: usize,
) -> PathSeg {
    let e = g.edges[s.edge as usize];
    let len = geo::distance_m(from, to);
    let speed = match mode {
        TravelMode::Drive => f64::from(e.car_kmh.max(5)) / 3.6,
        TravelMode::Walk => WALK_SPEED_MPS,
    };
    PathSeg {
        from,
        to,
        name: g.name(e.name).map(str::to_string),
        class: e.road_class(),
        roundabout: e.roundabout(),
        length_m: len,
        time_s: len / speed,
        end_degree,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::graph::tests::{attrs, grid_graph};
    use crate::graph::{Bounds, GraphBuilder, NO_NAME};
    use crate::maneuver::ManeuverKind;
    use crate::profile::RoadClass;

    #[test]
    fn grid_route_has_expected_length_and_one_turn() {
        let g = grid_graph(6);
        // 從 (row 0, col 0) 附近到 (row 4, col 3) 附近。
        let r = route(
            &g,
            (25.0, 121.0),
            (25.004, 121.003),
            TravelMode::Drive,
            200.0,
        )
        .unwrap();
        // 曼哈頓距離 4 + 3 格，約 111 m × 7（經度方向乘 cos 25°）。
        let expect = 4.0 * 111.2 + 3.0 * 111.2 * 25f64.to_radians().cos();
        assert!((r.distance_m() - expect).abs() < 5.0, "{}", r.distance_m());
        assert_eq!(r.maneuvers.first().unwrap().kind, ManeuverKind::Depart);
        assert_eq!(r.maneuvers.last().unwrap().kind, ManeuverKind::Arrive);
        let turns = r
            .maneuvers
            .iter()
            .filter(|m| m.kind == ManeuverKind::Turn)
            .count();
        // 格狀道路最短時間路線有多種等價走法；至少一次轉彎、最多數次。
        assert!(turns >= 1, "{:?}", r.maneuvers);
        assert!(r.duration_s() > 0.0);
    }

    #[test]
    fn same_segment_direct() {
        let g = grid_graph(3);
        let r = route(
            &g,
            (25.0, 121.0002),
            (25.0, 121.0008),
            TravelMode::Walk,
            100.0,
        )
        .unwrap();
        assert!((r.distance_m() - 60.5).abs() < 1.0, "{}", r.distance_m());
        assert_eq!(r.points.len(), 2);
    }

    /// 單行道：開車必須繞路，步行可以逆向直走。
    #[test]
    fn oneway_respected_for_drive_only() {
        let bounds = Bounds {
            west: 120.9,
            south: 24.9,
            east: 121.1,
            north: 25.1,
        };
        let mut b = GraphBuilder::new(bounds);
        // a —(單行 a→b)— b ；繞路 a — c — d — b
        let a = b.add_node(25.0, 121.0);
        let bb = b.add_node(25.0, 121.002);
        let c = b.add_node(25.002, 121.0);
        let d = b.add_node(25.002, 121.002);
        b.add_segment(a, bb, NO_NAME, attrs(RoadClass::Residential, 30, true));
        for (x, y) in [(a, c), (c, d), (d, bb)] {
            b.add_segment(x, y, NO_NAME, attrs(RoadClass::Residential, 30, false));
        }
        let g = b.build(1).unwrap();
        let from = (25.0, 121.0019);
        let to = (25.0, 121.0001);
        let walk = route(&g, from, to, TravelMode::Walk, 50.0).unwrap();
        assert!(walk.distance_m() < 200.0);
        let drive = route(&g, from, to, TravelMode::Drive, 50.0).unwrap();
        assert!(drive.distance_m() > 600.0, "{}", drive.distance_m());
    }

    #[test]
    fn errors() {
        let g = grid_graph(3);
        assert!(matches!(
            route(&g, (26.0, 121.0), (25.0, 121.0), TravelMode::Drive, 100.0),
            Err(RouteError::NoRoadNear)
        ));
        let bounds = Bounds {
            west: 0.0,
            south: 0.0,
            east: 1.0,
            north: 1.0,
        };
        let mut b = GraphBuilder::new(bounds);
        let p = b.add_node(0.1, 0.1);
        let q = b.add_node(0.1, 0.101);
        let x = b.add_node(0.2, 0.1);
        let y = b.add_node(0.2, 0.101);
        b.add_segment(p, q, NO_NAME, attrs(RoadClass::Residential, 30, false));
        b.add_segment(x, y, NO_NAME, attrs(RoadClass::Residential, 30, false));
        let g = b.build(1).unwrap();
        assert!(matches!(
            route(&g, (0.1, 0.1005), (0.2, 0.1005), TravelMode::Drive, 100.0),
            Err(RouteError::NotFound)
        ));
    }
}
