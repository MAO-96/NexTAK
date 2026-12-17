//! 演練「倒地與救援」事件 ↔ CoT（ADR-025），以及裁判簽章。
//!
//! CoT 類型 [`EXERCISE_COT_TYPE`]，座標固定 0,0（不是地圖物件），detail 為
//! `<__nextak><ex …/></__nextak>`。裁判事件以 Ed25519 簽章，公鑰放在加入演練的 QR code。

use chrono::{DateTime, Utc};
use nextak_model::exercise::{ExerciseEvent, EXERCISE_COT_TYPE};
use ring::rand::SystemRandom;
use ring::signature::{Ed25519KeyPair, KeyPair, UnparsedPublicKey, ED25519};

use crate::cot::{CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;
use crate::marker::HOW_HUMAN;

/// 事件有效期限（秒）：只是通知，不需要長留在 TAK Server。
const STALE_SECONDS: i64 = 120;

/// 演練事件 → CoT。`uid` 為這則通知自己的識別碼。
pub fn exercise_to_cot(uid: &str, e: &ExerciseEvent) -> Result<CotEvent, CotError> {
    if !e.is_valid() {
        return Err(CotError::InvalidValue {
            name: "exercise",
            value: e.to_detail(),
        });
    }
    let time = DateTime::<Utc>::from_timestamp(e.at_s, 0).ok_or(CotError::InvalidValue {
        name: "time",
        value: e.at_s.to_string(),
    })?;
    Ok(CotEvent {
        version: "2.0".into(),
        uid: uid.into(),
        cot_type: EXERCISE_COT_TYPE.into(),
        how: HOW_HUMAN.into(),
        time,
        start: time,
        stale: time + chrono::Duration::seconds(STALE_SECONDS),
        point: CotPoint {
            lat: 0.0,
            lon: 0.0,
            hae: 0.0,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: format!("<__nextak>{}</__nextak>", e.to_detail()),
    })
}

/// CoT → 演練事件；不是演練事件時回傳 None。
pub fn cot_exercise(e: &CotEvent) -> Option<ExerciseEvent> {
    if e.cot_type != EXERCISE_COT_TYPE {
        return None;
    }
    ExerciseEvent::from_detail(&e.detail_xml)
}

const B64: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

/// base64url（無補齊）。
pub fn b64url_encode(data: &[u8]) -> String {
    let mut out = String::with_capacity(data.len().div_ceil(3) * 4);
    for chunk in data.chunks(3) {
        let n = chunk
            .iter()
            .enumerate()
            .fold(0u32, |acc, (i, &b)| acc | (u32::from(b) << (16 - 8 * i)));
        for i in 0..=chunk.len() {
            out.push(B64[((n >> (18 - 6 * i)) & 63) as usize] as char);
        }
    }
    out
}

/// base64url（無補齊）解碼；含其他字元時回傳 None。
pub fn b64url_decode(s: &str) -> Option<Vec<u8>> {
    let mut out = Vec::with_capacity(s.len() * 3 / 4);
    let (mut acc, mut bits) = (0u32, 0u32);
    for c in s.bytes() {
        let v = B64.iter().position(|&x| x == c)? as u32;
        acc = (acc << 6) | v;
        bits += 6;
        if bits >= 8 {
            bits -= 8;
            out.push((acc >> bits) as u8);
            acc &= (1 << bits) - 1;
        }
    }
    Some(out)
}

/// 任務模式（ADR-028）取得目標的證明：SHA-256(目標代碼|掃描者|時間) 前 8 位元組的十六進位。
/// 裁判用自己保存的目標代碼重算比對；其他人看到證明也無法改成自己的名字。
pub fn claim_proof(token: &str, actor_uid: &str, at_s: i64) -> String {
    let d = ring::digest::digest(
        &ring::digest::SHA256,
        format!("nx-cl|{token}|{actor_uid}|{at_s}").as_bytes(),
    );
    d.as_ref()[..8].iter().map(|b| format!("{b:02x}")).collect()
}

/// 裁判金鑰：產生新的 Ed25519 金鑰，回傳 (私鑰 PKCS#8, 公鑰)，皆為 base64url。
pub fn referee_keygen() -> Result<(String, String), CotError> {
    let rng = SystemRandom::new();
    let pkcs8 = Ed25519KeyPair::generate_pkcs8(&rng).map_err(|_| CotError::InvalidValue {
        name: "key",
        value: "generate".into(),
    })?;
    let pair = load(&b64url_encode(pkcs8.as_ref()))?;
    Ok((
        b64url_encode(pkcs8.as_ref()),
        b64url_encode(pair.public_key().as_ref()),
    ))
}

fn load(private_key: &str) -> Result<Ed25519KeyPair, CotError> {
    let bad = || CotError::InvalidValue {
        name: "key",
        value: "referee private key".into(),
    };
    let der = b64url_decode(private_key).ok_or_else(bad)?;
    Ed25519KeyPair::from_pkcs8_maybe_unchecked(&der).map_err(|_| bad())
}

/// 以裁判私鑰簽章，填入 `signature`。
pub fn referee_sign(private_key: &str, e: &mut ExerciseEvent) -> Result<(), CotError> {
    let pair = load(private_key)?;
    e.signature = None;
    let sig = pair.sign(e.signing_payload().as_bytes());
    e.signature = Some(b64url_encode(sig.as_ref()));
    Ok(())
}

/// 檢查裁判簽章。
pub fn referee_verify(public_key: &str, e: &ExerciseEvent) -> bool {
    let (Some(pk), Some(sig)) = (
        b64url_decode(public_key),
        e.signature.as_deref().and_then(b64url_decode),
    ) else {
        return false;
    };
    UnparsedPublicKey::new(&ED25519, pk)
        .verify(e.signing_payload().as_bytes(), &sig)
        .is_ok()
}

#[cfg(test)]
mod tests {
    use super::*;
    use nextak_model::exercise::{CasualtyState, ExerciseAction};

    fn ev(action: ExerciseAction) -> ExerciseEvent {
        ExerciseEvent {
            exercise_id: "a1b2c3d4".into(),
            action,
            target_uid: "NEXTAK-0000000000000001".into(),
            actor_uid: "NEXTAK-0000000000000009".into(),
            state: (action == ExerciseAction::Status).then_some(CasualtyState::Downed),
            token: None,
            at_s: 1_765_900_000,
            signature: None,
            name: None,
            points: None,
            deadline_s: None,
        }
    }

    #[test]
    fn base64url_round_trip() {
        for n in 0..70u8 {
            let data: Vec<u8> = (0..n).map(|i| i.wrapping_mul(37)).collect();
            assert_eq!(b64url_decode(&b64url_encode(&data)).unwrap(), data);
        }
        assert_eq!(b64url_encode(b"foob"), "Zm9vYg");
        assert!(b64url_decode("a+b").is_none());
    }

    #[test]
    fn cot_round_trip_and_ignores_others() {
        let e = ev(ExerciseAction::Status);
        let cot = exercise_to_cot("NEXTAK-EX-1", &e).unwrap();
        let back = CotEvent::from_xml(&cot.to_xml()).unwrap();
        assert_eq!(back.cot_type, EXERCISE_COT_TYPE);
        assert_eq!(cot_exercise(&back), Some(e));
        let mut other = back.clone();
        other.cot_type = "a-f-G".into();
        assert_eq!(cot_exercise(&other), None);
    }

    #[test]
    fn referee_signature() {
        let (sk, pk) = referee_keygen().unwrap();
        let mut e = ev(ExerciseAction::Kia);
        referee_sign(&sk, &mut e).unwrap();
        assert!(e.is_valid());
        assert!(referee_verify(&pk, &e));
        // 走過 CoT 仍可驗證。
        let back =
            cot_exercise(&CotEvent::from_xml(&exercise_to_cot("u", &e).unwrap().to_xml()).unwrap())
                .unwrap();
        assert!(referee_verify(&pk, &back));

        let mut forged = e.clone();
        forged.target_uid = "NEXTAK-0000000000000002".into();
        assert!(!referee_verify(&pk, &forged), "改對象後簽章失效");
        let (_, other_pk) = referee_keygen().unwrap();
        assert!(!referee_verify(&other_pk, &e));
        let mut unsigned = e;
        unsigned.signature = None;
        assert!(!referee_verify(&pk, &unsigned));
        assert!(referee_sign("bad", &mut ev(ExerciseAction::Kia)).is_err());
    }

    #[test]
    fn claim_proof_binds_actor_and_time() {
        let p = claim_proof("abc123", "NEXTAK-1", 100);
        assert_eq!(p.len(), 16);
        assert_eq!(p, claim_proof("abc123", "NEXTAK-1", 100));
        assert_ne!(p, claim_proof("abc123", "NEXTAK-2", 100));
        assert_ne!(p, claim_proof("abc123", "NEXTAK-1", 99));
    }
}
