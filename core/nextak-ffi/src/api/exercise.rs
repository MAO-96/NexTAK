//! 演練「倒地與救援」（ADR-025）：事件型別與裁判簽章。
//! 事件經 [`crate::api::tak::tak_send_exercise`] 與 [`crate::api::mesh::mesh_exercise_packets`] 送出。

use nextak_model::exercise::{CasualtyState, ExerciseAction, ExerciseEvent};
use nextak_tak::exercise as ex;

/// 隊員狀態。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CasualtyStateDto {
    Alive,
    Downed,
    Reviving,
    Kia,
}

/// 演練事件種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ExerciseActionDto {
    /// 隊員廣播自己的狀態（`state`）。
    Status,
    /// 救援者掃了倒地者的 QR code（`token`）。
    Revive,
    /// 裁判標記倒地（需簽章）。
    Down,
    /// 裁判判定陣亡（需簽章）。
    Kia,
    /// 裁判讓隊員恢復行動（需簽章）。
    Restore,
    /// 任務模式：裁判開始或結束任務（需簽章，`deadline_s`）。
    Mission,
    /// 任務模式：掃到目標，向裁判申請（`token` 為 [`exercise_claim_proof`]）。
    /// 也用於驗證目標 QR code 上的裁判簽章（`token` 為目標代碼）。
    Claim,
    /// 任務模式：裁判確認目標歸屬（需簽章；`token` 得分者、`points` 分數）。
    Award,
    /// 任務模式：裁判公布已歸屬目標的名稱（需簽章；`name`、`points`）。
    Objective,
}

/// 演練事件。
#[derive(Debug, Clone, PartialEq)]
pub struct ExerciseEventDto {
    pub exercise_id: String,
    pub action: ExerciseActionDto,
    pub target_uid: String,
    pub actor_uid: String,
    pub state: Option<CasualtyStateDto>,
    pub token: Option<String>,
    /// Unix 秒。
    pub at_s: i64,
    pub signature: Option<String>,
    /// 任務目標名稱（UTF-8 的 base64url，無補位）。
    pub name: Option<String>,
    pub points: Option<u32>,
    /// 任務結束時間，Unix 秒。
    pub deadline_s: Option<i64>,
}

/// 裁判金鑰（base64url）。私鑰只留在裁判裝置。
#[derive(Debug, Clone, PartialEq)]
pub struct RefereeKeyDto {
    pub private_key: String,
    pub public_key: String,
}

impl From<CasualtyState> for CasualtyStateDto {
    fn from(s: CasualtyState) -> Self {
        match s {
            CasualtyState::Alive => Self::Alive,
            CasualtyState::Downed => Self::Downed,
            CasualtyState::Reviving => Self::Reviving,
            CasualtyState::Kia => Self::Kia,
        }
    }
}

impl From<CasualtyStateDto> for CasualtyState {
    fn from(s: CasualtyStateDto) -> Self {
        match s {
            CasualtyStateDto::Alive => Self::Alive,
            CasualtyStateDto::Downed => Self::Downed,
            CasualtyStateDto::Reviving => Self::Reviving,
            CasualtyStateDto::Kia => Self::Kia,
        }
    }
}

impl From<ExerciseAction> for ExerciseActionDto {
    fn from(a: ExerciseAction) -> Self {
        match a {
            ExerciseAction::Status => Self::Status,
            ExerciseAction::Revive => Self::Revive,
            ExerciseAction::Down => Self::Down,
            ExerciseAction::Kia => Self::Kia,
            ExerciseAction::Restore => Self::Restore,
            ExerciseAction::Mission => Self::Mission,
            ExerciseAction::Claim => Self::Claim,
            ExerciseAction::Award => Self::Award,
            ExerciseAction::Objective => Self::Objective,
        }
    }
}

impl From<ExerciseActionDto> for ExerciseAction {
    fn from(a: ExerciseActionDto) -> Self {
        match a {
            ExerciseActionDto::Status => Self::Status,
            ExerciseActionDto::Revive => Self::Revive,
            ExerciseActionDto::Down => Self::Down,
            ExerciseActionDto::Kia => Self::Kia,
            ExerciseActionDto::Restore => Self::Restore,
            ExerciseActionDto::Mission => Self::Mission,
            ExerciseActionDto::Claim => Self::Claim,
            ExerciseActionDto::Award => Self::Award,
            ExerciseActionDto::Objective => Self::Objective,
        }
    }
}

impl From<ExerciseEvent> for ExerciseEventDto {
    fn from(e: ExerciseEvent) -> Self {
        Self {
            exercise_id: e.exercise_id,
            action: e.action.into(),
            target_uid: e.target_uid,
            actor_uid: e.actor_uid,
            state: e.state.map(Into::into),
            token: e.token,
            at_s: e.at_s,
            signature: e.signature,
            name: e.name,
            points: e.points,
            deadline_s: e.deadline_s,
        }
    }
}

impl From<ExerciseEventDto> for ExerciseEvent {
    fn from(e: ExerciseEventDto) -> Self {
        Self {
            exercise_id: e.exercise_id,
            action: e.action.into(),
            target_uid: e.target_uid,
            actor_uid: e.actor_uid,
            state: e.state.map(Into::into),
            token: e.token,
            at_s: e.at_s,
            signature: e.signature,
            name: e.name,
            points: e.points,
            deadline_s: e.deadline_s,
        }
    }
}

fn eerr(e: nextak_tak::CotError) -> anyhow::Error {
    anyhow::anyhow!("{}: {}", e.code(), e)
}

/// 產生新的裁判金鑰。
#[flutter_rust_bridge::frb(sync)]
pub fn exercise_referee_keygen() -> anyhow::Result<RefereeKeyDto> {
    let (private_key, public_key) = ex::referee_keygen().map_err(eerr)?;
    Ok(RefereeKeyDto {
        private_key,
        public_key,
    })
}

/// 以裁判私鑰簽章。
#[flutter_rust_bridge::frb(sync)]
pub fn exercise_sign(
    private_key: String,
    event: ExerciseEventDto,
) -> anyhow::Result<ExerciseEventDto> {
    let mut e: ExerciseEvent = event.into();
    ex::referee_sign(&private_key, &mut e).map_err(eerr)?;
    Ok(e.into())
}

/// 任務模式取得目標的證明（ADR-028）。
#[flutter_rust_bridge::frb(sync)]
pub fn exercise_claim_proof(token: String, actor_uid: String, at_s: i64) -> String {
    ex::claim_proof(&token, &actor_uid, at_s)
}

/// 檢查裁判簽章。
#[flutter_rust_bridge::frb(sync)]
pub fn exercise_verify(public_key: String, event: ExerciseEventDto) -> bool {
    ex::referee_verify(&public_key, &event.into())
}

/// 事件欄位是否齊全且只含安全字元（送出前檢查）。
#[flutter_rust_bridge::frb(sync)]
pub fn exercise_event_valid(event: ExerciseEventDto) -> bool {
    ExerciseEvent::from(event).is_valid()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sign_and_verify() {
        let k = exercise_referee_keygen().unwrap();
        let e = ExerciseEventDto {
            exercise_id: "a1b2c3d4".into(),
            action: ExerciseActionDto::Restore,
            target_uid: "NEXTAK-1".into(),
            actor_uid: "NEXTAK-9".into(),
            state: None,
            token: None,
            at_s: 1_765_900_000,
            signature: None,
            name: None,
            points: None,
            deadline_s: None,
        };
        assert!(exercise_event_valid(e.clone()));
        let signed = exercise_sign(k.private_key.clone(), e.clone()).unwrap();
        assert!(exercise_verify(k.public_key.clone(), signed.clone()));
        assert!(!exercise_verify(k.public_key, e));
        let err = exercise_sign("x".into(), signed).unwrap_err().to_string();
        assert!(err.starts_with("COT_INVALID_VALUE"), "{err}");
    }
}
