//! 座標格式（ROADMAP 1.9）：經緯度（度、度分、度分秒）、UTM、MGRS、TWD97（TM2）。
//!
//! 橫麥卡托投影用 Krüger 級數（到 n⁴），在每個 UTM 區內誤差遠小於 1 公尺。
//! 不支援兩極（緯度 84°N 以北、80°S 以南的 UPS 區）。

use std::fmt;

/// 座標轉換或解析錯誤；`code()` 為 App 顯示用的錯誤碼。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CoordError {
    /// 緯度或經度超出範圍（或在 UTM／MGRS 不支援的兩極）。
    OutOfRange,
    /// 文字無法解析成任何支援的格式。
    Unparseable,
}

impl CoordError {
    pub fn code(&self) -> &'static str {
        match self {
            Self::OutOfRange => "COORD_OUT_OF_RANGE",
            Self::Unparseable => "COORD_UNPARSEABLE",
        }
    }
}

impl fmt::Display for CoordError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.code())
    }
}

impl std::error::Error for CoordError {}

/// 橢球與橫麥卡托參數。
struct Tm {
    a: f64,
    f: f64,
    k0: f64,
    false_e: f64,
    lon0: f64,
}

const WGS84_A: f64 = 6_378_137.0;
const WGS84_F: f64 = 1.0 / 298.257_223_563;
const GRS80_F: f64 = 1.0 / 298.257_222_101;

struct Series {
    big_a: f64,
    e: f64,
    alpha: [f64; 4],
    beta: [f64; 4],
    delta: [f64; 4],
}

impl Tm {
    fn series(&self) -> Series {
        let n = self.f / (2.0 - self.f);
        let (n2, n3, n4) = (n * n, n * n * n, n * n * n * n);
        Series {
            big_a: self.a / (1.0 + n) * (1.0 + n2 / 4.0 + n4 / 64.0),
            e: (self.f * (2.0 - self.f)).sqrt(),
            alpha: [
                n / 2.0 - 2.0 * n2 / 3.0 + 5.0 * n3 / 16.0 + 41.0 * n4 / 180.0,
                13.0 * n2 / 48.0 - 3.0 * n3 / 5.0 + 557.0 * n4 / 1440.0,
                61.0 * n3 / 240.0 - 103.0 * n4 / 140.0,
                49561.0 * n4 / 161_280.0,
            ],
            beta: [
                n / 2.0 - 2.0 * n2 / 3.0 + 37.0 * n3 / 96.0 - n4 / 360.0,
                n2 / 48.0 + n3 / 15.0 - 437.0 * n4 / 1440.0,
                17.0 * n3 / 480.0 - 37.0 * n4 / 840.0,
                4397.0 * n4 / 161_280.0,
            ],
            delta: [
                2.0 * n - 2.0 * n2 / 3.0 - 2.0 * n3 + 116.0 * n4 / 45.0,
                7.0 * n2 / 3.0 - 8.0 * n3 / 5.0 - 227.0 * n4 / 45.0,
                56.0 * n3 / 15.0 - 136.0 * n4 / 35.0,
                4279.0 * n4 / 630.0,
            ],
        }
    }

    /// 經緯度（度）→（東距, 北距），北距不含假北距。
    fn forward(&self, lat: f64, lon: f64) -> (f64, f64) {
        let s = self.series();
        let phi = lat.to_radians();
        let lam = (lon - self.lon0).to_radians();
        let t = (phi.sin().atanh() - s.e * (s.e * phi.sin()).atanh()).sinh();
        let xi_p = t.atan2(lam.cos());
        let eta_p = (lam.sin() / (1.0 + t * t).sqrt()).atanh();
        let mut xi = xi_p;
        let mut eta = eta_p;
        for (j, a) in s.alpha.iter().enumerate() {
            let k = 2.0 * (j as f64 + 1.0);
            xi += a * (k * xi_p).sin() * (k * eta_p).cosh();
            eta += a * (k * xi_p).cos() * (k * eta_p).sinh();
        }
        (
            self.false_e + self.k0 * s.big_a * eta,
            self.k0 * s.big_a * xi,
        )
    }

    /// （東距, 北距，不含假北距）→ 經緯度（度）。
    fn inverse(&self, e: f64, n: f64) -> (f64, f64) {
        let s = self.series();
        let xi = n / (self.k0 * s.big_a);
        let eta = (e - self.false_e) / (self.k0 * s.big_a);
        let mut xi_p = xi;
        let mut eta_p = eta;
        for (j, b) in s.beta.iter().enumerate() {
            let k = 2.0 * (j as f64 + 1.0);
            xi_p -= b * (k * xi).sin() * (k * eta).cosh();
            eta_p -= b * (k * xi).cos() * (k * eta).sinh();
        }
        let chi = (xi_p.sin() / eta_p.cosh()).asin();
        let mut phi = chi;
        for (j, d) in s.delta.iter().enumerate() {
            phi += d * (2.0 * (j as f64 + 1.0) * chi).sin();
        }
        let lam = eta_p.sinh().atan2(xi_p.cos());
        (phi.to_degrees(), self.lon0 + lam.to_degrees())
    }
}

fn check_lat_lon(lat: f64, lon: f64) -> Result<(), CoordError> {
    if lat.is_finite() && lon.is_finite() && lat.abs() <= 90.0 && lon.abs() <= 180.0 {
        Ok(())
    } else {
        Err(CoordError::OutOfRange)
    }
}

/// 經度正規化到 [-180, 180)。
fn wrap_lon(lon: f64) -> f64 {
    let l = (lon + 180.0).rem_euclid(360.0) - 180.0;
    if l == -180.0 && lon > 0.0 {
        180.0
    } else {
        l
    }
}

// ---------------------------------------------------------------- UTM

/// 一個 UTM 座標（北距含南半球假北距 10,000,000 公尺）。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Utm {
    pub zone: u8,
    /// 緯度帶字母（C–X，不含 I、O）。
    pub band: char,
    pub easting: f64,
    pub northing: f64,
}

impl Utm {
    pub fn is_north(&self) -> bool {
        self.band >= 'N'
    }
}

const BANDS: &[u8] = b"CDEFGHJKLMNPQRSTUVWX";

fn utm_tm(zone: u8) -> Tm {
    Tm {
        a: WGS84_A,
        f: WGS84_F,
        k0: 0.9996,
        false_e: 500_000.0,
        lon0: f64::from(zone) * 6.0 - 183.0,
    }
}

fn band_of(lat: f64) -> char {
    let i = (((lat + 80.0) / 8.0).floor() as usize).min(BANDS.len() - 1);
    BANDS[i] as char
}

fn zone_of(lat: f64, lon: f64) -> u8 {
    let mut zone = (((lon + 180.0) / 6.0).floor() as i32 + 1).clamp(1, 60) as u8;
    // 挪威與斯瓦巴的例外區。
    if (56.0..64.0).contains(&lat) && (3.0..12.0).contains(&lon) {
        zone = 32;
    }
    if (72.0..=84.0).contains(&lat) && (0.0..42.0).contains(&lon) {
        zone = if lon < 9.0 {
            31
        } else if lon < 21.0 {
            33
        } else if lon < 33.0 {
            35
        } else {
            37
        };
    }
    zone
}

/// 經緯度 → UTM（WGS84）。
pub fn to_utm(lat: f64, lon: f64) -> Result<Utm, CoordError> {
    check_lat_lon(lat, lon)?;
    if !(-80.0..=84.0).contains(&lat) {
        return Err(CoordError::OutOfRange);
    }
    let lon = wrap_lon(lon);
    let zone = zone_of(lat, lon);
    let (e, n) = utm_tm(zone).forward(lat, lon);
    Ok(Utm {
        zone,
        band: band_of(lat),
        easting: e,
        northing: if lat < 0.0 { n + 10_000_000.0 } else { n },
    })
}

/// UTM → 經緯度（WGS84）。
pub fn from_utm(u: &Utm) -> Result<(f64, f64), CoordError> {
    if !(1..=60).contains(&u.zone)
        || !BANDS.contains(&(u.band as u8))
        || !(100_000.0..1_000_000.0).contains(&u.easting)
        || !(0.0..10_000_000.0).contains(&u.northing)
    {
        return Err(CoordError::OutOfRange);
    }
    let n = if u.is_north() {
        u.northing
    } else {
        u.northing - 10_000_000.0
    };
    let (lat, lon) = utm_tm(u.zone).inverse(u.easting, n);
    Ok((lat, wrap_lon(lon)))
}

/// 例如 `51R 355171E 2769476N`。
pub fn format_utm(u: &Utm) -> String {
    format!(
        "{}{} {:.0}E {:.0}N",
        u.zone,
        u.band,
        u.easting.floor(),
        u.northing.floor()
    )
}

// ---------------------------------------------------------------- MGRS

const COL_SETS: [&[u8]; 3] = [b"ABCDEFGH", b"JKLMNPQR", b"STUVWXYZ"];
const ROWS: &[u8] = b"ABCDEFGHJKLMNPQRSTUV";

/// 經緯度 → MGRS 字串（1 公尺精度，例如 `51R UH 55170 69476`）。
pub fn to_mgrs(lat: f64, lon: f64) -> Result<String, CoordError> {
    let u = to_utm(lat, lon)?;
    let col_set = COL_SETS[usize::from((u.zone - 1) % 3)];
    let col = (u.easting / 100_000.0).floor() as usize;
    if !(1..=8).contains(&col) {
        return Err(CoordError::OutOfRange);
    }
    let row_offset = if u.zone % 2 == 0 { 5 } else { 0 };
    let row = ((u.northing / 100_000.0).floor() as usize + row_offset) % 20;
    let e = (u.easting.floor() as i64).rem_euclid(100_000);
    let n = (u.northing.floor() as i64).rem_euclid(100_000);
    Ok(format!(
        "{}{} {}{} {:05} {:05}",
        u.zone,
        u.band,
        col_set[col - 1] as char,
        ROWS[row] as char,
        e,
        n
    ))
}

/// MGRS 字串（可有空白，1–5 位精度）→ 經緯度；回傳格子中心。
pub fn from_mgrs(text: &str) -> Result<(f64, f64), CoordError> {
    let s: String = text
        .chars()
        .filter(|c| !c.is_whitespace())
        .collect::<String>()
        .to_ascii_uppercase();
    let digits_end = s
        .find(|c: char| !c.is_ascii_digit())
        .ok_or(CoordError::Unparseable)?;
    if digits_end == 0 || digits_end > 2 {
        return Err(CoordError::Unparseable);
    }
    let zone: u8 = s[..digits_end]
        .parse()
        .map_err(|_| CoordError::Unparseable)?;
    let rest = &s.as_bytes()[digits_end..];
    if rest.len() < 3 || !rest[..3].iter().all(u8::is_ascii_alphabetic) || !(1..=60).contains(&zone)
    {
        return Err(CoordError::Unparseable);
    }
    let band = rest[0];
    let col_letter = rest[1];
    let row_letter = rest[2];
    let nums = &s[digits_end + 3..];
    if !BANDS.contains(&band)
        || !nums.bytes().all(|b| b.is_ascii_digit())
        || nums.len() % 2 != 0
        || nums.len() > 10
    {
        return Err(CoordError::Unparseable);
    }
    let col_set = COL_SETS[usize::from((zone - 1) % 3)];
    let col = col_set
        .iter()
        .position(|&c| c == col_letter)
        .ok_or(CoordError::Unparseable)?;
    let row_pos = ROWS
        .iter()
        .position(|&c| c == row_letter)
        .ok_or(CoordError::Unparseable)?;
    let row_offset = if zone % 2 == 0 { 5 } else { 0 };
    let row = (row_pos + 20 - row_offset) % 20;
    let precision = nums.len() / 2;
    let cell = 10f64.powi(5 - precision as i32);
    let (e_part, n_part) = if precision == 0 {
        (0.0, 0.0)
    } else {
        let e: f64 = nums[..precision]
            .parse()
            .map_err(|_| CoordError::Unparseable)?;
        let n: f64 = nums[precision..]
            .parse()
            .map_err(|_| CoordError::Unparseable)?;
        (e * cell, n * cell)
    };
    let easting = (col as f64 + 1.0) * 100_000.0 + e_part + cell / 2.0;
    let mut northing = row as f64 * 100_000.0 + n_part + cell / 2.0;
    // 北距每 2,000 公里重複一次：依緯度帶找出正確的一圈。
    let band_char = band as char;
    let band_lat = -80.0 + 8.0 * BANDS.iter().position(|&b| b == band).unwrap_or(0) as f64;
    let tm = utm_tm(zone);
    let (_, mut min_n) = tm.forward(band_lat, tm.lon0);
    if band_char < 'N' {
        min_n += 10_000_000.0;
    }
    while northing < min_n - 100_000.0 {
        northing += 2_000_000.0;
    }
    from_utm(&Utm {
        zone,
        band: band_char,
        easting,
        northing,
    })
}

// ---------------------------------------------------------------- TWD97

fn twd97_tm() -> Tm {
    Tm {
        a: WGS84_A,
        f: GRS80_F,
        k0: 0.9999,
        false_e: 250_000.0,
        lon0: 121.0,
    }
}

/// 經緯度 → TWD97 二度分帶（TM2，中央經線 121°E）的（東距 X, 北距 Y）。
/// TWD97 與 WGS84 差異在公分等級，直接視為相同。
pub fn to_twd97(lat: f64, lon: f64) -> Result<(f64, f64), CoordError> {
    check_lat_lon(lat, lon)?;
    if !(10.0..=30.0).contains(&lat) || !(114.0..=128.0).contains(&lon) {
        return Err(CoordError::OutOfRange);
    }
    Ok(twd97_tm().forward(lat, lon))
}

pub fn from_twd97(x: f64, y: f64) -> Result<(f64, f64), CoordError> {
    if !(-500_000.0..1_000_000.0).contains(&x) || !(1_000_000.0..3_500_000.0).contains(&y) {
        return Err(CoordError::OutOfRange);
    }
    Ok(twd97_tm().inverse(x, y))
}

// ---------------------------------------------------------------- 經緯度文字

/// 經緯度顯示格式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LatLonStyle {
    /// 25.033964, 121.564468
    Degrees,
    /// 25°02.0378'N 121°33.8681'E
    DegreesMinutes,
    /// 25°02'02.27"N 121°33'52.08"E
    DegreesMinutesSeconds,
}

fn split_dm(v: f64, decimals: usize) -> (u32, f64) {
    let a = v.abs();
    let mut d = a.floor();
    let scale = 10f64.powi(decimals as i32);
    let mut m = ((a - d) * 60.0 * scale).round() / scale;
    if m >= 60.0 {
        m -= 60.0;
        d += 1.0;
    }
    (d as u32, m)
}

fn split_dms(v: f64) -> (u32, u32, f64) {
    let a = v.abs();
    let total = (a * 360_000.0).round() / 100.0; // 秒，兩位小數
    let d = (total / 3600.0).floor();
    let m = ((total - d * 3600.0) / 60.0).floor();
    let s = total - d * 3600.0 - m * 60.0;
    (d as u32, m as u32, (s * 100.0).round() / 100.0)
}

pub fn format_lat_lon(lat: f64, lon: f64, style: LatLonStyle) -> String {
    let ns = if lat < 0.0 { 'S' } else { 'N' };
    let ew = if lon < 0.0 { 'W' } else { 'E' };
    match style {
        LatLonStyle::Degrees => format!("{lat:.6}, {lon:.6}"),
        LatLonStyle::DegreesMinutes => {
            let (ad, am) = split_dm(lat, 4);
            let (od, om) = split_dm(lon, 4);
            format!("{ad:02}°{am:07.4}'{ns} {od:03}°{om:07.4}'{ew}")
        }
        LatLonStyle::DegreesMinutesSeconds => {
            let (ad, am, as_) = split_dms(lat);
            let (od, om, os) = split_dms(lon);
            format!("{ad:02}°{am:02}'{as_:05.2}\"{ns} {od:03}°{om:02}'{os:05.2}\"{ew}")
        }
    }
}

/// 一半經緯度：數字（度、分、秒）與半球字母。
fn parse_half(nums: &[f64], hemi: Option<char>) -> Result<f64, CoordError> {
    let v = match nums {
        [d] => d.abs(),
        [d, m] => d.abs() + m / 60.0,
        [d, m, s] => d.abs() + m / 60.0 + s / 3600.0,
        _ => return Err(CoordError::Unparseable),
    };
    if nums.len() > 1 && (nums[1..].iter().any(|x| !(0.0..60.0).contains(x))) {
        return Err(CoordError::Unparseable);
    }
    // 負號（含 -0 度）與半球字母擇一表示方向；兩者同時出現視為無法判斷。
    let signed = nums[0].is_sign_negative();
    if signed && hemi.is_some() {
        return Err(CoordError::Unparseable);
    }
    let negative = signed || matches!(hemi, Some('S' | 'W'));
    Ok(if negative { -v } else { v })
}

fn parse_lat_lon(text: &str) -> Result<(f64, f64), CoordError> {
    // 把度分秒符號換成空白，切成數字與半球字母。
    let mut tokens: Vec<String> = Vec::new();
    let mut cur = String::new();
    for c in text.chars() {
        let c = c.to_ascii_uppercase();
        if c.is_ascii_digit() || c == '.' || (c == '-' && cur.is_empty()) {
            cur.push(c);
        } else {
            if !cur.is_empty() {
                tokens.push(std::mem::take(&mut cur));
            }
            if matches!(c, 'N' | 'S' | 'E' | 'W') {
                tokens.push(c.to_string());
            } else if c == ',' || c == ';' {
                tokens.push(",".into());
            } else if !(c.is_whitespace() || "°º'\"′″’”".contains(c)) {
                return Err(CoordError::Unparseable);
            }
        }
    }
    if !cur.is_empty() {
        tokens.push(cur);
    }
    // 依半球字母或逗號分成兩半；字母可在數字前或後。
    let mut halves: Vec<(Vec<f64>, Option<char>)> = vec![(Vec::new(), None)];
    let mut prefix_hemi = false;
    for (i, t) in tokens.iter().enumerate() {
        let last = halves.last_mut().unwrap();
        match t.as_str() {
            "," => {
                if !last.0.is_empty() {
                    halves.push((Vec::new(), None));
                }
            }
            "N" | "S" | "E" | "W" => {
                let h = t.chars().next();
                if last.0.is_empty() {
                    last.1 = h;
                    if i == 0 {
                        prefix_hemi = true;
                    }
                } else if prefix_hemi {
                    halves.push((Vec::new(), h));
                } else {
                    last.1 = h;
                    halves.push((Vec::new(), None));
                }
            }
            num => last
                .0
                .push(num.parse().map_err(|_| CoordError::Unparseable)?),
        }
    }
    halves.retain(|h| !h.0.is_empty());
    let (a, b) = match halves.as_slice() {
        [a, b] => (a, b),
        // 「25.03 121.56」這種只用空白分開的十進位度。
        [only] if only.0.len() == 2 && only.1.is_none() => {
            let (lat, lon) = (only.0[0], only.0[1]);
            check_lat_lon(lat, lon)?;
            return Ok((lat, lon));
        }
        _ => return Err(CoordError::Unparseable),
    };
    let a_is_lon = matches!(a.1, Some('E' | 'W'));
    let b_is_lat = matches!(b.1, Some('N' | 'S'));
    let (lat_h, lon_h) = if a_is_lon || b_is_lat { (b, a) } else { (a, b) };
    let lat = parse_half(&lat_h.0, lat_h.1)?;
    let lon = parse_half(&lon_h.0, lon_h.1)?;
    if matches!(lat_h.1, Some('E' | 'W')) || matches!(lon_h.1, Some('N' | 'S')) {
        return Err(CoordError::Unparseable);
    }
    check_lat_lon(lat, lon)?;
    Ok((lat, lon))
}

// ---------------------------------------------------------------- 自動判斷

/// 解析使用者輸入的座標，自動判斷格式：MGRS、UTM（`51R 355171 2769476`）、
/// TWD97（兩個大數字，或前面加 `TWD97`）、經緯度（度、度分、度分秒，N/S/E/W 或正負號）。
pub fn parse_coordinate(text: &str) -> Result<(f64, f64), CoordError> {
    let t = text.trim();
    if t.is_empty() {
        return Err(CoordError::Unparseable);
    }
    let upper = t.to_ascii_uppercase();
    if let Some(rest) = upper.strip_prefix("TWD97") {
        return parse_twd97(rest);
    }
    // 區號＋緯度帶開頭：UTM 或 MGRS。
    let zone_len = upper
        .find(|c: char| !c.is_ascii_digit())
        .unwrap_or(upper.len());
    if (1..=2).contains(&zone_len)
        && upper[zone_len..]
            .chars()
            .next()
            .is_some_and(|c| c.is_ascii() && BANDS.contains(&(c as u8)))
    {
        let after_band = upper[zone_len + 1..].trim_start();
        let grid = if after_band
            .chars()
            .next()
            .is_some_and(|c| c.is_ascii_alphabetic())
        {
            from_mgrs(&upper)
        } else {
            parse_utm(&upper, zone_len)
        };
        // 「25N 121E」這種整數度加半球字母，開頭看起來像區號與緯度帶。
        return grid.or_else(|e| parse_lat_lon(t).map_err(|_| e));
    }
    if let Ok(p) = parse_twd97(&upper) {
        return Ok(p);
    }
    parse_lat_lon(t)
}

fn numbers(text: &str) -> Vec<f64> {
    text.split(|c: char| c.is_whitespace() || c == ',' || c == 'E' || c == 'N')
        .filter(|s| !s.is_empty())
        .filter_map(|s| s.parse().ok())
        .collect()
}

fn parse_twd97(text: &str) -> Result<(f64, f64), CoordError> {
    if text
        .chars()
        .any(|c| c.is_ascii_alphabetic() && c != 'E' && c != 'N')
    {
        return Err(CoordError::Unparseable);
    }
    match numbers(text).as_slice() {
        [x, y] if *x > 1000.0 && *y > 1000.0 => from_twd97(*x, *y),
        _ => Err(CoordError::Unparseable),
    }
}

fn parse_utm(upper: &str, zone_len: usize) -> Result<(f64, f64), CoordError> {
    let zone: u8 = upper[..zone_len]
        .parse()
        .map_err(|_| CoordError::Unparseable)?;
    let band = upper[zone_len..]
        .chars()
        .next()
        .ok_or(CoordError::Unparseable)?;
    match numbers(&upper[zone_len + 1..]).as_slice() {
        [e, n] => from_utm(&Utm {
            zone,
            band,
            easting: *e,
            northing: *n,
        }),
        _ => Err(CoordError::Unparseable),
    }
}

/// 兩點的大圓距離（公尺，球面近似），測試用。
#[cfg(test)]
fn distance_m(a: (f64, f64), b: (f64, f64)) -> f64 {
    let (la1, lo1, la2, lo2) = (
        a.0.to_radians(),
        a.1.to_radians(),
        b.0.to_radians(),
        b.1.to_radians(),
    );
    let h = ((la2 - la1) / 2.0).sin().powi(2)
        + la1.cos() * la2.cos() * ((lo2 - lo1) / 2.0).sin().powi(2);
    2.0 * 6_371_000.0 * h.sqrt().asin()
}

#[cfg(test)]
mod tests {
    use super::*;

    // 期望值以獨立的大地測量程式庫算出。
    const CASES: &[(f64, f64, u8, char, f64, f64, &str)] = &[
        (
            25.033964,
            121.564468,
            51,
            'R',
            355170.9,
            2769476.4,
            "51R UH 55170 69476",
        ),
        (
            -33.9249,
            18.4241,
            34,
            'H',
            261881.6,
            6243182.4,
            "34H BH 61881 43182",
        ),
        (
            60.4,
            5.3,
            32,
            'V',
            296191.5,
            6701684.5,
            "32V KN 96191 01684",
        ),
        (
            40.7484,
            -73.9857,
            18,
            'T',
            585628.4,
            4511322.4,
            "18T WL 85628 11322",
        ),
        (
            0.0001,
            0.0001,
            31,
            'N',
            166032.6,
            11.1,
            "31N AA 66032 00011",
        ),
        (
            -0.5,
            -179.5,
            1,
            'M',
            221734.2,
            9944682.0,
            "01M BV 21734 44681",
        ),
        (
            83.5,
            20.0,
            33,
            'X',
            563114.4,
            9275013.8,
            "33X WN 63114 75013",
        ),
        (
            72.0,
            30.0,
            35,
            'X',
            603433.1,
            7991508.5,
            "35X PV 03433 91508",
        ),
        (23.5, 119.6, 50, 'Q', 0.0, 0.0, "50Q QM 65523 01274"),
    ];

    #[test]
    fn utm_and_mgrs_match_reference() {
        for &(lat, lon, zone, band, e, n, mgrs) in CASES {
            let u = to_utm(lat, lon).unwrap();
            assert_eq!((u.zone, u.band), (zone, band), "{lat},{lon}");
            if e > 0.0 {
                assert!((u.easting - e).abs() < 0.2, "{lat},{lon} E {}", u.easting);
                assert!((u.northing - n).abs() < 0.2, "{lat},{lon} N {}", u.northing);
            }
            // 參考值的區號不補零。
            let got = to_mgrs(lat, lon).unwrap();
            assert_eq!(got.trim_start_matches('0'), mgrs.trim_start_matches('0'));
            let back = from_utm(&u).unwrap();
            assert!(distance_m(back, (lat, lon)) < 0.01, "{lat},{lon} {back:?}");
            let from = from_mgrs(mgrs).unwrap();
            assert!(distance_m(from, (lat, lon)) < 1.5, "{mgrs} {from:?}");
        }
    }

    #[test]
    fn twd97_matches_reference() {
        let (x, y) = to_twd97(25.033964, 121.564468).unwrap();
        assert!(
            (x - 306962.32).abs() < 0.05 && (y - 2769658.22).abs() < 0.05,
            "{x} {y}"
        );
        let (x, y) = to_twd97(22.0, 120.0).unwrap();
        assert!(
            (x - 146744.38).abs() < 0.05 && (y - 2433894.67).abs() < 0.05,
            "{x} {y}"
        );
        let (lat, lon) = from_twd97(250000.0, 2500000.0).unwrap();
        assert!((lon - 121.0).abs() < 1e-9 && (lat - 22.600_080_704).abs() < 1e-8);
    }

    #[test]
    fn mgrs_low_precision_returns_cell_centre() {
        let (lat, lon) = from_mgrs("51RUH5569").unwrap();
        let (cl, co) = from_mgrs("51R UH 55500 69500").unwrap();
        assert!(distance_m((lat, lon), (cl, co)) < 1.0);
        assert!(from_mgrs("51RUH556").is_err());
        assert!(from_mgrs("51RIH5569").is_err());
    }

    #[test]
    fn formats_lat_lon() {
        let (lat, lon) = (25.033964, 121.564468);
        assert_eq!(
            format_lat_lon(lat, lon, LatLonStyle::Degrees),
            "25.033964, 121.564468"
        );
        assert_eq!(
            format_lat_lon(lat, lon, LatLonStyle::DegreesMinutes),
            "25°02.0378'N 121°33.8681'E"
        );
        assert_eq!(
            format_lat_lon(lat, lon, LatLonStyle::DegreesMinutesSeconds),
            "25°02'02.27\"N 121°33'52.08\"E"
        );
        assert_eq!(
            format_lat_lon(-33.5, -70.25, LatLonStyle::DegreesMinutesSeconds),
            "33°30'00.00\"S 070°15'00.00\"W"
        );
        // 進位到 60 分時改進位到度。
        assert_eq!(
            format_lat_lon(10.99999999, 0.0, LatLonStyle::DegreesMinutes),
            "11°00.0000'N 000°00.0000'E"
        );
    }

    #[test]
    fn parses_every_format() {
        let want = (25.033964, 121.564468);
        for text in [
            "25.033964, 121.564468",
            "25.033964 121.564468",
            "25°02'02.27\"N 121°33'52.08\"E",
            "N25 02 02.27 E121 33 52.08",
            "25°02.0378'N, 121°33.8681'E",
            "121°33'52.08\"E 25°02'02.27\"N",
            "51R UH 55170 69476",
            "51ruh5517069476",
            "51R 355171E 2769476N",
            "51R 355171 2769476",
            "TWD97 306962 2769658",
            "306962, 2769658",
        ] {
            let got = parse_coordinate(text).unwrap_or_else(|e| panic!("{text}: {e}"));
            assert!(distance_m(got, want) < 2.0, "{text}: {got:?}");
        }
        for (text, want) in [
            ("25N 121E", (25.0, 121.0)),
            ("40N, 74W", (40.0, -74.0)),
            ("51 30 00, -0 07 30", (51.5, -0.125)),
        ] {
            let got = parse_coordinate(text).unwrap_or_else(|e| panic!("{text}: {e}"));
            assert!(distance_m(got, want) < 1.0, "{text}: {got:?}");
        }
        let s = parse_coordinate("-33.9249, 18.4241").unwrap();
        assert!(distance_m(s, (-33.9249, 18.4241)) < 0.01);
        let s = parse_coordinate("33 55 29.6 S 18 25 26.8 E").unwrap();
        assert!(distance_m(s, (-33.9249, 18.4241)) < 2.0, "{s:?}");
        for bad in [
            "",
            "hello",
            "95, 10",
            "25 61 0 N 121 0 0 E",
            "51R",
            "N25 N121",
            "51R中文",
            "51RU中",
            "5１R",
            "25°中 121",
            "33南 18東",
            "南33",
            "N -25, E 121",
        ] {
            assert!(parse_coordinate(bad).is_err(), "{bad}");
        }
    }

    #[test]
    fn rejects_poles_for_utm() {
        assert_eq!(to_utm(85.0, 0.0), Err(CoordError::OutOfRange));
        assert_eq!(to_mgrs(-81.0, 0.0), Err(CoordError::OutOfRange));
        assert!(to_twd97(40.0, 121.0).is_err());
    }
}
