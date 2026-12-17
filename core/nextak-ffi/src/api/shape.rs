//! 地圖圖形（ROADMAP 1.14）：DTO 與幾何輔助函式。

use nextak_model::shape::{self, MapShape, ShapeKind};

use crate::api::route::GeoPointDto;

/// 圖形種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ShapeKindDto {
    Polyline,
    Polygon,
    Rectangle,
    Circle,
}

impl From<ShapeKindDto> for ShapeKind {
    fn from(k: ShapeKindDto) -> Self {
        match k {
            ShapeKindDto::Polyline => ShapeKind::Polyline,
            ShapeKindDto::Polygon => ShapeKind::Polygon,
            ShapeKindDto::Rectangle => ShapeKind::Rectangle,
            ShapeKindDto::Circle => ShapeKind::Circle,
        }
    }
}

impl From<ShapeKind> for ShapeKindDto {
    fn from(k: ShapeKind) -> Self {
        match k {
            ShapeKind::Polyline => ShapeKindDto::Polyline,
            ShapeKind::Polygon => ShapeKindDto::Polygon,
            ShapeKind::Rectangle => ShapeKindDto::Rectangle,
            ShapeKind::Circle => ShapeKindDto::Circle,
        }
    }
}

/// 地圖圖形。顏色為 ARGB（`0xAARRGGBB`）。
#[derive(Debug, Clone, PartialEq)]
pub struct MapShapeDto {
    pub uid: String,
    pub name: String,
    pub kind: ShapeKindDto,
    /// 頂點；圓形只有圓心。
    pub points: Vec<GeoPointDto>,
    pub radius_m: f64,
    pub stroke_argb: u32,
    pub stroke_weight: f64,
    pub fill_argb: Option<u32>,
    pub remarks: String,
    pub creator_uid: String,
    pub creator_callsign: String,
    pub timestamp_ms: i64,
    pub stale_ms: i64,
}

impl From<MapShapeDto> for MapShape {
    fn from(d: MapShapeDto) -> Self {
        MapShape {
            uid: d.uid,
            name: d.name,
            kind: d.kind.into(),
            points: d.points.iter().map(|p| (p.lat, p.lon)).collect(),
            radius_m: d.radius_m,
            stroke_argb: d.stroke_argb,
            stroke_weight: d.stroke_weight,
            fill_argb: d.fill_argb,
            remarks: d.remarks,
            creator_uid: d.creator_uid,
            creator_callsign: d.creator_callsign,
            timestamp_ms: d.timestamp_ms,
            stale_ms: d.stale_ms,
        }
    }
}

impl From<MapShape> for MapShapeDto {
    fn from(s: MapShape) -> Self {
        MapShapeDto {
            uid: s.uid,
            name: s.name,
            kind: s.kind.into(),
            points: s
                .points
                .iter()
                .map(|&(lat, lon)| GeoPointDto { lat, lon })
                .collect(),
            radius_m: s.radius_m,
            stroke_argb: s.stroke_argb,
            stroke_weight: s.stroke_weight,
            fill_argb: s.fill_argb,
            remarks: s.remarks,
            creator_uid: s.creator_uid,
            creator_callsign: s.creator_callsign,
            timestamp_ms: s.timestamp_ms,
            stale_ms: s.stale_ms,
        }
    }
}

fn pts(v: Vec<(f64, f64)>) -> Vec<GeoPointDto> {
    v.into_iter()
        .map(|(lat, lon)| GeoPointDto { lat, lon })
        .collect()
}

/// 圖形是否有效（點數、座標、半徑）。
#[flutter_rust_bridge::frb(sync)]
pub fn shape_is_valid(shape: MapShapeDto) -> bool {
    MapShape::from(shape).is_valid()
}

/// 地圖畫線用的外框（封閉圖形回到第一點；圓形為 `segments` 段的近似圓）。
#[flutter_rust_bridge::frb(sync)]
pub fn shape_outline(shape: MapShapeDto, segments: u32) -> Vec<GeoPointDto> {
    pts(MapShape::from(shape).outline(segments as usize))
}

/// 以兩個對角建立與經緯線平行的矩形四角。
#[flutter_rust_bridge::frb(sync)]
pub fn shape_rectangle(a: GeoPointDto, b: GeoPointDto) -> Vec<GeoPointDto> {
    pts(shape::rectangle_from_corners(
        (a.lat, a.lon),
        (b.lat, b.lon),
    ))
}

/// 兩點的大圓距離（公尺）。
#[flutter_rust_bridge::frb(sync)]
pub fn shape_distance_m(a: GeoPointDto, b: GeoPointDto) -> f64 {
    shape::distance_m((a.lat, a.lon), (b.lat, b.lon))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dto_roundtrip_and_helpers() {
        let d = MapShapeDto {
            uid: "S".into(),
            name: "AO".into(),
            kind: ShapeKindDto::Circle,
            points: vec![GeoPointDto {
                lat: 23.0,
                lon: 121.0,
            }],
            radius_m: 100.0,
            stroke_argb: shape::DEFAULT_STROKE_ARGB,
            stroke_weight: 3.0,
            fill_argb: None,
            remarks: String::new(),
            creator_uid: String::new(),
            creator_callsign: String::new(),
            timestamp_ms: 0,
            stale_ms: 1,
        };
        assert!(shape_is_valid(d.clone()));
        assert_eq!(MapShapeDto::from(MapShape::from(d.clone())), d);
        assert_eq!(shape_outline(d, 24).len(), 25);
        let r = shape_rectangle(
            GeoPointDto { lat: 1.0, lon: 2.0 },
            GeoPointDto { lat: 0.0, lon: 3.0 },
        );
        assert_eq!(r.len(), 4);
    }
}
