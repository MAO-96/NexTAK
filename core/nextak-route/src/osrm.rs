//! 解析線上路線服務的回應（OSRM 相容 HTTP API，`/route/v1/...?steps=true&geometries=geojson&overview=false`）。
//!
//! HTTP 請求由 App 發出（App 負責 User-Agent、頻率限制與服務條款要求的來源標示），
//! 這裡只把 JSON 轉成 NexTAK 的 [`Route`]。

use serde_json::Value;

use crate::error::RouteError;
use crate::geo;
use crate::maneuver::{Maneuver, ManeuverKind, Modifier, Route, RouteSource};
use nextak_model::TravelMode;

/// 組出 OSRM 路線請求的路徑與參數（不含伺服器網址）。
pub fn request_path(from: (f64, f64), to: (f64, f64)) -> String {
    format!(
        "route/v1/driving/{:.6},{:.6};{:.6},{:.6}?overview=false&steps=true&geometries=geojson",
        from.1, from.0, to.1, to.0
    )
}

fn modifier(v: Option<&str>) -> Modifier {
    match v {
        Some("uturn") => Modifier::UTurn,
        Some("sharp right") => Modifier::SharpRight,
        Some("right") => Modifier::Right,
        Some("slight right") => Modifier::SlightRight,
        Some("straight") => Modifier::Straight,
        Some("slight left") => Modifier::SlightLeft,
        Some("left") => Modifier::Left,
        Some("sharp left") => Modifier::SharpLeft,
        _ => Modifier::None,
    }
}

fn bad(msg: &str) -> RouteError {
    RouteError::OnlineInvalid(msg.to_string())
}

/// 解析 OSRM 回應。
pub fn parse_response(json: &str, mode: TravelMode) -> Result<Route, RouteError> {
    let v: Value = serde_json::from_str(json).map_err(|e| bad(&e.to_string()))?;
    let code = v.get("code").and_then(Value::as_str).unwrap_or("");
    if code != "Ok" {
        return Err(RouteError::OnlineStatus(code.to_string()));
    }
    let route = v
        .get("routes")
        .and_then(Value::as_array)
        .and_then(|r| r.first())
        .ok_or_else(|| bad("no routes"))?;
    let legs = route
        .get("legs")
        .and_then(Value::as_array)
        .ok_or_else(|| bad("no legs"))?;

    let mut points: Vec<(f64, f64)> = Vec::new();
    let mut cum_dist: Vec<f64> = Vec::new();
    let mut cum_time: Vec<f64> = Vec::new();
    let mut maneuvers = Vec::new();
    let (mut dist, mut time) = (0.0f64, 0.0f64);

    for leg in legs {
        let steps = leg
            .get("steps")
            .and_then(Value::as_array)
            .ok_or_else(|| bad("no steps"))?;
        for step in steps {
            let coords: Vec<(f64, f64)> = step
                .pointer("/geometry/coordinates")
                .and_then(Value::as_array)
                .ok_or_else(|| bad("step geometry"))?
                .iter()
                .filter_map(|c| {
                    let a = c.as_array()?;
                    Some((a.get(1)?.as_f64()?, a.first()?.as_f64()?))
                })
                .collect();
            if coords.is_empty() {
                continue;
            }
            let step_dist = step.get("distance").and_then(Value::as_f64).unwrap_or(0.0);
            let step_time = step.get("duration").and_then(Value::as_f64).unwrap_or(0.0);
            let man = step.get("maneuver").ok_or_else(|| bad("maneuver"))?;
            let ty = man.get("type").and_then(Value::as_str).unwrap_or("");
            let m = modifier(man.get("modifier").and_then(Value::as_str));
            let name = step
                .get("name")
                .and_then(Value::as_str)
                .filter(|s| !s.is_empty())
                .or_else(|| {
                    step.get("ref")
                        .and_then(Value::as_str)
                        .filter(|s| !s.is_empty())
                })
                .map(str::to_string);

            // 這一段的起點：與上一段終點重複時不再加入。
            let start_index = if points.last() == Some(&coords[0]) {
                points.len() - 1
            } else {
                if points.is_empty() {
                    cum_dist.push(dist);
                    cum_time.push(time);
                } else {
                    let d = geo::distance_m(*points.last().unwrap(), coords[0]);
                    dist += d;
                    cum_dist.push(dist);
                    cum_time.push(time);
                }
                points.push(coords[0]);
                points.len() - 1
            };

            let kind = match ty {
                "depart" => (maneuvers.is_empty()).then_some(ManeuverKind::Depart),
                "arrive" => None, // 最後統一加入抵達。
                "turn" | "end of road" => Some(if m == Modifier::Straight {
                    ManeuverKind::Continue
                } else {
                    ManeuverKind::Turn
                }),
                "new name" | "continue" => Some(match m {
                    Modifier::Straight | Modifier::None => ManeuverKind::Continue,
                    _ => ManeuverKind::Turn,
                }),
                "merge" => Some(ManeuverKind::Merge),
                "on ramp" => Some(ManeuverKind::RampOn),
                "off ramp" => Some(ManeuverKind::RampOff),
                "fork" => Some(ManeuverKind::Fork),
                "roundabout" | "rotary" | "roundabout turn" => Some(ManeuverKind::Roundabout),
                _ => None,
            };
            if let Some(kind) = kind {
                let exit = (kind == ManeuverKind::Roundabout)
                    .then(|| man.get("exit").and_then(Value::as_u64).map(|e| e as u32))
                    .flatten();
                maneuvers.push(Maneuver {
                    kind,
                    modifier: if kind == ManeuverKind::Depart {
                        Modifier::None
                    } else {
                        m
                    },
                    road: name,
                    exit,
                    point_index: start_index,
                    distance_m: cum_dist[start_index],
                });
            }

            // 段內距離依服務回報的距離等比例分配，時間依距離比例分配。
            let geo_len: f64 = coords.windows(2).map(|w| geo::distance_m(w[0], w[1])).sum();
            let scale = if geo_len > 0.0 {
                step_dist / geo_len
            } else {
                0.0
            };
            let (d0, t0) = (dist, time);
            let mut acc = 0.0;
            for w in coords.windows(2) {
                acc += geo::distance_m(w[0], w[1]);
                points.push(w[1]);
                let dd = acc * scale;
                cum_dist.push(d0 + dd);
                cum_time.push(
                    t0 + if step_dist > 0.0 {
                        step_time * dd / step_dist
                    } else {
                        0.0
                    },
                );
            }
            dist = d0 + step_dist.max(acc * scale);
            time = t0 + step_time;
            if let Some(last) = cum_time.last_mut() {
                *last = time;
            }
            if let Some(last) = cum_dist.last_mut() {
                *last = dist;
            }
        }
    }
    if points.len() < 2 {
        return Err(bad("empty geometry"));
    }
    let last = points.len() - 1;
    maneuvers.push(Maneuver {
        kind: ManeuverKind::Arrive,
        modifier: Modifier::None,
        road: None,
        exit: None,
        point_index: last,
        distance_m: cum_dist[last],
    });
    Ok(Route {
        mode,
        source: RouteSource::Online,
        points,
        cum_dist_m: cum_dist,
        cum_time_s: cum_time,
        maneuvers,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    const SAMPLE: &str = r#"{"code":"Ok","routes":[{"distance":300,"duration":40,"legs":[{"steps":[
      {"distance":200,"duration":20,"name":"North Rd","geometry":{"type":"LineString","coordinates":[[121.0,25.0],[121.0,25.001],[121.0,25.0018]]},"maneuver":{"type":"depart","location":[121.0,25.0],"bearing_after":0}},
      {"distance":100,"duration":20,"name":"East Rd","geometry":{"type":"LineString","coordinates":[[121.0,25.0018],[121.001,25.0018]]},"maneuver":{"type":"turn","modifier":"right","location":[121.0,25.0018]}},
      {"distance":0,"duration":0,"name":"East Rd","geometry":{"type":"LineString","coordinates":[[121.001,25.0018],[121.001,25.0018]]},"maneuver":{"type":"arrive","location":[121.001,25.0018]}}
    ]}]}]}"#;

    #[test]
    fn parses_steps_into_route() {
        let r = parse_response(SAMPLE, TravelMode::Drive).unwrap();
        assert_eq!(r.source, RouteSource::Online);
        assert_eq!(r.points.len(), 5);
        assert!((r.distance_m() - 300.0).abs() < 1e-6);
        assert!((r.duration_s() - 40.0).abs() < 1e-6);
        let k: Vec<_> = r.maneuvers.iter().map(|m| (m.kind, m.modifier)).collect();
        assert_eq!(
            k,
            vec![
                (ManeuverKind::Depart, Modifier::None),
                (ManeuverKind::Turn, Modifier::Right),
                (ManeuverKind::Arrive, Modifier::None)
            ]
        );
        assert_eq!(r.maneuvers[1].road.as_deref(), Some("East Rd"));
        assert!((r.maneuvers[1].distance_m - 200.0).abs() < 1e-6);
        assert!(r.cum_dist_m.windows(2).all(|w| w[0] <= w[1]));
    }

    #[test]
    fn errors() {
        assert!(matches!(
            parse_response(r#"{"code":"NoRoute","message":"x"}"#, TravelMode::Walk),
            Err(RouteError::OnlineStatus(c)) if c == "NoRoute"
        ));
        assert!(matches!(
            parse_response("not json", TravelMode::Walk),
            Err(RouteError::OnlineInvalid(_))
        ));
        assert_eq!(
            request_path((25.0, 121.5), (25.1, 121.6)),
            "route/v1/driving/121.500000,25.000000;121.600000,25.100000?overview=false&steps=true&geometries=geojson"
        );
    }
}
