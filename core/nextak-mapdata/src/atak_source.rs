//! ATAK／MOBAC 地圖來源 XML。
//!
//! 依公開的 MOBAC／ATAK 自訂地圖來源 XML 格式自行實作（必填欄位、`{$serverpart}` 輪替、
//! `invertYCoordinate`、`additionalparameters` 拼寫、URL 二次 HTML 反跳脫、WMS 參數）。
//!
//! 支援：
//! - `customMapSource`（XYZ／TMS、WMTS 樣板、Bing QuadKey），座標系 EPSG:3857。
//! - `customWmsMapSource`，座標系 EPSG:3857（以 MapLibre `{bbox-epsg-3857}` 產生 BBOX）。
//!
//! 不支援（回傳錯誤碼，App 顯示原因）：EPSG:4326 方格（MapLibre 只有 Web Mercator 方格）、
//! `customMultiLayerMapSource`。

use quick_xml::events::Event;
use quick_xml::Reader;

use crate::{Bounds, MapDataError, TileFormat, TileSource};

/// 解析 ATAK 地圖來源 XML。
pub fn parse(xml: &str) -> Result<TileSource, MapDataError> {
    let mut reader = Reader::from_str(xml);
    reader.config_mut().trim_text(true);

    let mut root: Option<String> = None;
    let mut stack: Vec<String> = Vec::new();
    let mut f = Fields::default();

    loop {
        match reader.read_event() {
            Ok(Event::Start(e)) => {
                let name = String::from_utf8_lossy(e.local_name().as_ref()).into_owned();
                if root.is_none() {
                    root = Some(name.clone());
                }
                stack.push(name);
            }
            Ok(Event::Empty(e)) if root.is_none() => {
                root = Some(String::from_utf8_lossy(e.local_name().as_ref()).into_owned());
            }
            Ok(Event::End(_)) => {
                stack.pop();
            }
            Ok(Event::Text(t)) => {
                let text = t
                    .unescape()
                    .map_err(|e| MapDataError::InvalidXml(e.to_string()))?
                    .into_owned();
                if let Some(tag) = stack.last() {
                    // 只讀根節點的直接子元素，避免多層來源內的同名元素混入。
                    if stack.len() == 2 {
                        f.set(tag, text);
                    }
                }
            }
            Ok(Event::CData(t)) => {
                let text = String::from_utf8_lossy(&t.into_inner()).into_owned();
                if stack.len() == 2 {
                    if let Some(tag) = stack.last() {
                        f.set(tag, text);
                    }
                }
            }
            Ok(Event::Eof) => break,
            Ok(_) => {}
            Err(e) => return Err(MapDataError::InvalidXml(e.to_string())),
        }
    }

    match root.as_deref() {
        Some("customMapSource") => f.into_xyz(),
        Some("customWmsMapSource") => f.into_wms(),
        Some("customMultiLayerMapSource") => Err(MapDataError::UnsupportedSource(
            "customMultiLayerMapSource".into(),
        )),
        Some(_) | None => Err(MapDataError::NotMapSource),
    }
}

#[derive(Default)]
struct Fields {
    name: Option<String>,
    url: Option<String>,
    min_zoom: Option<String>,
    max_zoom: Option<String>,
    tile_type: Option<String>,
    server_parts: Option<String>,
    invert_y: Option<String>,
    background: Option<String>,
    crs: Option<String>,
    layers: Option<String>,
    styles: Option<String>,
    additional: Option<String>,
    version: Option<String>,
    north: Option<String>,
    south: Option<String>,
    east: Option<String>,
    west: Option<String>,
}

impl Fields {
    fn set(&mut self, tag: &str, v: String) {
        let slot = match tag {
            "name" => &mut self.name,
            "url" => &mut self.url,
            "minZoom" => &mut self.min_zoom,
            "maxZoom" => &mut self.max_zoom,
            "tileType" => &mut self.tile_type,
            "serverParts" => &mut self.server_parts,
            "invertYCoordinate" => &mut self.invert_y,
            "backgroundColor" => &mut self.background,
            "coordinatesystem" | "coordinateSystem" => &mut self.crs,
            "layers" => &mut self.layers,
            "styles" => &mut self.styles,
            // ATAK 同時接受正確拼法與常見的錯字 aditionalparameters。
            "additionalparameters" | "aditionalparameters" => &mut self.additional,
            "version" => &mut self.version,
            "north" => &mut self.north,
            "south" => &mut self.south,
            "east" => &mut self.east,
            "west" => &mut self.west,
            _ => return,
        };
        *slot = Some(v);
    }

    fn common(&self) -> Result<(String, String, u8, u8), MapDataError> {
        let name = non_empty(&self.name).ok_or(MapDataError::MissingElement("name"))?;
        let url = non_empty(&self.url).ok_or(MapDataError::MissingElement("url"))?;
        let max_zoom = self
            .max_zoom
            .as_deref()
            .ok_or(MapDataError::MissingElement("maxZoom"))?;
        let max_zoom = parse_zoom(max_zoom, "maxZoom")?;
        let min_zoom = match self.min_zoom.as_deref() {
            Some(z) => parse_zoom(z, "minZoom")?,
            None => 0,
        };
        if min_zoom > max_zoom {
            return Err(MapDataError::InvalidValue("minZoom"));
        }
        Ok((name, unescape_html(&url), min_zoom, max_zoom))
    }

    fn crs(&self, default: u32) -> Result<u32, MapDataError> {
        let Some(c) = self.crs.as_deref() else {
            return Ok(default);
        };
        let code = c
            .trim()
            .strip_prefix("EPSG:")
            .and_then(|n| n.parse::<u32>().ok())
            .ok_or(MapDataError::InvalidValue("coordinatesystem"))?;
        // 900913 是 3857 的舊代號。
        Ok(if code == 900913 { 3857 } else { code })
    }

    fn background(&self) -> Option<String> {
        let c = self.background.as_deref()?.trim();
        let hex = c.strip_prefix('#')?;
        let valid = hex.chars().all(|ch| ch.is_ascii_hexdigit());
        match hex.len() {
            6 if valid => Some(format!("#{}", hex.to_ascii_uppercase())),
            // ATAK 也見過 #AARRGGBB，去掉透明度。
            8 if valid => Some(format!("#{}", hex[2..].to_ascii_uppercase())),
            _ => None,
        }
    }

    fn into_xyz(self) -> Result<TileSource, MapDataError> {
        let (name, url, min_zoom, max_zoom) = self.common()?;
        let crs = self.crs(3857)?;
        if crs != 3857 {
            return Err(MapDataError::UnsupportedCrs(crs));
        }
        let template = url
            .replace("{$x}", "{x}")
            .replace("{$y}", "{y}")
            .replace("{$z}", "{z}")
            .replace("{$q}", "{quadkey}");
        let parts: Vec<String> = self
            .server_parts
            .as_deref()
            .map(|s| s.split_whitespace().map(str::to_owned).collect())
            .unwrap_or_default();
        let tile_urls = if template.contains("{$serverpart}") {
            if parts.is_empty() {
                return Err(MapDataError::MissingElement("serverParts"));
            }
            parts
                .iter()
                .map(|p| template.replace("{$serverpart}", p))
                .collect()
        } else {
            vec![template]
        };
        let has_tile_ref = tile_urls[0].contains("{quadkey}")
            || (tile_urls[0].contains("{x}")
                && tile_urls[0].contains("{y}")
                && tile_urls[0].contains("{z}"));
        if !has_tile_ref {
            return Err(MapDataError::InvalidValue("url"));
        }
        Ok(TileSource {
            name,
            tile_urls,
            tms: self.invert_y.as_deref().map(str::trim) == Some("true"),
            min_zoom,
            max_zoom,
            format: self
                .tile_type
                .as_deref()
                .map(TileFormat::parse)
                .unwrap_or(TileFormat::Png),
            background_color: self.background(),
            bounds: None,
            is_wms: false,
        })
    }

    fn into_wms(self) -> Result<TileSource, MapDataError> {
        let (name, url, min_zoom, max_zoom) = self.common()?;
        let layers = non_empty(&self.layers).ok_or(MapDataError::MissingElement("layers"))?;
        let tile_type =
            non_empty(&self.tile_type).ok_or(MapDataError::MissingElement("tileType"))?;
        let format = TileFormat::parse(&tile_type);
        let mime = match format {
            TileFormat::Png => "image/png",
            TileFormat::Jpeg => "image/jpeg",
            _ => return Err(MapDataError::InvalidValue("tileType")),
        };
        // ATAK 的 WMS 預設座標系是 4326；MapLibre 只能產生 3857 的 BBOX。
        let crs = self.crs(4326)?;
        if crs != 3857 {
            return Err(MapDataError::UnsupportedCrs(crs));
        }
        let version = non_empty(&self.version).unwrap_or_else(|| "1.1.1".into());
        let v13 = version.starts_with("1.3");
        let mut u = url;
        if !u.contains('?') {
            u.push('?');
        } else if !u.ends_with('?') && !u.ends_with('&') {
            u.push('&');
        }
        u.push_str(&format!(
            "service=WMS&request=GetMap&layers={layers}&{}=EPSG:3857&format={mime}&width=256&height=256&version={version}&styles={}",
            if v13 { "crs" } else { "srs" },
            self.styles.as_deref().unwrap_or("")
        ));
        if let Some(extra) = non_empty(&self.additional) {
            let extra = unescape_html(&extra);
            if !extra.starts_with('&') {
                u.push('&');
            }
            u.push_str(&extra);
        }
        u.push_str("&bbox={bbox-epsg-3857}");

        let num = |v: &Option<String>| v.as_deref().and_then(|s| s.trim().parse::<f64>().ok());
        let bounds = match (
            num(&self.west),
            num(&self.south),
            num(&self.east),
            num(&self.north),
        ) {
            (Some(west), Some(south), Some(east), Some(north)) => Some(Bounds {
                west,
                south,
                east,
                north,
            }),
            _ => None,
        };
        Ok(TileSource {
            name,
            tile_urls: vec![u],
            tms: false,
            min_zoom,
            max_zoom,
            format,
            background_color: self.background(),
            bounds,
            is_wms: true,
        })
    }
}

fn non_empty(v: &Option<String>) -> Option<String> {
    v.as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_owned)
}

fn parse_zoom(s: &str, field: &'static str) -> Result<u8, MapDataError> {
    match s.trim().parse::<u8>() {
        Ok(z) if z <= 24 => Ok(z),
        _ => Err(MapDataError::InvalidValue(field)),
    }
}

/// ATAK 對 URL 再做一次 HTML 反跳脫（檔案中常見 `&amp;amp;`）。
fn unescape_html(s: &str) -> String {
    s.replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&apos;", "'")
        .replace("&amp;", "&")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn xyz_with_server_parts() {
        let xml = r#"<?xml version="1.0" encoding="UTF-8"?>
<customMapSource>
    <name>Test Topo</name>
    <minZoom>2</minZoom>
    <maxZoom>17</maxZoom>
    <tileType>PNG</tileType>
    <tileUpdate>None</tileUpdate>
    <url>https://{$serverpart}.tile.example.org/{$z}/{$x}/{$y}.png?k=1&amp;s=2</url>
    <serverParts>a b c</serverParts>
    <backgroundColor>#000000</backgroundColor>
</customMapSource>"#;
        let s = parse(xml).unwrap();
        assert_eq!(s.name, "Test Topo");
        assert_eq!(s.min_zoom, 2);
        assert_eq!(s.max_zoom, 17);
        assert_eq!(s.format, TileFormat::Png);
        assert!(!s.tms);
        assert_eq!(s.background_color.as_deref(), Some("#000000"));
        assert_eq!(
            s.tile_urls,
            vec![
                "https://a.tile.example.org/{z}/{x}/{y}.png?k=1&s=2",
                "https://b.tile.example.org/{z}/{x}/{y}.png?k=1&s=2",
                "https://c.tile.example.org/{z}/{x}/{y}.png?k=1&s=2",
            ]
        );
    }

    #[test]
    fn quadkey_tms_and_double_escaped_url() {
        let xml = "<customMapSource><name>Q</name><maxZoom>19</maxZoom><tileType>jpg</tileType>\
            <url>https://t.example.com/a{$q}.jpeg?g=1&amp;amp;n=z</url>\
            <invertYCoordinate>true</invertYCoordinate></customMapSource>";
        let s = parse(xml).unwrap();
        assert_eq!(s.min_zoom, 0);
        assert!(s.tms);
        assert_eq!(s.format, TileFormat::Jpeg);
        assert_eq!(
            s.tile_urls,
            vec!["https://t.example.com/a{quadkey}.jpeg?g=1&n=z"]
        );
    }

    #[test]
    fn wms_3857() {
        let xml = "<customWmsMapSource><name>W</name><minZoom>0</minZoom><maxZoom>18</maxZoom>\
            <tileType>PNG</tileType><version>1.3.0</version><layers>topo</layers>\
            <url>https://wms.example.com/service</url><coordinatesystem>EPSG:3857</coordinatesystem>\
            <aditionalparameters>&amp;TRANSPARENT=TRUE</aditionalparameters>\
            <north>26</north><south>21</south><east>123</east><west>119</west></customWmsMapSource>";
        let s = parse(xml).unwrap();
        assert!(s.is_wms);
        assert_eq!(
            s.tile_urls[0],
            "https://wms.example.com/service?service=WMS&request=GetMap&layers=topo&crs=EPSG:3857\
             &format=image/png&width=256&height=256&version=1.3.0&styles=&TRANSPARENT=TRUE\
             &bbox={bbox-epsg-3857}"
        );
        assert_eq!(s.bounds.unwrap().north, 26.0);
    }

    #[test]
    fn errors_have_codes() {
        let wms4326 =
            "<customWmsMapSource><name>W</name><maxZoom>18</maxZoom><tileType>PNG</tileType>\
            <layers>a</layers><url>https://x/wms</url></customWmsMapSource>";
        let e = parse(wms4326).unwrap_err();
        assert_eq!(e.code(), "MAPDATA_UNSUPPORTED_CRS");

        let missing =
            "<customMapSource><name>N</name><url>https://x/{$z}/{$x}/{$y}</url></customMapSource>";
        assert_eq!(
            parse(missing).unwrap_err().code(),
            "MAPDATA_MISSING_ELEMENT"
        );

        assert_eq!(
            parse("<kml/>").unwrap_err().code(),
            "MAPDATA_NOT_MAP_SOURCE"
        );
        assert_eq!(
            parse("<customMapSource><name>").unwrap_err().code(),
            "MAPDATA_MISSING_ELEMENT"
        );
        assert_eq!(
            parse("<customMultiLayerMapSource/>").unwrap_err().code(),
            "MAPDATA_UNSUPPORTED_SOURCE"
        );
        let no_parts = "<customMapSource><name>N</name><maxZoom>3</maxZoom>\
            <url>https://{$serverpart}.x/{$z}/{$x}/{$y}</url></customMapSource>";
        assert_eq!(
            parse(no_parts).unwrap_err().code(),
            "MAPDATA_MISSING_ELEMENT"
        );
    }
}
