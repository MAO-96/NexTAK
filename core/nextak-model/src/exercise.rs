//! 演練「倒地與救援」（ADR-025）：事件與精簡文字格式。
//!
//! 事件同時經 TAK Server（CoT `__nextak` detail）與 Mesh（V2 原始 detail）傳送，
//! 兩者都用同一段精簡文字，因此本模組只處理字串，不依賴 CoT 或 Mesh 型別。

/// 演練事件的 CoT 類型。
pub const EXERCISE_COT_TYPE: &str = "t-x-nx-ex";

/// 隊員狀態。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CasualtyState {
    Alive,
    Downed,
    Reviving,
    Kia,
}

impl CasualtyState {
    pub fn code(self) -> &'static str {
        match self {
            Self::Alive => "al",
            Self::Downed => "dn",
            Self::Reviving => "rv",
            Self::Kia => "ki",
        }
    }

    pub fn from_code(s: &str) -> Option<Self> {
        Some(match s {
            "al" => Self::Alive,
            "dn" => Self::Downed,
            "rv" => Self::Reviving,
            "ki" => Self::Kia,
            _ => return None,
        })
    }
}

/// 演練事件種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ExerciseAction {
    /// 隊員自己廣播目前狀態（`state` 必填）。
    Status,
    /// 救援者掃了倒地者的 QR code，開始救援（`token` 必填）。
    Revive,
    /// 裁判標記倒地（需裁判簽章）。
    Down,
    /// 裁判判定陣亡（需裁判簽章）。
    Kia,
    /// 裁判讓隊員恢復行動（需裁判簽章）。
    Restore,
    /// 任務模式（ADR-028）：裁判開始或結束任務（需裁判簽章；`deadline_s` 為結束時間）。
    Mission,
    /// 任務模式：隊員掃到目標 QR code，向裁判申請（`target_uid` 目標、`token` 為
    /// 由目標代碼、掃描者與時間算出的證明，不含目標代碼本身）。
    ///
    /// 目標 QR code 上的裁判簽章也用這個種類計算（見 [`ExerciseEvent::signing_payload`]），
    /// 只在掃描端驗證，不上網路。
    Claim,
    /// 任務模式：裁判確認目標歸屬（需裁判簽章；`token` 為得分者 uid、`points` 分數）。
    Award,
    /// 任務模式：裁判公布已歸屬目標的名稱（需裁判簽章；`name`、`points`）。
    /// 與歸屬確認分開送，兩者都放得進一個 Mesh 封包。
    Objective,
}

impl ExerciseAction {
    pub fn code(self) -> &'static str {
        match self {
            Self::Status => "st",
            Self::Revive => "rv",
            Self::Down => "dn",
            Self::Kia => "ki",
            Self::Restore => "rs",
            Self::Mission => "ms",
            Self::Claim => "cl",
            Self::Award => "aw",
            Self::Objective => "ob",
        }
    }

    pub fn from_code(s: &str) -> Option<Self> {
        Some(match s {
            "st" => Self::Status,
            "rv" => Self::Revive,
            "dn" => Self::Down,
            "ki" => Self::Kia,
            "rs" => Self::Restore,
            "ms" => Self::Mission,
            "cl" => Self::Claim,
            "aw" => Self::Award,
            "ob" => Self::Objective,
            _ => return None,
        })
    }

    /// 只有裁判能發出的事件。
    pub fn needs_referee(self) -> bool {
        matches!(
            self,
            Self::Down | Self::Kia | Self::Restore | Self::Mission | Self::Award | Self::Objective
        )
    }
}

/// 一筆演練事件。
#[derive(Debug, Clone, PartialEq)]
pub struct ExerciseEvent {
    /// 演練代碼（加入演練的 QR code 內含）。
    pub exercise_id: String,
    pub action: ExerciseAction,
    /// 對象隊員 uid。
    pub target_uid: String,
    /// 發出者 uid。
    pub actor_uid: String,
    /// `Status` 的狀態。
    pub state: Option<CasualtyState>,
    /// `Revive` 用的倒地代碼（每次倒地重新產生，只出現在倒地者的 QR code）。
    pub token: Option<String>,
    /// 發出時間，Unix 秒。
    pub at_s: i64,
    /// 裁判簽章（Ed25519，base64url）。
    pub signature: Option<String>,
    /// 任務模式：目標名稱（UTF-8 的 base64url，無補位，最多 [`MAX_NAME_B64`] 字）。
    pub name: Option<String>,
    /// 任務模式：目標分數（1–999）。
    pub points: Option<u32>,
    /// 任務模式：任務結束時間，Unix 秒（`Mission`）。
    pub deadline_s: Option<i64>,
}

/// 目標名稱編碼後的長度上限（30 位元組 UTF-8，例如 10 個中文字），含簽章仍放得進一個 Mesh 封包。
pub const MAX_NAME_B64: usize = 40;

fn safe(v: &str) -> bool {
    !v.is_empty()
        && v.len() <= 96
        && v.bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"-_.:".contains(&b))
}

impl ExerciseEvent {
    /// 欄位是否齊全且只含安全字元。
    pub fn is_valid(&self) -> bool {
        safe(&self.exercise_id)
            && safe(&self.target_uid)
            && safe(&self.actor_uid)
            && self.token.as_deref().is_none_or(safe)
            && self.signature.as_deref().is_none_or(safe)
            && self
                .name
                .as_deref()
                .is_none_or(|n| safe(n) && n.len() <= MAX_NAME_B64)
            && self.points.is_none_or(|p| (1..=999).contains(&p))
            && match self.action {
                ExerciseAction::Status => self.state.is_some(),
                ExerciseAction::Revive => self.token.is_some(),
                ExerciseAction::Mission => self.deadline_s.is_some(),
                ExerciseAction::Claim => self.token.is_some(),
                ExerciseAction::Award => self.token.is_some() && self.points.is_some(),
                ExerciseAction::Objective => self.name.is_some() && self.points.is_some(),
                _ => true,
            }
    }

    /// 裁判簽章的內容。
    ///
    /// `Claim` 的簽章是裁判印在目標 QR code 上的那一份，內容不含掃描者與時間，
    /// 任何拿到實體 QR code 的人都能出示，但無法自行偽造新的目標。
    pub fn signing_payload(&self) -> String {
        if self.action == ExerciseAction::Claim {
            return format!(
                "nx-ob|{}|{}|{}|{}|{}",
                self.exercise_id,
                self.target_uid,
                self.name.as_deref().unwrap_or(""),
                self.points.unwrap_or(1),
                self.token.as_deref().unwrap_or("")
            );
        }
        if self.action == ExerciseAction::Objective {
            return format!(
                "nx-on|{}|{}|{}|{}",
                self.exercise_id,
                self.target_uid,
                self.name.as_deref().unwrap_or(""),
                self.points.unwrap_or(1)
            );
        }
        if self.action == ExerciseAction::Award {
            return format!(
                "nx-aw|{}|{}|{}|{}|{}",
                self.exercise_id,
                self.target_uid,
                self.token.as_deref().unwrap_or(""),
                self.at_s,
                self.points.unwrap_or(1)
            );
        }
        if let Some(d) = self.deadline_s {
            return format!(
                "nx-ex|{}|{}|{}|{}|{}|{}",
                self.exercise_id,
                self.action.code(),
                self.target_uid,
                self.token.as_deref().unwrap_or(""),
                self.at_s,
                d
            );
        }
        format!(
            "nx-ex|{}|{}|{}|{}|{}",
            self.exercise_id,
            self.action.code(),
            self.target_uid,
            self.token.as_deref().unwrap_or(""),
            self.at_s
        )
    }

    /// 精簡文字（放在 `<__nextak>` 內）。
    pub fn to_detail(&self) -> String {
        let mut s = format!(
            "<ex i=\"{}\" a=\"{}\" t=\"{}\" f=\"{}\" w=\"{}\"",
            self.exercise_id,
            self.action.code(),
            self.target_uid,
            self.actor_uid,
            self.at_s
        );
        if let Some(st) = self.state {
            s.push_str(&format!(" s=\"{}\"", st.code()));
        }
        if let Some(k) = &self.token {
            s.push_str(&format!(" k=\"{k}\""));
        }
        if let Some(n) = &self.name {
            s.push_str(&format!(" n=\"{n}\""));
        }
        if let Some(p) = self.points {
            s.push_str(&format!(" p=\"{p}\""));
        }
        if let Some(d) = self.deadline_s {
            s.push_str(&format!(" d=\"{d}\""));
        }
        if let Some(g) = &self.signature {
            s.push_str(&format!(" g=\"{g}\""));
        }
        s.push_str("/>");
        s
    }

    /// 從 detail 文字找出 `<ex .../>` 並解析；格式不符或欄位不安全時回傳 None。
    pub fn from_detail(detail: &str) -> Option<Self> {
        let start = detail.find("<ex ")?;
        let rest = &detail[start + 4..];
        let end = rest.find("/>")?;
        let attrs = &rest[..end];
        let get = |name: &str| -> Option<String> {
            let key = format!(" {name}=\"");
            let padded = format!(" {attrs}");
            let i = padded.find(&key)? + key.len();
            let j = padded[i..].find('"')?;
            Some(padded[i..i + j].to_string())
        };
        let e = ExerciseEvent {
            exercise_id: get("i")?,
            action: ExerciseAction::from_code(&get("a")?)?,
            target_uid: get("t")?,
            actor_uid: get("f")?,
            state: match get("s") {
                Some(s) => Some(CasualtyState::from_code(&s)?),
                None => None,
            },
            token: get("k"),
            at_s: get("w")?.parse().ok()?,
            signature: get("g"),
            name: get("n"),
            points: match get("p") {
                Some(p) => Some(p.parse().ok()?),
                None => None,
            },
            deadline_s: match get("d") {
                Some(d) => Some(d.parse().ok()?),
                None => None,
            },
        };
        e.is_valid().then_some(e)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ev() -> ExerciseEvent {
        ExerciseEvent {
            exercise_id: "a1b2c3d4".into(),
            action: ExerciseAction::Revive,
            target_uid: "NEXTAK-0000000000000001".into(),
            actor_uid: "NEXTAK-0000000000000002".into(),
            state: None,
            token: Some("9f8e7d6c".into()),
            at_s: 1_765_900_000,
            signature: None,
            name: None,
            points: None,
            deadline_s: None,
        }
    }

    #[test]
    fn mission_and_claim_round_trip() {
        let m = ExerciseEvent {
            action: ExerciseAction::Mission,
            token: None,
            deadline_s: Some(1_765_901_800),
            signature: Some("sig".into()),
            ..ev()
        };
        assert_eq!(ExerciseEvent::from_detail(&m.to_detail()), Some(m.clone()));
        assert!(m.signing_payload().ends_with("|1765900000|1765901800"));
        let c = ExerciseEvent {
            action: ExerciseAction::Claim,
            target_uid: "ob12ab".into(),
            name: Some("5qmf5a-G6LOH5paZ".into()),
            points: Some(10),
            signature: Some("sig".into()),
            ..ev()
        };
        assert_eq!(ExerciseEvent::from_detail(&c.to_detail()), Some(c.clone()));
        assert_eq!(
            c.signing_payload(),
            "nx-ob|a1b2c3d4|ob12ab|5qmf5a-G6LOH5paZ|10|9f8e7d6c"
        );
        let other_scanner = ExerciseEvent {
            actor_uid: "NEXTAK-0000000000000009".into(),
            at_s: 1,
            ..c.clone()
        };
        assert_eq!(other_scanner.signing_payload(), c.signing_payload());
        assert!(!ExerciseEvent {
            token: None,
            ..c.clone()
        }
        .is_valid());
        assert!(!ExerciseEvent {
            points: Some(0),
            ..c
        }
        .is_valid());

        let aw = ExerciseEvent {
            action: ExerciseAction::Award,
            target_uid: "ob12ab".into(),
            token: Some("NEXTAK-0000000000000009".into()),
            name: Some("5qmf5a-G6LOH5paZ".into()),
            points: Some(10),
            signature: Some("sig".into()),
            ..ev()
        };
        assert!(aw.action.needs_referee());
        assert_eq!(
            ExerciseEvent::from_detail(&aw.to_detail()),
            Some(aw.clone())
        );
        assert!(aw
            .signing_payload()
            .contains("nx-aw|a1b2c3d4|ob12ab|NEXTAK-0000000000000009|1765900000|10"));
        let ob = ExerciseEvent {
            action: ExerciseAction::Objective,
            token: None,
            ..aw.clone()
        };
        assert!(ob.is_valid() && ob.action.needs_referee());
        assert_eq!(
            ob.signing_payload(),
            "nx-on|a1b2c3d4|ob12ab|5qmf5a-G6LOH5paZ|10"
        );
        assert_eq!(ExerciseEvent::from_detail(&ob.to_detail()), Some(ob));
        assert!(!ExerciseEvent { points: None, ..aw }.is_valid());
    }

    #[test]
    fn detail_round_trip() {
        let e = ev();
        let d = format!("<__nextak>{}</__nextak>", e.to_detail());
        assert_eq!(ExerciseEvent::from_detail(&d), Some(e.clone()));

        let st = ExerciseEvent {
            action: ExerciseAction::Status,
            state: Some(CasualtyState::Kia),
            token: None,
            signature: Some("abc-_123".into()),
            ..e
        };
        assert_eq!(ExerciseEvent::from_detail(&st.to_detail()), Some(st));
    }

    #[test]
    fn rejects_bad_input() {
        assert!(ExerciseEvent::from_detail("<ex i=\"x\"/>").is_none());
        let mut e = ev();
        e.target_uid = "a\"b".into();
        assert!(!e.is_valid());
        let mut e = ev();
        e.token = None;
        assert!(!e.is_valid(), "救援需要倒地代碼");
        let d = ev().to_detail().replace("a=\"rv\"", "a=\"zz\"");
        assert!(ExerciseEvent::from_detail(&d).is_none());
    }

    #[test]
    fn signing_payload_is_stable() {
        assert_eq!(
            ev().signing_payload(),
            "nx-ex|a1b2c3d4|rv|NEXTAK-0000000000000001|9f8e7d6c|1765900000"
        );
        assert!(ExerciseAction::Kia.needs_referee());
        assert!(!ExerciseAction::Revive.needs_referee());
    }
}
