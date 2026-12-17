//! 座標格式（ROADMAP 1.9）：顯示與解析經緯度、UTM、MGRS、TWD97。

use nextak_model::coords::{self, LatLonStyle};

use super::route::GeoPointDto;

/// 座標顯示格式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CoordFormatDto {
    /// 25.033964, 121.564468
    Degrees,
    /// 25°02.0378'N 121°33.8681'E
    DegreesMinutes,
    /// 25°02'02.27"N 121°33'52.08"E
    DegreesMinutesSeconds,
    /// 51R UH 55170 69476
    Mgrs,
    /// 51R 355170E 2769476N
    Utm,
    /// TWD97 306962 2769658（二度分帶，中央經線 121°E）
    Twd97,
}

/// 依格式顯示座標；該格式不涵蓋這個位置（例如兩極的 MGRS、台灣以外的 TWD97）時回傳 None。
#[flutter_rust_bridge::frb(sync)]
pub fn coord_format(lat: f64, lon: f64, format: CoordFormatDto) -> Option<String> {
    let style = match format {
        CoordFormatDto::Degrees => LatLonStyle::Degrees,
        CoordFormatDto::DegreesMinutes => LatLonStyle::DegreesMinutes,
        CoordFormatDto::DegreesMinutesSeconds => LatLonStyle::DegreesMinutesSeconds,
        CoordFormatDto::Mgrs => return coords::to_mgrs(lat, lon).ok(),
        CoordFormatDto::Utm => {
            return coords::to_utm(lat, lon)
                .ok()
                .map(|u| coords::format_utm(&u))
        }
        CoordFormatDto::Twd97 => {
            return coords::to_twd97(lat, lon)
                .ok()
                .map(|(x, y)| format!("TWD97 {:.0} {:.0}", x.floor(), y.floor()));
        }
    };
    if !(lat.abs() <= 90.0 && lon.abs() <= 180.0) {
        return None;
    }
    Some(coords::format_lat_lon(lat, lon, style))
}

/// 解析使用者輸入的座標（自動判斷格式）；無法解析時回傳 None。
#[flutter_rust_bridge::frb(sync)]
pub fn coord_parse(text: String) -> Option<GeoPointDto> {
    coords::parse_coordinate(&text)
        .ok()
        .map(|(lat, lon)| GeoPointDto { lat, lon })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn formats_and_parses() {
        let (lat, lon) = (25.033964, 121.564468);
        assert_eq!(
            coord_format(lat, lon, CoordFormatDto::Mgrs).as_deref(),
            Some("51R UH 55170 69476")
        );
        assert_eq!(
            coord_format(lat, lon, CoordFormatDto::Twd97).as_deref(),
            Some("TWD97 306962 2769658")
        );
        assert_eq!(coord_format(35.0, 139.0, CoordFormatDto::Twd97), None);
        assert_eq!(coord_format(89.0, 0.0, CoordFormatDto::Utm), None);
        for f in [
            CoordFormatDto::Degrees,
            CoordFormatDto::DegreesMinutes,
            CoordFormatDto::DegreesMinutesSeconds,
            CoordFormatDto::Mgrs,
            CoordFormatDto::Utm,
            CoordFormatDto::Twd97,
        ] {
            let text = coord_format(lat, lon, f).unwrap();
            let p = coord_parse(text.clone()).unwrap_or_else(|| panic!("{text}"));
            assert!(
                (p.lat - lat).abs() < 2e-5 && (p.lon - lon).abs() < 2e-5,
                "{text}"
            );
        }
        assert!(coord_parse("abc".into()).is_none());
    }
}
