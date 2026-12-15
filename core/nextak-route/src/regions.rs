//! 從 PBF 下載站的區域索引（GeoJSON：每個區域有 `id`、`name`、`urls.pbf` 與邊界多邊形）
//! 挑出完整涵蓋指定範圍的區域，面積小的優先（檔案較小、下載較快）。

use serde_json::Value;

use crate::error::RouteError;
use crate::graph::Bounds;

/// 一個可下載的區域。
#[derive(Debug, Clone, PartialEq)]
pub struct Region {
    pub id: String,
    pub name: String,
    pub pbf_url: String,
    /// 區域外框面積（平方度），排序用。
    pub area: f64,
}

fn ring_contains(ring: &[(f64, f64)], lon: f64, lat: f64) -> bool {
    let mut inside = false;
    let n = ring.len();
    if n < 3 {
        return false;
    }
    let mut j = n - 1;
    for i in 0..n {
        let (xi, yi) = ring[i];
        let (xj, yj) = ring[j];
        if (yi > lat) != (yj > lat) && lon < (xj - xi) * (lat - yi) / (yj - yi) + xi {
            inside = !inside;
        }
        j = i;
    }
    inside
}

fn parse_ring(v: &Value) -> Vec<(f64, f64)> {
    v.as_array()
        .map(|a| {
            a.iter()
                .filter_map(|p| {
                    let p = p.as_array()?;
                    Some((p.first()?.as_f64()?, p.get(1)?.as_f64()?))
                })
                .collect()
        })
        .unwrap_or_default()
}

/// 每個多邊形的外環（忽略內環）。
fn outer_rings(geom: &Value) -> Vec<Vec<(f64, f64)>> {
    let coords = geom.get("coordinates");
    match geom.get("type").and_then(Value::as_str) {
        Some("Polygon") => coords
            .and_then(Value::as_array)
            .and_then(|p| p.first())
            .map(|r| vec![parse_ring(r)])
            .unwrap_or_default(),
        Some("MultiPolygon") => coords
            .and_then(Value::as_array)
            .map(|ps| {
                ps.iter()
                    .filter_map(|p| p.as_array()?.first().map(parse_ring))
                    .collect()
            })
            .unwrap_or_default(),
        _ => Vec::new(),
    }
}

/// 找出完整涵蓋 `b` 的區域（範圍四角與中心都在同一個多邊形內），面積小的在前。
pub fn regions_covering(index_json: &str, b: &Bounds) -> Result<Vec<Region>, RouteError> {
    let v: Value = serde_json::from_str(index_json)
        .map_err(|e| RouteError::RegionIndexInvalid(e.to_string()))?;
    let features = v
        .get("features")
        .and_then(Value::as_array)
        .ok_or_else(|| RouteError::RegionIndexInvalid("no features".into()))?;
    let probes = [
        (b.west, b.south),
        (b.west, b.north),
        (b.east, b.south),
        (b.east, b.north),
        ((b.west + b.east) / 2.0, (b.south + b.north) / 2.0),
    ];
    let mut out = Vec::new();
    for f in features {
        let props = f.get("properties");
        let id = props.and_then(|p| p.get("id")).and_then(Value::as_str);
        let name = props.and_then(|p| p.get("name")).and_then(Value::as_str);
        let url = props
            .and_then(|p| p.pointer("/urls/pbf"))
            .and_then(Value::as_str);
        let (Some(id), Some(name), Some(url), Some(geom)) = (id, name, url, f.get("geometry"))
        else {
            continue;
        };
        if !url.starts_with("https://") {
            continue;
        }
        let rings = outer_rings(geom);
        let covered = rings
            .iter()
            .any(|r| probes.iter().all(|&(x, y)| ring_contains(r, x, y)));
        if !covered {
            continue;
        }
        let (mut w, mut s, mut e, mut n) = (f64::MAX, f64::MAX, f64::MIN, f64::MIN);
        for r in &rings {
            for &(x, y) in r {
                w = w.min(x);
                e = e.max(x);
                s = s.min(y);
                n = n.max(y);
            }
        }
        out.push(Region {
            id: id.to_string(),
            name: name.to_string(),
            pbf_url: url.to_string(),
            area: (e - w) * (n - s),
        });
    }
    out.sort_by(|a, b| {
        a.area
            .partial_cmp(&b.area)
            .unwrap_or(std::cmp::Ordering::Equal)
    });
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    const INDEX: &str = r#"{"type":"FeatureCollection","features":[
      {"type":"Feature","properties":{"id":"asia","name":"Asia","urls":{"pbf":"https://example.com/asia.osm.pbf"}},
       "geometry":{"type":"Polygon","coordinates":[[[60,-10],[180,-10],[180,80],[60,80],[60,-10]]]}},
      {"type":"Feature","properties":{"id":"taiwan","name":"Taiwan","urls":{"pbf":"https://example.com/taiwan.osm.pbf"}},
       "geometry":{"type":"MultiPolygon","coordinates":[[[[119,21],[123,21],[123,26],[119,26],[119,21]]],[[[118,24],[118.5,24],[118.5,24.5],[118,24.5],[118,24]]]]}},
      {"type":"Feature","properties":{"id":"bad","name":"Bad","urls":{"pbf":"http://example.com/x.pbf"}},
       "geometry":{"type":"Polygon","coordinates":[[[0,0],[180,0],[180,80],[0,80],[0,0]]]}}
    ]}"#;

    #[test]
    fn picks_smallest_covering_region() {
        let b = Bounds {
            west: 121.4,
            south: 24.9,
            east: 121.6,
            north: 25.1,
        };
        let r = regions_covering(INDEX, &b).unwrap();
        let ids: Vec<_> = r.iter().map(|r| r.id.as_str()).collect();
        assert_eq!(ids, vec!["taiwan", "asia"]);
        // 跨出台灣多邊形的範圍只剩亞洲。
        let wide = Bounds {
            west: 122.5,
            south: 25.5,
            east: 123.5,
            north: 26.5,
        };
        let r = regions_covering(INDEX, &wide).unwrap();
        assert_eq!(r.len(), 1);
        assert!(regions_covering("{}", &b).is_err());
    }
}
