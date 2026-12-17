//! 照片的拍攝位置（ROADMAP 1.13）：從 JPEG 的 EXIF GPS 欄位讀出經緯度。
//!
//! 只讀 JPEG（APP1 `Exif`）與 GPS 子目錄的緯度、經度四個欄位，依 EXIF 2.3 公開規格實作。
//! HEIC、PNG 等其他格式回傳 None，由呼叫端改用目前位置。

/// 讀取 JPEG EXIF 中的 GPS 經緯度（WGS84，度）。沒有、不完整或不合法時為 None。
pub fn jpeg_gps(bytes: &[u8]) -> Option<(f64, f64)> {
    let tiff = exif_tiff(bytes)?;
    let r = Tiff::new(tiff)?;
    let ifd0 = r.u32(4)? as usize;
    let gps_ifd = r.find(ifd0, 0x8825)?.value_u32(&r)? as usize;
    let lat_ref = r.find(gps_ifd, 0x0001)?.ascii_first(&r)?;
    let lat = r.find(gps_ifd, 0x0002)?.dms(&r)?;
    let lon_ref = r.find(gps_ifd, 0x0003)?.ascii_first(&r)?;
    let lon = r.find(gps_ifd, 0x0004)?.dms(&r)?;
    let lat = match lat_ref {
        b'N' | b'n' => lat,
        b'S' | b's' => -lat,
        _ => return None,
    };
    let lon = match lon_ref {
        b'E' | b'e' => lon,
        b'W' | b'w' => -lon,
        _ => return None,
    };
    // 部分相機沒有定位時寫入 0,0。
    if !(-90.0..=90.0).contains(&lat) || !(-180.0..=180.0).contains(&lon) {
        return None;
    }
    if lat == 0.0 && lon == 0.0 {
        return None;
    }
    Some((lat, lon))
}

/// 找到 JPEG 的 APP1 `Exif\0\0` 區段，回傳其中的 TIFF 資料。
fn exif_tiff(b: &[u8]) -> Option<&[u8]> {
    if b.get(0..2)? != [0xFF, 0xD8] {
        return None;
    }
    let mut i = 2;
    while i + 4 <= b.len() {
        if b[i] != 0xFF {
            return None;
        }
        let marker = b[i + 1];
        // 填充位元組。
        if marker == 0xFF {
            i += 1;
            continue;
        }
        // 影像資料開始或結束：之後不會再有 EXIF。
        if marker == 0xDA || marker == 0xD9 {
            return None;
        }
        let len = u16::from_be_bytes([b[i + 2], b[i + 3]]) as usize;
        if len < 2 {
            return None;
        }
        let seg = b.get(i + 4..i + 2 + len)?;
        if marker == 0xE1 && seg.starts_with(b"Exif\0\0") {
            return Some(&seg[6..]);
        }
        i += 2 + len;
    }
    None
}

struct Tiff<'a> {
    b: &'a [u8],
    le: bool,
}

impl<'a> Tiff<'a> {
    fn new(b: &'a [u8]) -> Option<Self> {
        let le = match b.get(0..2)? {
            b"II" => true,
            b"MM" => false,
            _ => return None,
        };
        let t = Tiff { b, le };
        (t.u16(2)? == 42).then_some(t)
    }

    fn u16(&self, at: usize) -> Option<u16> {
        let s: [u8; 2] = self.b.get(at..at + 2)?.try_into().ok()?;
        Some(if self.le {
            u16::from_le_bytes(s)
        } else {
            u16::from_be_bytes(s)
        })
    }

    fn u32(&self, at: usize) -> Option<u32> {
        let s: [u8; 4] = self.b.get(at..at + 4)?.try_into().ok()?;
        Some(if self.le {
            u32::from_le_bytes(s)
        } else {
            u32::from_be_bytes(s)
        })
    }

    /// 在 IFD 中找指定標籤的欄位。
    fn find(&self, ifd: usize, tag: u16) -> Option<Entry> {
        let n = self.u16(ifd)? as usize;
        (0..n.min(512)).find_map(|k| {
            let at = ifd + 2 + k * 12;
            (self.u16(at)? == tag).then(|| Entry {
                kind: self.u16(at + 2).unwrap_or(0),
                count: self.u32(at + 4).unwrap_or(0),
                at: at + 8,
            })
        })
    }
}

/// IFD 欄位：類型、數量、值（或值的位移）所在位置。
struct Entry {
    kind: u16,
    count: u32,
    at: usize,
}

impl Entry {
    /// LONG（4）的單一值。
    fn value_u32(&self, r: &Tiff) -> Option<u32> {
        (self.kind == 4 && self.count >= 1).then(|| r.u32(self.at))?
    }

    /// ASCII（2）的第一個字元（`N`、`S`、`E`、`W`）；4 個位元組內直接放在欄位中。
    fn ascii_first(&self, r: &Tiff) -> Option<u8> {
        if self.kind != 2 || self.count == 0 {
            return None;
        }
        let at = if self.count <= 4 {
            self.at
        } else {
            r.u32(self.at)? as usize
        };
        r.b.get(at).copied()
    }

    /// RATIONAL（5）× 3：度、分、秒，轉為十進位度。
    fn dms(&self, r: &Tiff) -> Option<f64> {
        if self.kind != 5 || self.count < 3 {
            return None;
        }
        let base = r.u32(self.at)? as usize;
        let mut parts = [0.0; 3];
        for (k, p) in parts.iter_mut().enumerate() {
            let num = r.u32(base + k * 8)?;
            let den = r.u32(base + k * 8 + 4)?;
            if den == 0 {
                // 秒的分母為 0 視為 0（有些裝置只寫度、分）；度與分則不合法。
                if k == 2 && num == 0 {
                    continue;
                }
                return None;
            }
            *p = f64::from(num) / f64::from(den);
        }
        let v = parts[0] + parts[1] / 60.0 + parts[2] / 3600.0;
        v.is_finite().then_some(v)
    }
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    /// 產生帶 GPS EXIF 的最小 JPEG（只有標頭，沒有影像資料）。
    pub(crate) fn jpeg_with_gps(
        le: bool,
        lat: (char, [(u32, u32); 3]),
        lon: (char, [(u32, u32); 3]),
    ) -> Vec<u8> {
        let w16 = |v: u16| if le { v.to_le_bytes() } else { v.to_be_bytes() };
        let w32 = |v: u32| if le { v.to_le_bytes() } else { v.to_be_bytes() };
        let mut t: Vec<u8> = Vec::new();
        t.extend_from_slice(if le { b"II" } else { b"MM" });
        t.extend_from_slice(&w16(42));
        t.extend_from_slice(&w32(8));
        // IFD0：一個欄位（GPS IFD 指標），之後是下一個 IFD 位移 0。
        let gps_at = 8 + 2 + 12 + 4;
        t.extend_from_slice(&w16(1));
        t.extend_from_slice(&w16(0x8825));
        t.extend_from_slice(&w16(4));
        t.extend_from_slice(&w32(1));
        t.extend_from_slice(&w32(gps_at as u32));
        t.extend_from_slice(&w32(0));
        // GPS IFD：四個欄位。
        let data_at = gps_at + 2 + 4 * 12 + 4;
        t.extend_from_slice(&w16(4));
        let ascii = |t: &mut Vec<u8>, tag: u16, c: char| {
            t.extend_from_slice(&w16(tag));
            t.extend_from_slice(&w16(2));
            t.extend_from_slice(&w32(2));
            t.extend_from_slice(&[c as u8, 0, 0, 0]);
        };
        ascii(&mut t, 1, lat.0);
        t.extend_from_slice(&w16(2));
        t.extend_from_slice(&w16(5));
        t.extend_from_slice(&w32(3));
        t.extend_from_slice(&w32(data_at as u32));
        ascii(&mut t, 3, lon.0);
        t.extend_from_slice(&w16(4));
        t.extend_from_slice(&w16(5));
        t.extend_from_slice(&w32(3));
        t.extend_from_slice(&w32(data_at as u32 + 24));
        t.extend_from_slice(&w32(0));
        for (n, d) in lat.1.iter().chain(lon.1.iter()) {
            t.extend_from_slice(&w32(*n));
            t.extend_from_slice(&w32(*d));
        }
        let mut j = vec![0xFF, 0xD8];
        // 先放一個 APP0，確認會略過其他區段。
        j.extend_from_slice(&[0xFF, 0xE0, 0x00, 0x07, b'J', b'F', b'I', b'F', 0]);
        let len = (2 + 6 + t.len()) as u16;
        j.extend_from_slice(&[0xFF, 0xE1]);
        j.extend_from_slice(&len.to_be_bytes());
        j.extend_from_slice(b"Exif\0\0");
        j.extend_from_slice(&t);
        j.extend_from_slice(&[0xFF, 0xD9]);
        j
    }

    #[test]
    fn reads_gps_both_byte_orders() {
        // 25°2'2.27"N 121°33'52.08"E
        let lat = ('N', [(25, 1), (2, 1), (227, 100)]);
        let lon = ('E', [(121, 1), (33, 1), (5208, 100)]);
        for le in [true, false] {
            let (a, o) = jpeg_gps(&jpeg_with_gps(le, lat, lon)).unwrap();
            assert!((a - 25.033_964).abs() < 1e-5, "{a}");
            assert!((o - 121.564_467).abs() < 1e-5, "{o}");
        }
        // 南半球、西半球；度分寫成小數分。
        let (a, o) = jpeg_gps(&jpeg_with_gps(
            true,
            ('S', [(33, 1), (5175, 100), (0, 0)]),
            ('W', [(70, 1), (3900, 100), (0, 1)]),
        ))
        .unwrap();
        assert!((a + 33.8625).abs() < 1e-9);
        assert!((o + 70.65).abs() < 1e-9);
    }

    #[test]
    fn rejects_missing_or_bad_data() {
        assert_eq!(jpeg_gps(b""), None);
        assert_eq!(jpeg_gps(b"\x89PNG\r\n\x1a\n"), None);
        // 沒有 EXIF 的 JPEG。
        assert_eq!(jpeg_gps(&[0xFF, 0xD8, 0xFF, 0xDA, 0, 2, 0xFF, 0xD9]), None);
        // 0,0 視為沒有定位。
        let zero = [(0, 1), (0, 1), (0, 1)];
        assert_eq!(
            jpeg_gps(&jpeg_with_gps(true, ('N', zero), ('E', zero))),
            None
        );
        // 分母為 0、超出範圍、參考字元錯誤。
        let bad = [(25, 0), (0, 1), (0, 1)];
        let ok = [(121, 1), (0, 1), (0, 1)];
        assert_eq!(jpeg_gps(&jpeg_with_gps(true, ('N', bad), ('E', ok))), None);
        let big = [(95, 1), (0, 1), (0, 1)];
        assert_eq!(jpeg_gps(&jpeg_with_gps(true, ('N', big), ('E', ok))), None);
        assert_eq!(jpeg_gps(&jpeg_with_gps(true, ('X', ok), ('E', ok))), None);
        // 截斷的檔案不會 panic。
        let full = jpeg_with_gps(true, ('N', ok), ('E', ok));
        for n in 0..full.len() {
            let _ = jpeg_gps(&full[..n]);
        }
    }
}
