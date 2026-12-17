//! 傷患回報（ADR-012，ROADMAP 1.2）：MIST 與 9-Line MEDEVAC 的模型、標準文字輸出與解析。
//!
//! 傳出的文字固定用英文標準縮寫（docs/CASUALTY-REPORT.md §4）：
//! - 多行格式用於 TAK 聊天與一般網路；
//! - 單行精簡格式（欄位以 `|` 分隔）用於 Mesh，每則 ≤ 200 位元組。
//!
//! 兩種格式用同一個解析器。未知縮寫原樣保留，解析失敗回傳 None（呼叫端顯示原文）。
//! 文字不帶演習標示，也不帶姓名。

use std::fmt::Write as _;

/// Mesh 精簡格式每則上限（位元組）。
pub const MESH_MAX_BYTES: usize = 200;

/// 備註上限（字元）。
pub const REMARKS_MAX_CHARS: usize = 60;

/// 受傷機轉縮寫。
pub const MECHANISMS: &[&str] = &[
    "GSW", "BLAST", "FRAG", "MVC", "FALL", "BURN", "BLUNT", "STAB", "CRUSH",
];

/// 受傷部位縮寫（左右之分另以 [`Side`] 表示；背面為 UBACK、LBACK、BUTT）。
pub const REGIONS: &[&str] = &[
    "HEAD", "FACE", "NECK", "CHEST", "ABD", "PELV", "UARM", "FARM", "HAND", "THIGH", "LEG", "FOOT",
    "UBACK", "LBACK", "BUTT",
];

/// 有左右之分的部位。
pub const SIDED_REGIONS: &[&str] = &["UARM", "FARM", "HAND", "THIGH", "LEG", "FOOT"];

/// 傷情縮寫。
pub const INJURY_KINDS: &[&str] = &[
    "BLEED", "GSW", "AMP", "FX", "BURN", "LAC", "PEN", "CONT", "PAIN",
];

/// 處置縮寫。
pub const TREATMENTS: &[&str] = &[
    "TQ", "PD", "HEMO", "NPA", "CS", "NDC", "IV/IO", "TXA", "PAIN-MED", "ABX", "HYPO",
];

/// 後送等級（9-Line 第 3 行 A–E）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Precedence {
    Urgent,
    UrgentSurgical,
    Priority,
    Routine,
    Convenience,
}

impl Precedence {
    pub const ALL: [Precedence; 5] = [
        Precedence::Urgent,
        Precedence::UrgentSurgical,
        Precedence::Priority,
        Precedence::Routine,
        Precedence::Convenience,
    ];

    pub fn code(self) -> char {
        (b'A' + self as u8) as char
    }

    pub fn from_code(c: char) -> Option<Self> {
        Self::ALL.into_iter().find(|p| p.code() == c)
    }
}

/// 搬運方式（9-Line 第 5 行）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Transport {
    Litter,
    Ambulatory,
}

impl Transport {
    pub fn code(self) -> char {
        match self {
            Transport::Litter => 'L',
            Transport::Ambulatory => 'A',
        }
    }

    pub fn from_code(c: char) -> Option<Self> {
        match c {
            'L' => Some(Transport::Litter),
            'A' => Some(Transport::Ambulatory),
            _ => None,
        }
    }
}

/// 左右。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Side {
    Left,
    Right,
}

impl Side {
    fn code(self) -> &'static str {
        match self {
            Side::Left => "L",
            Side::Right => "R",
        }
    }
}

/// 意識狀態 AVPU。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Avpu {
    Alert,
    Voice,
    Pain,
    Unresponsive,
}

impl Avpu {
    fn code(self) -> char {
        match self {
            Avpu::Alert => 'A',
            Avpu::Voice => 'V',
            Avpu::Pain => 'P',
            Avpu::Unresponsive => 'U',
        }
    }

    fn from_code(s: &str) -> Option<Self> {
        Some(match s {
            "A" => Avpu::Alert,
            "V" => Avpu::Voice,
            "P" => Avpu::Pain,
            "U" => Avpu::Unresponsive,
            _ => return None,
        })
    }
}

/// 呼吸狀態。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Breathing {
    Normal,
    Labored,
    Absent,
}

impl Breathing {
    fn code(self) -> &'static str {
        match self {
            Breathing::Normal => "OK",
            Breathing::Labored => "LAB",
            Breathing::Absent => "NONE",
        }
    }

    fn from_code(s: &str) -> Option<Self> {
        Some(match s {
            "OK" => Breathing::Normal,
            "LAB" => Breathing::Labored,
            "NONE" => Breathing::Absent,
            _ => return None,
        })
    }
}

/// 部位（可帶左右）。
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub struct Site {
    pub side: Option<Side>,
    /// 部位縮寫，見 [`REGIONS`]；未知縮寫原樣保留。
    pub region: String,
}

impl Site {
    fn text(&self, compact: bool) -> String {
        match self.side {
            Some(s) if compact => format!("{}{}", s.code(), self.region),
            Some(s) => format!("{} {}", s.code(), self.region),
            None => self.region.clone(),
        }
    }
}

/// 一處傷勢：部位與傷情。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Injury {
    pub site: Site,
    /// 傷情縮寫，見 [`INJURY_KINDS`]。
    pub kinds: Vec<String>,
}

/// 一項處置。止血帶帶部位與時間。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Treatment {
    /// 處置縮寫，見 [`TREATMENTS`]；不在清單中的是自由文字。
    pub code: String,
    pub site: Option<Site>,
    pub time: Option<MilTime>,
}

/// 生命徵象（全部選填）。
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Vitals {
    pub avpu: Option<Avpu>,
    pub breathing: Option<Breathing>,
    /// 呼吸次數（每分鐘）。
    pub rr: Option<u16>,
    /// 橈動脈摸得到（true）或摸不到（false）。
    pub radial: Option<bool>,
    /// 脈搏（每分鐘）。
    pub hr: Option<u16>,
}

/// 一位傷患的 MIST。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Mist {
    /// 序號與總數（`MIST 2/2`）。
    pub seq: u16,
    pub total: u16,
    pub precedence: Option<Precedence>,
    pub transport: Option<Transport>,
    /// 受傷機轉縮寫；不在清單中的為自由文字。
    pub mechanisms: Vec<String>,
    pub injuries: Vec<Injury>,
    pub vitals: Vitals,
    pub treatments: Vec<Treatment>,
    /// 備註（≤ 60 字元）。
    pub remarks: String,
    /// 更新（首行 `UPD`）：以序號取代先前收到的同一位傷患。
    pub update: bool,
    /// 精簡格式超過上限時拆成兩則（`2/2a`、`2/2b`）。
    pub part: Option<char>,
}

/// 9-Line MEDEVAC 請求。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NineLine {
    /// 請求建立時間；更新與撤回沿用同一個時間，收件端以送出者＋時間辨認同一請求。
    pub time: MilTime,
    pub update: bool,
    /// 第 1 行：接運點（MGRS，含空格的標準寫法）。
    pub location: Option<String>,
    /// 第 2 行：頻率與呼號。
    pub frequency: Option<String>,
    pub callsign: Option<String>,
    /// 第 3 行：各等級人數（A–E）。
    pub by_precedence: [u16; 5],
    /// 第 4 行：特殊裝備代碼（A 無、B 吊掛、C 破拆、D 呼吸器）。
    pub equipment: Vec<char>,
    /// 第 5 行：擔架與行走人數。
    pub litter: u16,
    pub ambulatory: u16,
    /// 第 6 行：戰時接運點安全（N／P／E／X）或平時傷型文字。
    pub security: Option<String>,
    /// 第 7 行：接運點標示（A–E，E 可帶文字，如 `E IR STROBE`）。
    pub marking: Option<String>,
    /// 第 8 行：傷患身分類別人數（A–E）。
    pub nationality: [u16; 5],
    /// 第 9 行：戰時核生化（N／B／C）或平時地形障礙文字。
    pub line9: Option<String>,
}

/// 收到的一則傷患回報。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CasualtyReport {
    Mist(Mist),
    NineLine(NineLine),
    /// 撤回某時間建立的 9-Line（`9L CANCEL 1430H`）。
    Cancel(MilTime),
}

/// 軍用時間：一天中的分鐘數與時區字母（`1430Z`、`2230H`）。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct MilTime {
    /// 0–1439。
    pub minutes: u16,
    /// 時區字母：Z＝UTC，A–M（不含 J）＝UTC+1…+12，N–Y＝UTC−1…−12。
    pub zone: char,
}

impl MilTime {
    /// 時區字母對應的 UTC 偏移（小時）。
    pub fn zone_offset_hours(zone: char) -> Option<i32> {
        match zone {
            'Z' => Some(0),
            'A'..='I' => Some(zone as i32 - 'A' as i32 + 1),
            'K'..='M' => Some(zone as i32 - 'K' as i32 + 10),
            'N'..='Y' => Some(-(zone as i32 - 'N' as i32 + 1)),
            _ => None,
        }
    }

    /// UTC 偏移（分鐘）對應的時區字母；不是整點時差或超出 ±12 小時為 None（改用 Z）。
    pub fn zone_for_offset(offset_minutes: i32) -> Option<char> {
        if offset_minutes % 60 != 0 {
            return None;
        }
        let h = offset_minutes / 60;
        Some(match h {
            0 => 'Z',
            1..=9 => (b'A' + (h - 1) as u8) as char,
            10..=12 => (b'K' + (h - 10) as u8) as char,
            -12..=-1 => (b'N' + (-h - 1) as u8) as char,
            _ => return None,
        })
    }

    /// 由 UTC 毫秒與送出端時區偏移產生；偏移不是整點時改用 Z。
    pub fn from_utc_ms(utc_ms: i64, offset_minutes: i32) -> Self {
        let (zone, offset) = match Self::zone_for_offset(offset_minutes) {
            Some(z) => (z, offset_minutes),
            None => ('Z', 0),
        };
        let mins = (utc_ms.div_euclid(60_000) + offset as i64).rem_euclid(1440);
        MilTime {
            minutes: mins as u16,
            zone,
        }
    }

    /// 推定實際時間（UTC 毫秒）：取最接近收到時間的那一天。
    pub fn resolve(&self, received_ms: i64) -> Option<i64> {
        let offset = Self::zone_offset_hours(self.zone)? as i64 * 60;
        let day = 86_400_000;
        let utc_min = self.minutes as i64 - offset;
        let base = received_ms.div_euclid(day) * day + utc_min * 60_000;
        [base - day, base, base + day]
            .into_iter()
            .min_by_key(|c| (c - received_ms).abs())
    }

    pub fn text(&self) -> String {
        format!(
            "{:02}{:02}{}",
            self.minutes / 60,
            self.minutes % 60,
            self.zone
        )
    }

    pub fn parse(s: &str) -> Option<Self> {
        let b = s.as_bytes();
        if b.len() != 5 || !b[..4].iter().all(u8::is_ascii_digit) {
            return None;
        }
        let h: u16 = s[..2].parse().ok()?;
        let m: u16 = s[2..4].parse().ok()?;
        let zone = b[4] as char;
        if h > 23 || m > 59 || Self::zone_offset_hours(zone).is_none() {
            return None;
        }
        Some(MilTime {
            minutes: h * 60 + m,
            zone,
        })
    }
}

/// 自由文字不能含分隔字元（換行、`|`、`;`），並限制長度。
fn clean(s: &str, max_chars: usize) -> String {
    s.chars()
        .map(|c| {
            if matches!(c, '\n' | '\r' | '|' | ';') {
                ' '
            } else {
                c
            }
        })
        .collect::<String>()
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
        .chars()
        .take(max_chars)
        .collect()
}

fn opt_code<T>(v: Option<T>, f: impl Fn(T) -> char) -> char {
    v.map(f).unwrap_or('-')
}

/// MIST 的各欄位文字（不含首行）。`numbers` 為 false 時省略生命徵象數值。
struct MistLines {
    header: String,
    m: Option<String>,
    i: Option<String>,
    s: Option<String>,
    t: Option<String>,
    rmk: Option<String>,
}

fn mist_lines(m: &Mist, compact: bool, numbers: bool, remarks: bool) -> MistLines {
    let sep = if compact { ";" } else { "; " };
    let mut header = format!(
        "MIST {}/{}{} {} {}",
        m.seq,
        m.total,
        m.part.map(String::from).unwrap_or_default(),
        opt_code(m.precedence, Precedence::code),
        opt_code(m.transport, Transport::code)
    );
    if m.update {
        header.push_str(" UPD");
    }
    let mech: Vec<String> = m
        .mechanisms
        .iter()
        .map(|s| clean(s, 30))
        .filter(|s| !s.is_empty())
        .collect();
    let inj: Vec<String> = m
        .injuries
        .iter()
        .map(|i| {
            let mut s = i.site.text(compact);
            for k in &i.kinds {
                s.push(' ');
                s.push_str(&clean(k, 20));
            }
            s
        })
        .collect();
    let v = &m.vitals;
    let mut sv: Vec<String> = Vec::new();
    if let Some(a) = v.avpu {
        sv.push(if compact {
            a.code().to_string()
        } else {
            format!("AVPU {}", a.code())
        });
    }
    if let Some(b) = v.breathing {
        sv.push(format!("BR{}{}", if compact { "-" } else { " " }, b.code()));
    }
    if numbers {
        if let Some(rr) = v.rr {
            sv.push(format!("RR{}{rr}", if compact { "" } else { " " }));
        }
        if let Some(hr) = v.hr {
            sv.push(format!("HR{}{hr}", if compact { "" } else { " " }));
        }
    }
    if let Some(r) = v.radial {
        sv.push(format!("RAD{}", if r { '+' } else { '-' }));
    }
    let tr: Vec<String> = m
        .treatments
        .iter()
        .map(|t| {
            let mut s = clean(&t.code, 30);
            if let Some(site) = &t.site {
                s.push(' ');
                s.push_str(&site.text(compact));
            }
            if let Some(time) = t.time {
                s.push(' ');
                s.push_str(&time.text());
            }
            s
        })
        .collect();
    let rmk = clean(&m.remarks, REMARKS_MAX_CHARS);
    MistLines {
        header,
        m: (!mech.is_empty()).then(|| mech.join(" ")),
        i: (!inj.is_empty()).then(|| inj.join(sep)),
        s: (!sv.is_empty()).then(|| sv.join(if compact { " " } else { "; " })),
        t: (!tr.is_empty()).then(|| tr.join(sep)),
        rmk: (remarks && !rmk.is_empty()).then_some(rmk),
    }
}

fn join_lines(header: &str, fields: &[(&str, &Option<String>)], compact: bool) -> String {
    let mut out = header.to_string();
    for (key, v) in fields {
        if let Some(v) = v {
            out.push(if compact { '|' } else { '\n' });
            let _ = write!(out, "{key} {v}");
        }
    }
    out
}

/// MIST 多行文字（TAK 聊天、一般網路）。
pub fn mist_text(m: &Mist) -> String {
    let l = mist_lines(m, false, true, true);
    join_lines(
        &l.header,
        &[
            ("M", &l.m),
            ("I", &l.i),
            ("S", &l.s),
            ("T", &l.t),
            ("RMK", &l.rmk),
        ],
        false,
    )
}

/// 精簡格式超過上限、拆兩則後仍放不下。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TooLong;

/// MIST 精簡格式（Mesh）。超過 200 位元組時依序省略備註、生命徵象數值，
/// 仍超過則拆成兩則（`a`：M、I；`b`：S、T）。拆了仍超過回傳 [`TooLong`]（不靜默截斷）。
pub fn mist_compact(m: &Mist) -> Result<Vec<String>, TooLong> {
    for (numbers, remarks) in [(true, true), (true, false), (false, false)] {
        let l = mist_lines(m, true, numbers, remarks);
        let s = join_lines(
            &l.header,
            &[
                ("M", &l.m),
                ("I", &l.i),
                ("S", &l.s),
                ("T", &l.t),
                ("RMK", &l.rmk),
            ],
            true,
        );
        if s.len() <= MESH_MAX_BYTES {
            return Ok(vec![s]);
        }
    }
    let mut parts = Vec::new();
    for (part, keys) in [('a', [true, false]), ('b', [false, true])] {
        let mut p = m.clone();
        p.part = Some(part);
        let l = mist_lines(&p, true, false, false);
        let none = None;
        let s = join_lines(
            &l.header,
            &[
                ("M", if keys[0] { &l.m } else { &none }),
                ("I", if keys[0] { &l.i } else { &none }),
                ("S", if keys[1] { &l.s } else { &none }),
                ("T", if keys[1] { &l.t } else { &none }),
            ],
            true,
        );
        if s.len() > MESH_MAX_BYTES {
            return Err(TooLong);
        }
        parts.push(s);
    }
    Ok(parts)
}

fn counts_text(counts: &[u16; 5], compact: bool) -> Option<String> {
    let parts: Vec<String> = counts
        .iter()
        .enumerate()
        .filter(|(_, n)| **n > 0)
        .map(|(i, n)| format!("{}{n}", (b'A' + i as u8) as char))
        .collect();
    (!parts.is_empty()).then(|| parts.join(if compact { "" } else { " " }))
}

fn nine_line_fields(n: &NineLine, compact: bool) -> Vec<Option<String>> {
    let loc = n.location.as_deref().map(|l| {
        let l = clean(l, 40);
        if compact {
            l.replace(' ', "")
        } else {
            l
        }
    });
    let freq = clean(n.frequency.as_deref().unwrap_or(""), 20);
    let call = clean(n.callsign.as_deref().unwrap_or(""), 30);
    let line2 = match (freq.is_empty(), call.is_empty()) {
        (true, true) => None,
        (false, true) => Some(freq),
        (true, false) => Some(format!("- {call}")),
        (false, false) => Some(format!("{freq} {call}")),
    };
    let mut equipment: Vec<char> = n
        .equipment
        .iter()
        .copied()
        .filter(|c| ('A'..='D').contains(c))
        .collect();
    equipment.sort_unstable();
    equipment.dedup();
    let line5 = match (n.litter, n.ambulatory) {
        (0, 0) => None,
        (l, 0) => Some(format!("L{l}")),
        (0, a) => Some(format!("A{a}")),
        (l, a) => Some(format!("L{l}{}A{a}", if compact { "" } else { " " })),
    };
    let text = |s: &Option<String>| s.as_deref().map(|s| clean(s, 40)).filter(|s| !s.is_empty());
    vec![
        loc.filter(|s| !s.is_empty()),
        line2,
        counts_text(&n.by_precedence, compact),
        (!equipment.is_empty()).then(|| equipment.into_iter().collect()),
        line5,
        text(&n.security),
        text(&n.marking),
        counts_text(&n.nationality, compact),
        text(&n.line9),
    ]
}

fn nine_line_render(n: &NineLine, compact: bool) -> String {
    let mut out = if compact {
        format!("9L {}", n.time.text())
    } else {
        format!("9L MEDEVAC {}", n.time.text())
    };
    if n.update {
        out.push_str(" UPD");
    }
    for (i, f) in nine_line_fields(n, compact).iter().enumerate() {
        out.push(if compact { '|' } else { '\n' });
        let _ = write!(out, "{} {}", i + 1, f.as_deref().unwrap_or("-"));
    }
    out
}

/// 9-Line 多行文字。未填的行以 `-` 表示。
pub fn nine_line_text(n: &NineLine) -> String {
    nine_line_render(n, false)
}

/// 9-Line 精簡格式（Mesh，一則）。超過 200 位元組回傳 [`TooLong`]。
pub fn nine_line_compact(n: &NineLine) -> Result<String, TooLong> {
    let s = nine_line_render(n, true);
    if s.len() > MESH_MAX_BYTES {
        Err(TooLong)
    } else {
        Ok(s)
    }
}

/// 撤回 9-Line 的文字。
pub fn cancel_text(time: MilTime) -> String {
    format!("9L CANCEL {}", time.text())
}

// ---------- 解析 ----------

fn split_fields(text: &str) -> Vec<&str> {
    text.split(['\n', '|'])
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .collect()
}

fn parse_site(tokens: &[&str]) -> (Option<Site>, usize) {
    let Some(first) = tokens.first() else {
        return (None, 0);
    };
    let side = |s: &str| match s {
        "L" => Some(Side::Left),
        "R" => Some(Side::Right),
        _ => None,
    };
    // `L THIGH`
    if let (Some(sd), Some(region)) = (side(first), tokens.get(1)) {
        if REGIONS.contains(region) {
            return (
                Some(Site {
                    side: Some(sd),
                    region: region.to_string(),
                }),
                2,
            );
        }
    }
    // `LTHIGH`（只在第一個字元是 ASCII 時切開，非 ASCII 文字不會 panic）
    if first.len() > 1 && first.is_char_boundary(1) {
        let (s, rest) = first.split_at(1);
        if let Some(sd) = side(s) {
            if SIDED_REGIONS.contains(&rest) {
                return (
                    Some(Site {
                        side: Some(sd),
                        region: rest.to_string(),
                    }),
                    1,
                );
            }
        }
    }
    if REGIONS.contains(first) {
        return (
            Some(Site {
                side: None,
                region: first.to_string(),
            }),
            1,
        );
    }
    (None, 0)
}

fn parse_injury(item: &str) -> Option<Injury> {
    let tokens: Vec<&str> = item.split_whitespace().collect();
    let (site, used) = parse_site(&tokens);
    Some(Injury {
        site: site?,
        kinds: tokens[used..].iter().map(|s| s.to_string()).collect(),
    })
}

fn parse_treatment(item: &str) -> Option<Treatment> {
    let tokens: Vec<&str> = item.split_whitespace().collect();
    let code = *tokens.first()?;
    if !TREATMENTS.contains(&code) {
        return Some(Treatment {
            code: item.split_whitespace().collect::<Vec<_>>().join(" "),
            site: None,
            time: None,
        });
    }
    let (site, used) = parse_site(&tokens[1..]);
    let mut rest = &tokens[1 + used..];
    let time = rest.first().and_then(|t| MilTime::parse(t));
    if time.is_some() {
        rest = &rest[1..];
    }
    if !rest.is_empty() {
        // 無法辨識的內容：整段當自由文字，不遺失資訊。
        return Some(Treatment {
            code: tokens.join(" "),
            site: None,
            time: None,
        });
    }
    Some(Treatment {
        code: code.to_string(),
        site,
        time,
    })
}

fn parse_vitals(s: &str) -> Vitals {
    let mut v = Vitals::default();
    let norm = s
        .replace("AVPU ", "")
        .replace("RR ", "RR")
        .replace("HR ", "HR")
        .replace("BR ", "BR-");
    for t in norm
        .split([';', ' '])
        .map(str::trim)
        .filter(|t| !t.is_empty())
    {
        if let Some(a) = Avpu::from_code(t) {
            v.avpu = Some(a);
        } else if let Some(b) = t.strip_prefix("BR-").and_then(Breathing::from_code) {
            v.breathing = Some(b);
        } else if let Some(n) = t.strip_prefix("RR").and_then(|n| n.parse().ok()) {
            v.rr = Some(n);
        } else if let Some(n) = t.strip_prefix("HR").and_then(|n| n.parse().ok()) {
            v.hr = Some(n);
        } else if t == "RAD+" {
            v.radial = Some(true);
        } else if t == "RAD-" {
            v.radial = Some(false);
        }
    }
    v
}

fn parse_mist(fields: &[&str]) -> Option<Mist> {
    let head: Vec<&str> = fields.first()?.split_whitespace().collect();
    if head.first() != Some(&"MIST") {
        return None;
    }
    let (seq_s, total_s) = head.get(1)?.split_once('/')?;
    let (total_s, part) = match total_s.chars().last() {
        Some(c @ ('a' | 'b')) => (&total_s[..total_s.len() - 1], Some(c)),
        _ => (total_s, None),
    };
    let code = |i: usize| head.get(i).and_then(|s| s.chars().next());
    let mut m = Mist {
        seq: seq_s.parse().ok()?,
        total: total_s.parse().ok()?,
        precedence: code(2).and_then(Precedence::from_code),
        transport: code(3).and_then(Transport::from_code),
        mechanisms: Vec::new(),
        injuries: Vec::new(),
        vitals: Vitals::default(),
        treatments: Vec::new(),
        remarks: String::new(),
        update: head.contains(&"UPD"),
        part,
    };
    for f in &fields[1..] {
        let (key, value) = f.split_once(' ').unwrap_or((f, ""));
        let value = value.trim();
        match key {
            "M" => {
                let mut other = Vec::new();
                for t in value.split_whitespace() {
                    if MECHANISMS.contains(&t) {
                        m.mechanisms.push(t.to_string());
                    } else {
                        other.push(t);
                    }
                }
                if !other.is_empty() {
                    m.mechanisms.push(other.join(" "));
                }
            }
            "I" => {
                m.injuries = value.split(';').filter_map(parse_injury).collect();
            }
            "S" => m.vitals = parse_vitals(value),
            "T" => {
                m.treatments = value.split(';').filter_map(parse_treatment).collect();
            }
            "RMK" => m.remarks = value.to_string(),
            _ => {}
        }
    }
    Some(m)
}

fn parse_counts(s: &str) -> Option<[u16; 5]> {
    let mut out = [0u16; 5];
    if s == "-" {
        return Some(out);
    }
    let compact: String = s.split_whitespace().collect();
    let mut chars = compact.chars().peekable();
    while let Some(c) = chars.next() {
        let p = Precedence::from_code(c)? as usize;
        let mut n = String::new();
        while let Some(d) = chars.peek().filter(|d| d.is_ascii_digit()) {
            n.push(*d);
            chars.next();
        }
        out[p] = n.parse().ok()?;
    }
    Some(out)
}

/// 精簡格式的 MGRS（`51RUH1234567890`）補回空格（`51R UH 12345 67890`）；不像 MGRS 時原樣回傳。
fn expand_mgrs(s: &str) -> String {
    if s.contains(' ') || !s.is_ascii() {
        return s.to_string();
    }
    let zone_len = s.chars().take_while(char::is_ascii_digit).count();
    if !(1..=2).contains(&zone_len) || s.len() < zone_len + 3 {
        return s.to_string();
    }
    let (zone, rest) = s.split_at(zone_len + 1);
    let (sq, digits) = rest.split_at(2);
    if !sq.chars().all(|c| c.is_ascii_uppercase())
        || digits.len() % 2 != 0
        || !digits.chars().all(|c| c.is_ascii_digit())
    {
        return s.to_string();
    }
    if digits.is_empty() {
        return format!("{zone} {sq}");
    }
    let (e, n) = digits.split_at(digits.len() / 2);
    format!("{zone} {sq} {e} {n}")
}

fn parse_nine_line(fields: &[&str]) -> Option<CasualtyReport> {
    let head: Vec<&str> = fields.first()?.split_whitespace().collect();
    if head.first() != Some(&"9L") {
        return None;
    }
    let time = head.iter().find_map(|t| MilTime::parse(t))?;
    if head.contains(&"CANCEL") {
        return Some(CasualtyReport::Cancel(time));
    }
    let mut n = NineLine {
        time,
        update: head.contains(&"UPD"),
        location: None,
        frequency: None,
        callsign: None,
        by_precedence: [0; 5],
        equipment: Vec::new(),
        litter: 0,
        ambulatory: 0,
        security: None,
        marking: None,
        nationality: [0; 5],
        line9: None,
    };
    let mut seen = false;
    for f in &fields[1..] {
        let Some((num, value)) = f.split_once(' ') else {
            continue;
        };
        let value = value.trim();
        let Ok(line) = num.parse::<u8>() else {
            continue;
        };
        seen = true;
        if value == "-" {
            continue;
        }
        match line {
            1 => n.location = Some(expand_mgrs(value)),
            2 => {
                let (f, c) = value.split_once(' ').unwrap_or((value, ""));
                n.frequency = (f != "-").then(|| f.to_string());
                n.callsign = (!c.trim().is_empty()).then(|| c.trim().to_string());
            }
            3 => n.by_precedence = parse_counts(value)?,
            4 => n.equipment = value.chars().filter(|c| ('A'..='D').contains(c)).collect(),
            5 => {
                let compact: String = value.split_whitespace().collect();
                let mut cur = ' ';
                let mut num = String::new();
                for c in compact.chars().chain(std::iter::once(' ')) {
                    if c.is_ascii_digit() {
                        num.push(c);
                        continue;
                    }
                    let v: u16 = num.parse().unwrap_or(0);
                    match cur {
                        'L' => n.litter = v,
                        'A' => n.ambulatory = v,
                        _ => {}
                    }
                    num.clear();
                    cur = c;
                }
            }
            6 => n.security = Some(value.to_string()),
            7 => n.marking = Some(value.to_string()),
            8 => n.nationality = parse_counts(value)?,
            9 => n.line9 = Some(value.to_string()),
            _ => {}
        }
    }
    seen.then_some(CasualtyReport::NineLine(n))
}

/// 解析多行或精簡格式的 MIST、9-Line 或撤回；不是傷患回報時為 None。
pub fn parse_report(text: &str) -> Option<CasualtyReport> {
    let fields = split_fields(text);
    let first = fields.first()?;
    if first.starts_with("MIST ") {
        parse_mist(&fields).map(CasualtyReport::Mist)
    } else if first.starts_with("9L ") {
        parse_nine_line(&fields)
    } else {
        None
    }
}

/// 合併拆成兩則的 MIST（`a` 帶 M、I；`b` 帶 S、T）。
pub fn merge_mist_parts(a: &Mist, b: &Mist) -> Mist {
    let mut m = a.clone();
    m.part = None;
    m.vitals = b.vitals.clone();
    m.treatments = b.treatments.clone();
    if !b.remarks.is_empty() {
        m.remarks = b.remarks.clone();
    }
    m
}

/// 由傷患清單計算 9-Line 第 3 行與第 5 行。
pub fn tally(casualties: &[Mist]) -> ([u16; 5], u16, u16) {
    let mut by = [0u16; 5];
    let (mut litter, mut amb) = (0, 0);
    for m in casualties {
        if let Some(p) = m.precedence {
            by[p as usize] += 1;
        }
        match m.transport {
            Some(Transport::Litter) => litter += 1,
            Some(Transport::Ambulatory) => amb += 1,
            None => {}
        }
    }
    (by, litter, amb)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn t(s: &str) -> MilTime {
        MilTime::parse(s).unwrap()
    }

    fn sample_mist() -> Mist {
        Mist {
            seq: 2,
            total: 2,
            precedence: Some(Precedence::Urgent),
            transport: Some(Transport::Litter),
            mechanisms: vec!["GSW".into()],
            injuries: vec![
                Injury {
                    site: Site {
                        side: Some(Side::Left),
                        region: "THIGH".into(),
                    },
                    kinds: vec!["GSW".into(), "BLEED".into()],
                },
                Injury {
                    site: Site {
                        side: Some(Side::Right),
                        region: "FARM".into(),
                    },
                    kinds: vec!["FX".into()],
                },
            ],
            vitals: Vitals {
                avpu: Some(Avpu::Voice),
                breathing: None,
                rr: Some(28),
                radial: Some(false),
                hr: Some(130),
            },
            treatments: vec![
                Treatment {
                    code: "TQ".into(),
                    site: Some(Site {
                        side: Some(Side::Left),
                        region: "THIGH".into(),
                    }),
                    time: Some(t("1432H")),
                },
                Treatment {
                    code: "TXA".into(),
                    site: None,
                    time: None,
                },
                Treatment {
                    code: "HYPO".into(),
                    site: None,
                    time: None,
                },
            ],
            remarks: String::new(),
            update: false,
            part: None,
        }
    }

    fn sample_nine_line() -> NineLine {
        NineLine {
            time: t("1430H"),
            update: false,
            location: Some("51R UH 12345 67890".into()),
            frequency: Some("38.900".into()),
            callsign: Some("DUSTOFF21".into()),
            by_precedence: [1, 0, 1, 0, 0],
            equipment: vec!['A'],
            litter: 1,
            ambulatory: 1,
            security: Some("N".into()),
            marking: Some("C".into()),
            nationality: [2, 0, 0, 0, 0],
            line9: None,
        }
    }

    #[test]
    fn spec_examples_render_exactly() {
        assert_eq!(
            mist_text(&sample_mist()),
            "MIST 2/2 A L\nM GSW\nI L THIGH GSW BLEED; R FARM FX\nS AVPU V; RR 28; HR 130; RAD-\nT TQ L THIGH 1432H; TXA; HYPO"
        );
        assert_eq!(
            mist_compact(&sample_mist()).unwrap(),
            vec!["MIST 2/2 A L|M GSW|I LTHIGH GSW BLEED;RFARM FX|S V RR28 HR130 RAD-|T TQ LTHIGH 1432H;TXA;HYPO"]
        );
        assert_eq!(
            nine_line_text(&sample_nine_line()),
            "9L MEDEVAC 1430H\n1 51R UH 12345 67890\n2 38.900 DUSTOFF21\n3 A1 C1\n4 A\n5 L1 A1\n6 N\n7 C\n8 A2\n9 -"
        );
        assert_eq!(
            nine_line_compact(&sample_nine_line()).unwrap(),
            "9L 1430H|1 51RUH1234567890|2 38.900 DUSTOFF21|3 A1C1|4 A|5 L1A1|6 N|7 C|8 A2|9 -"
        );
    }

    #[test]
    fn both_formats_parse_back() {
        let m = sample_mist();
        for text in [mist_text(&m), mist_compact(&m).unwrap().remove(0)] {
            assert_eq!(
                parse_report(&text),
                Some(CasualtyReport::Mist(m.clone())),
                "{text}"
            );
        }
        let n = sample_nine_line();
        for text in [nine_line_text(&n), nine_line_compact(&n).unwrap()] {
            assert_eq!(
                parse_report(&text),
                Some(CasualtyReport::NineLine(n.clone())),
                "{text}"
            );
        }
        assert_eq!(
            parse_report(&cancel_text(t("1430H"))),
            Some(CasualtyReport::Cancel(t("1430H")))
        );
    }

    #[test]
    fn free_text_unknown_codes_and_update_survive() {
        let mut m = sample_mist();
        m.update = true;
        m.mechanisms = vec!["FALL".into(), "ROOF COLLAPSE".into()];
        m.vitals.breathing = Some(Breathing::Labored);
        m.treatments.push(Treatment {
            code: "SPLINT ARM".into(),
            site: None,
            time: None,
        });
        m.injuries.push(Injury {
            site: Site {
                side: None,
                region: "CHEST".into(),
            },
            kinds: vec!["PEN".into(), "XYZ".into()],
        });
        m.remarks = "pt; allergic | penicillin\nok".into();
        let text = mist_text(&m);
        assert!(text.contains("RMK pt allergic penicillin ok"), "{text}");
        let mut want = m.clone();
        want.remarks = "pt allergic penicillin ok".into();
        assert_eq!(
            parse_report(&text),
            Some(CasualtyReport::Mist(want.clone()))
        );
        assert_eq!(
            parse_report(&mist_compact(&m).unwrap()[0]),
            Some(CasualtyReport::Mist(want))
        );
    }

    #[test]
    fn empty_lines_are_dashes_and_minimal_reports_work() {
        let n = NineLine {
            location: None,
            frequency: None,
            callsign: Some("MEDIC1".into()),
            by_precedence: [0; 5],
            equipment: vec![],
            litter: 0,
            ambulatory: 2,
            security: None,
            marking: Some("E IR STROBE".into()),
            nationality: [0; 5],
            update: true,
            ..sample_nine_line()
        };
        let text = nine_line_text(&n);
        assert_eq!(
            text,
            "9L MEDEVAC 1430H UPD\n1 -\n2 - MEDIC1\n3 -\n4 -\n5 A2\n6 -\n7 E IR STROBE\n8 -\n9 -"
        );
        assert_eq!(parse_report(&text), Some(CasualtyReport::NineLine(n)));

        let m = Mist {
            seq: 1,
            total: 1,
            precedence: Some(Precedence::Priority),
            transport: Some(Transport::Ambulatory),
            mechanisms: vec![],
            injuries: vec![],
            vitals: Vitals::default(),
            treatments: vec![],
            remarks: String::new(),
            update: false,
            part: None,
        };
        assert_eq!(mist_text(&m), "MIST 1/1 C A");
        assert_eq!(parse_report("MIST 1/1 C A"), Some(CasualtyReport::Mist(m)));
    }

    #[test]
    fn compact_shrinks_then_splits_and_never_truncates() {
        let mut m = sample_mist();
        m.remarks = "x".repeat(60);
        // 加上備註仍放得下時保留。
        let one = mist_compact(&m).unwrap();
        assert_eq!(one.len(), 1);
        // 很多傷勢：先去備註與數值，最後拆兩則。
        for r in [
            "HEAD", "FACE", "NECK", "CHEST", "ABD", "PELV", "UBACK", "LBACK", "BUTT",
        ] {
            m.injuries.push(Injury {
                site: Site {
                    side: None,
                    region: r.into(),
                },
                kinds: vec!["LAC".into(), "BURN".into()],
            });
        }
        let parts = mist_compact(&m).unwrap();
        assert_eq!(parts.len(), 2);
        assert!(parts.iter().all(|p| p.len() <= MESH_MAX_BYTES));
        assert!(parts[0].starts_with("MIST 2/2a A L|M GSW|I "));
        assert!(parts[1].starts_with("MIST 2/2b A L|S V RAD-|T TQ"));
        let (Some(CasualtyReport::Mist(a)), Some(CasualtyReport::Mist(b))) =
            (parse_report(&parts[0]), parse_report(&parts[1]))
        else {
            panic!()
        };
        let merged = merge_mist_parts(&a, &b);
        assert_eq!(merged.injuries, m.injuries);
        assert_eq!(merged.treatments, m.treatments);
        // 數值在 Mesh 上省略了。
        assert_eq!(merged.vitals.rr, None);
        // 拆了還放不下：回報錯誤，不截斷。
        for _ in 0..10 {
            m.injuries.push(m.injuries[2].clone());
        }
        assert_eq!(mist_compact(&m), Err(TooLong));
    }

    #[test]
    fn military_time_zones() {
        assert_eq!(MilTime::zone_for_offset(0), Some('Z'));
        assert_eq!(MilTime::zone_for_offset(8 * 60), Some('H'));
        assert_eq!(MilTime::zone_for_offset(10 * 60), Some('K'));
        assert_eq!(MilTime::zone_for_offset(-5 * 60), Some('R'));
        assert_eq!(MilTime::zone_for_offset(330), None);
        for h in -12..=12 {
            let z = MilTime::zone_for_offset(h * 60).unwrap();
            assert_eq!(MilTime::zone_offset_hours(z), Some(h));
        }
        assert_eq!(MilTime::zone_offset_hours('J'), None);
        // 2026-01-01T06:30Z，台灣 1430H。
        let ms = 1_767_249_000_000;
        assert_eq!(MilTime::from_utc_ms(ms, 480).text(), "1430H");
        assert_eq!(MilTime::from_utc_ms(ms, 330).text(), "0630Z");
        assert_eq!(t("1430H").resolve(ms + 60_000), Some(ms));
        // 跨午夜：23:50Z 收到 0010A（＝前一天 23:10Z）。
        let recv = 1_767_311_400_000; // 2026-01-01T23:50Z
        assert_eq!(t("0010A").resolve(recv), Some(recv - 40 * 60_000));
        assert_eq!(MilTime::parse("2460Z"), None);
        assert_eq!(MilTime::parse("1430J"), None);
    }

    #[test]
    fn not_a_report() {
        assert_eq!(parse_report("hello"), None);
        assert_eq!(parse_report("MIST later"), None);
        assert_eq!(parse_report("9L MEDEVAC soon"), None);
        assert_eq!(parse_report("9L 1430H"), None);
        // 非 ASCII 內容不 panic，原樣保留。
        let Some(CasualtyReport::Mist(m)) = parse_report("MIST 1/1 A L|I 左腿 BLEED;R 腿|T 止血")
        else {
            panic!()
        };
        assert!(m.injuries.is_empty());
        assert_eq!(m.treatments[0].code, "止血");
        let Some(CasualtyReport::NineLine(n)) = parse_report("9L 1430H|1 12中文|2 頻道") else {
            panic!()
        };
        assert_eq!(n.location.as_deref(), Some("12中文"));
        // 截斷或亂碼不 panic。
        let full = mist_text(&sample_mist());
        for n in 0..full.len() {
            if full.is_char_boundary(n) {
                let _ = parse_report(&full[..n]);
            }
        }
    }

    #[test]
    fn tally_counts() {
        let mut b = sample_mist();
        b.precedence = Some(Precedence::Priority);
        b.transport = Some(Transport::Ambulatory);
        assert_eq!(tally(&[sample_mist(), b]), ([1, 0, 1, 0, 0], 1, 1));
    }
}
