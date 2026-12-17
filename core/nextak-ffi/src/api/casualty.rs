//! 傷患回報（ADR-012，ROADMAP 1.2）：MIST、9-Line 的標準文字產生與解析。

use anyhow::anyhow;
use nextak_model::casualty::{
    self as c, Avpu, Breathing, CasualtyReport, Injury, MilTime, Mist, NineLine, Precedence, Side,
    Site, Transport, Treatment, Vitals,
};

/// 後送等級（9-Line 第 3 行 A–E）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PrecedenceDto {
    Urgent,
    UrgentSurgical,
    Priority,
    Routine,
    Convenience,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TransportDto {
    Litter,
    Ambulatory,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SideDto {
    Left,
    Right,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AvpuDto {
    Alert,
    Voice,
    Pain,
    Unresponsive,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BreathingDto {
    Normal,
    Labored,
    Absent,
}

/// 軍用時間：一天中的分鐘數與時區字母。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MilTimeDto {
    pub minutes: u16,
    pub zone: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SiteDto {
    pub side: Option<SideDto>,
    pub region: String,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct InjuryDto {
    pub site: SiteDto,
    pub kinds: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TreatmentDto {
    pub code: String,
    pub site: Option<SiteDto>,
    pub time: Option<MilTimeDto>,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct VitalsDto {
    pub avpu: Option<AvpuDto>,
    pub breathing: Option<BreathingDto>,
    pub rr: Option<u16>,
    pub radial: Option<bool>,
    pub hr: Option<u16>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MistDto {
    pub seq: u16,
    pub total: u16,
    pub precedence: Option<PrecedenceDto>,
    pub transport: Option<TransportDto>,
    pub mechanisms: Vec<String>,
    pub injuries: Vec<InjuryDto>,
    pub vitals: VitalsDto,
    pub treatments: Vec<TreatmentDto>,
    pub remarks: String,
    pub update: bool,
    /// 拆成兩則時為 `a` 或 `b`。
    pub part: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NineLineDto {
    pub time: MilTimeDto,
    pub update: bool,
    pub location: Option<String>,
    pub frequency: Option<String>,
    pub callsign: Option<String>,
    /// 各等級人數（A–E，5 個）。
    pub by_precedence: Vec<u16>,
    /// 特殊裝備代碼（A–D）。
    pub equipment: String,
    pub litter: u16,
    pub ambulatory: u16,
    pub security: Option<String>,
    pub marking: Option<String>,
    /// 身分類別人數（A–E，5 個）。
    pub nationality: Vec<u16>,
    pub line9: Option<String>,
}

/// 解析結果：三者恰有一個。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CasualtyReportDto {
    pub mist: Option<MistDto>,
    pub nine_line: Option<NineLineDto>,
    /// 撤回某時間建立的 9-Line。
    pub cancel: Option<MilTimeDto>,
}

macro_rules! mirror {
    ($a:ident, $b:ident, $($v:ident),+) => {
        impl From<$a> for $b {
            fn from(x: $a) -> Self {
                match x { $($a::$v => $b::$v),+ }
            }
        }
        impl From<$b> for $a {
            fn from(x: $b) -> Self {
                match x { $($b::$v => $a::$v),+ }
            }
        }
    };
}

mirror!(
    Precedence,
    PrecedenceDto,
    Urgent,
    UrgentSurgical,
    Priority,
    Routine,
    Convenience
);
mirror!(Transport, TransportDto, Litter, Ambulatory);
mirror!(Side, SideDto, Left, Right);
mirror!(Avpu, AvpuDto, Alert, Voice, Pain, Unresponsive);
mirror!(Breathing, BreathingDto, Normal, Labored, Absent);

impl From<MilTime> for MilTimeDto {
    fn from(t: MilTime) -> Self {
        MilTimeDto {
            minutes: t.minutes,
            zone: t.zone.to_string(),
        }
    }
}

impl MilTimeDto {
    fn model(&self) -> anyhow::Result<MilTime> {
        let zone = self.zone.chars().next().unwrap_or('Z');
        if self.minutes >= 1440 || MilTime::zone_offset_hours(zone).is_none() {
            return Err(anyhow!("CASUALTY_BAD_TIME"));
        }
        Ok(MilTime {
            minutes: self.minutes,
            zone,
        })
    }
}

impl From<Site> for SiteDto {
    fn from(s: Site) -> Self {
        SiteDto {
            side: s.side.map(Into::into),
            region: s.region,
        }
    }
}

impl From<SiteDto> for Site {
    fn from(s: SiteDto) -> Self {
        Site {
            side: s.side.map(Into::into),
            region: s.region,
        }
    }
}

impl From<Mist> for MistDto {
    fn from(m: Mist) -> Self {
        MistDto {
            seq: m.seq,
            total: m.total,
            precedence: m.precedence.map(Into::into),
            transport: m.transport.map(Into::into),
            mechanisms: m.mechanisms,
            injuries: m
                .injuries
                .into_iter()
                .map(|i| InjuryDto {
                    site: i.site.into(),
                    kinds: i.kinds,
                })
                .collect(),
            vitals: VitalsDto {
                avpu: m.vitals.avpu.map(Into::into),
                breathing: m.vitals.breathing.map(Into::into),
                rr: m.vitals.rr,
                radial: m.vitals.radial,
                hr: m.vitals.hr,
            },
            treatments: m
                .treatments
                .into_iter()
                .map(|t| TreatmentDto {
                    code: t.code,
                    site: t.site.map(Into::into),
                    time: t.time.map(Into::into),
                })
                .collect(),
            remarks: m.remarks,
            update: m.update,
            part: m.part.map(String::from),
        }
    }
}

impl MistDto {
    fn model(self) -> anyhow::Result<Mist> {
        Ok(Mist {
            seq: self.seq,
            total: self.total,
            precedence: self.precedence.map(Into::into),
            transport: self.transport.map(Into::into),
            mechanisms: self.mechanisms,
            injuries: self
                .injuries
                .into_iter()
                .map(|i| Injury {
                    site: i.site.into(),
                    kinds: i.kinds,
                })
                .collect(),
            vitals: Vitals {
                avpu: self.vitals.avpu.map(Into::into),
                breathing: self.vitals.breathing.map(Into::into),
                rr: self.vitals.rr,
                radial: self.vitals.radial,
                hr: self.vitals.hr,
            },
            treatments: self
                .treatments
                .into_iter()
                .map(|t| {
                    Ok(Treatment {
                        code: t.code,
                        site: t.site.map(Into::into),
                        time: t.time.map(|x| x.model()).transpose()?,
                    })
                })
                .collect::<anyhow::Result<_>>()?,
            remarks: self.remarks,
            update: self.update,
            part: self.part.and_then(|p| p.chars().next()),
        })
    }
}

fn counts(v: &[u16]) -> [u16; 5] {
    let mut out = [0; 5];
    for (o, n) in out.iter_mut().zip(v) {
        *o = *n;
    }
    out
}

impl From<NineLine> for NineLineDto {
    fn from(n: NineLine) -> Self {
        NineLineDto {
            time: n.time.into(),
            update: n.update,
            location: n.location,
            frequency: n.frequency,
            callsign: n.callsign,
            by_precedence: n.by_precedence.to_vec(),
            equipment: n.equipment.into_iter().collect(),
            litter: n.litter,
            ambulatory: n.ambulatory,
            security: n.security,
            marking: n.marking,
            nationality: n.nationality.to_vec(),
            line9: n.line9,
        }
    }
}

impl NineLineDto {
    fn model(self) -> anyhow::Result<NineLine> {
        Ok(NineLine {
            time: self.time.model()?,
            update: self.update,
            location: self.location,
            frequency: self.frequency,
            callsign: self.callsign,
            by_precedence: counts(&self.by_precedence),
            equipment: self.equipment.chars().collect(),
            litter: self.litter,
            ambulatory: self.ambulatory,
            security: self.security,
            marking: self.marking,
            nationality: counts(&self.nationality),
            line9: self.line9,
        })
    }
}

/// MIST 多行文字（TAK 聊天）。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_mist_text(mist: MistDto) -> anyhow::Result<String> {
    Ok(c::mist_text(&mist.model()?))
}

/// MIST Mesh 精簡格式，一或兩則；拆了仍超過 200 位元組時錯誤碼 `CASUALTY_TOO_LONG`。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_mist_compact(mist: MistDto) -> anyhow::Result<Vec<String>> {
    c::mist_compact(&mist.model()?).map_err(|_| anyhow!("CASUALTY_TOO_LONG"))
}

/// 9-Line 多行文字（TAK 聊天）。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_nine_line_text(nine_line: NineLineDto) -> anyhow::Result<String> {
    Ok(c::nine_line_text(&nine_line.model()?))
}

/// 9-Line Mesh 精簡格式；超過 200 位元組時錯誤碼 `CASUALTY_TOO_LONG`。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_nine_line_compact(nine_line: NineLineDto) -> anyhow::Result<String> {
    c::nine_line_compact(&nine_line.model()?).map_err(|_| anyhow!("CASUALTY_TOO_LONG"))
}

/// 撤回 9-Line 的文字。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_cancel_text(time: MilTimeDto) -> anyhow::Result<String> {
    Ok(c::cancel_text(time.model()?))
}

/// 解析聊天文字；不是傷患回報時為 None。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_parse(text: String) -> Option<CasualtyReportDto> {
    Some(match c::parse_report(&text)? {
        CasualtyReport::Mist(m) => CasualtyReportDto {
            mist: Some(m.into()),
            nine_line: None,
            cancel: None,
        },
        CasualtyReport::NineLine(n) => CasualtyReportDto {
            mist: None,
            nine_line: Some(n.into()),
            cancel: None,
        },
        CasualtyReport::Cancel(t) => CasualtyReportDto {
            mist: None,
            nine_line: None,
            cancel: Some(t.into()),
        },
    })
}

/// 合併拆成兩則的 MIST。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_merge_parts(a: MistDto, b: MistDto) -> anyhow::Result<MistDto> {
    Ok(c::merge_mist_parts(&a.model()?, &b.model()?).into())
}

/// 現在時間的軍用時間；`offset_minutes` 為送出端時區（不是整點時改用 Z）。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_time(utc_ms: i64, offset_minutes: i32) -> MilTimeDto {
    MilTime::from_utc_ms(utc_ms, offset_minutes).into()
}

/// 推定軍用時間的實際時間（UTC 毫秒），取最接近收到時間的那一天。
#[flutter_rust_bridge::frb(sync)]
pub fn casualty_time_resolve(time: MilTimeDto, received_ms: i64) -> Option<i64> {
    time.model().ok()?.resolve(received_ms)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dto_round_trip() {
        let mist = MistDto {
            seq: 1,
            total: 1,
            precedence: Some(PrecedenceDto::Urgent),
            transport: Some(TransportDto::Litter),
            mechanisms: vec!["BLAST".into()],
            injuries: vec![InjuryDto {
                site: SiteDto {
                    side: Some(SideDto::Right),
                    region: "LEG".into(),
                },
                kinds: vec!["AMP".into()],
            }],
            vitals: VitalsDto {
                avpu: Some(AvpuDto::Pain),
                ..Default::default()
            },
            treatments: vec![TreatmentDto {
                code: "TQ".into(),
                site: Some(SiteDto {
                    side: Some(SideDto::Right),
                    region: "THIGH".into(),
                }),
                time: Some(casualty_time(1_767_249_000_000, 480)),
            }],
            remarks: String::new(),
            update: false,
            part: None,
        };
        let text = casualty_mist_text(mist.clone()).unwrap();
        assert_eq!(
            text,
            "MIST 1/1 A L\nM BLAST\nI R LEG AMP\nS AVPU P\nT TQ R THIGH 1430H"
        );
        assert_eq!(casualty_parse(text).unwrap().mist, Some(mist.clone()));
        let compact = casualty_mist_compact(mist).unwrap();
        assert_eq!(
            compact,
            vec!["MIST 1/1 A L|M BLAST|I RLEG AMP|S P|T TQ RTHIGH 1430H"]
        );

        let t = casualty_time(1_767_249_000_000, 0);
        let n = NineLineDto {
            time: t.clone(),
            update: false,
            location: Some("51R UH 12345 67890".into()),
            frequency: None,
            callsign: Some("MEDIC1".into()),
            by_precedence: vec![1, 0, 0, 0, 0],
            equipment: "A".into(),
            litter: 1,
            ambulatory: 0,
            security: Some("N".into()),
            marking: None,
            nationality: vec![1, 0, 0, 0, 0],
            line9: None,
        };
        let parsed = casualty_parse(casualty_nine_line_compact(n.clone()).unwrap()).unwrap();
        assert_eq!(parsed.nine_line, Some(n.clone()));
        assert_eq!(
            casualty_parse(casualty_cancel_text(t.clone()).unwrap())
                .unwrap()
                .cancel,
            Some(t.clone())
        );
        assert_eq!(
            casualty_time_resolve(t, 1_767_249_000_000 + 1000),
            Some(1_767_249_000_000)
        );
        assert!(casualty_parse("hello".into()).is_none());
        assert_eq!(
            casualty_cancel_text(MilTimeDto {
                minutes: 0,
                zone: "J".into()
            })
            .unwrap_err()
            .to_string(),
            "CASUALTY_BAD_TIME"
        );
    }
}
