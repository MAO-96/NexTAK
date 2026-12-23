//! 自助場次的端對端加密（docs/ROOM-SERVER.md §8）。
//!
//! 場次金鑰由開場者的手機產生，只放在邀請連結的 `#` 之後，不經過伺服器。
//! - 內容：每位成員各用一把由場次金鑰導出的金鑰（HKDF-SHA256），AES-256-GCM、隨機 nonce。
//!   收件範圍與 `key` 放在附加驗證資料，伺服器不能把私訊改標成公開訊息。
//! - 附件：每個檔案各用一把隨機金鑰，金鑰放在聊天訊息裡。
//! - 公開場次的加入申請：以 X25519 把邀請包給申請者。
//!
//! 限制：所有成員共用同一把場次金鑰，寄件者身分由伺服器填寫，因此無法防止「伺服器與某位
//! 成員串通」冒充他人；移除成員後不更換金鑰，靠撤銷入場資格擋住後續內容。公開場次的申請
//! 經伺服器交換公鑰，只能防止旁觀，不能防止伺服器主動掉包；需要完整保護時請直接傳連結。

use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;
use ring::aead::{Aad, LessSafeKey, Nonce, UnboundKey, AES_256_GCM, NONCE_LEN};
use ring::hkdf::{Salt, HKDF_SHA256};
use ring::rand::{SecureRandom, SystemRandom};
use x25519_dalek::{PublicKey, StaticSecret};

use crate::wire::To;

pub const KEY_LEN: usize = 32;

/// 解不開：金鑰不符、內容被改過或格式不對。
#[derive(Debug, Clone, Copy, PartialEq, Eq, thiserror::Error)]
#[error("SEAL_INVALID")]
pub struct SealError;

/// 場次金鑰。
#[derive(Clone, PartialEq, Eq)]
pub struct SessionKey([u8; KEY_LEN]);

impl std::fmt::Debug for SessionKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("SessionKey(…)")
    }
}

fn random<const N: usize>() -> [u8; N] {
    let mut b = [0u8; N];
    // 系統亂數失敗時不可退回可預測的值，直接中止。
    SystemRandom::new().fill(&mut b).expect("系統亂數不可用");
    b
}

fn derive(secret: &[u8], salt: &[u8], info: &[&[u8]]) -> [u8; KEY_LEN] {
    let mut out = [0u8; KEY_LEN];
    Salt::new(HKDF_SHA256, salt)
        .extract(secret)
        .expand(info, HKDF_SHA256)
        .and_then(|okm| okm.fill(&mut out))
        .expect("輸出長度固定為 32");
    out
}

fn cipher(key: &[u8; KEY_LEN]) -> LessSafeKey {
    LessSafeKey::new(UnboundKey::new(&AES_256_GCM, key).expect("金鑰長度固定為 32"))
}

/// 輸出 `nonce ‖ 密文 ‖ 標籤`。
fn encrypt(key: &[u8; KEY_LEN], aad: &[u8], plain: &[u8]) -> Vec<u8> {
    let nonce: [u8; NONCE_LEN] = random();
    let mut body = plain.to_vec();
    cipher(key)
        .seal_in_place_append_tag(
            Nonce::assume_unique_for_key(nonce),
            Aad::from(aad),
            &mut body,
        )
        .expect("內容長度遠小於 AES-GCM 上限");
    let mut out = nonce.to_vec();
    out.append(&mut body);
    out
}

fn decrypt(key: &[u8; KEY_LEN], aad: &[u8], sealed: &[u8]) -> Result<Vec<u8>, SealError> {
    let (nonce, body) = sealed.split_at_checked(NONCE_LEN).ok_or(SealError)?;
    let nonce = Nonce::try_assume_unique_for_key(nonce).map_err(|_| SealError)?;
    let mut body = body.to_vec();
    let n = cipher(key)
        .open_in_place(nonce, Aad::from(aad), &mut body)
        .map_err(|_| SealError)?
        .len();
    body.truncate(n);
    Ok(body)
}

fn decode(s: &str) -> Result<Vec<u8>, SealError> {
    URL_SAFE_NO_PAD.decode(s).map_err(|_| SealError)
}

fn text(b: Vec<u8>) -> Result<String, SealError> {
    String::from_utf8(b).map_err(|_| SealError)
}

/// 附加驗證資料：收件範圍與 `key`。以長度分隔，不同組合不會得到相同內容。
fn scope(to: &To, key: Option<&str>) -> Vec<u8> {
    let (kind, id) = match to {
        To::Faction { id } => ("faction", id.as_deref().unwrap_or("")),
        To::Member { id } => ("member", id.as_str()),
        To::Organizers => ("organizers", ""),
        To::Room => ("room", ""),
    };
    let mut out = Vec::new();
    for part in [kind, id, key.unwrap_or("")] {
        out.extend_from_slice(&(part.len() as u32).to_be_bytes());
        out.extend_from_slice(part.as_bytes());
    }
    out
}

impl SessionKey {
    pub fn generate() -> Self {
        Self(random())
    }

    pub fn parse(s: &str) -> Result<Self, SealError> {
        Ok(Self(decode(s)?.try_into().map_err(|_| SealError)?))
    }

    pub fn encode(&self) -> String {
        URL_SAFE_NO_PAD.encode(self.0)
    }

    fn names(&self) -> [u8; KEY_LEN] {
        derive(&self.0, b"nextak-room v1", &[b"names"])
    }

    fn sender(&self, room: &str, member: &str) -> [u8; KEY_LEN] {
        // 房間與成員代碼由伺服器產生且長度固定，仍以分隔字元避免歧義。
        derive(
            &self.0,
            b"nextak-room v1",
            &[b"sender\0", room.as_bytes(), b"\0", member.as_bytes()],
        )
    }

    /// 場次名稱或呼號。
    pub fn seal_name(&self, name: &str) -> String {
        URL_SAFE_NO_PAD.encode(encrypt(&self.names(), b"", name.as_bytes()))
    }

    pub fn open_name(&self, sealed: &str) -> Result<String, SealError> {
        text(decrypt(&self.names(), b"", &decode(sealed)?)?)
    }

    /// `to` 必須是伺服器會轉送的完整範圍（陣營代碼不可省略），否則對方解不開。
    pub fn seal(&self, room: &str, me: &str, to: &To, key: Option<&str>, data: &str) -> String {
        let k = self.sender(room, me);
        URL_SAFE_NO_PAD.encode(encrypt(&k, &scope(to, key), data.as_bytes()))
    }

    pub fn open(
        &self,
        room: &str,
        from: &str,
        to: &To,
        key: Option<&str>,
        data: &str,
    ) -> Result<String, SealError> {
        let k = self.sender(room, from);
        text(decrypt(&k, &scope(to, key), &decode(data)?)?)
    }
}

/// 加密附件，回傳（金鑰、密文）。
pub fn seal_blob(plain: &[u8]) -> (String, Vec<u8>) {
    let k = random();
    (
        URL_SAFE_NO_PAD.encode(k),
        encrypt(&k, b"nextak-blob", plain),
    )
}

pub fn open_blob(key: &str, sealed: &[u8]) -> Result<Vec<u8>, SealError> {
    let k: [u8; KEY_LEN] = decode(key)?.try_into().map_err(|_| SealError)?;
    decrypt(&k, b"nextak-blob", sealed)
}

/// 申請加入用的金鑰對，回傳（私鑰、公鑰）。
pub fn request_keys() -> (String, String) {
    let secret = StaticSecret::from(random::<KEY_LEN>());
    let public = PublicKey::from(&secret);
    (
        URL_SAFE_NO_PAD.encode(secret.as_bytes()),
        URL_SAFE_NO_PAD.encode(public.as_bytes()),
    )
}

fn shared(
    secret: &StaticSecret,
    peer: &PublicKey,
    ephemeral: &PublicKey,
    recipient: &PublicKey,
) -> Result<[u8; KEY_LEN], SealError> {
    let s = secret.diffie_hellman(peer);
    if !s.was_contributory() {
        return Err(SealError);
    }
    Ok(derive(
        s.as_bytes(),
        b"nextak-request v1",
        &[ephemeral.as_bytes(), recipient.as_bytes()],
    ))
}

fn public(s: &str) -> Result<PublicKey, SealError> {
    let b: [u8; KEY_LEN] = decode(s)?.try_into().map_err(|_| SealError)?;
    Ok(PublicKey::from(b))
}

/// 開場者：把 `plain`（場次金鑰）包給申請者的公鑰。
pub fn wrap_for(recipient: &str, plain: &str) -> Result<String, SealError> {
    let recipient = public(recipient)?;
    let secret = StaticSecret::from(random::<KEY_LEN>());
    let ephemeral = PublicKey::from(&secret);
    let k = shared(&secret, &recipient, &ephemeral, &recipient)?;
    let mut out = ephemeral.as_bytes().to_vec();
    out.extend(encrypt(&k, b"", plain.as_bytes()));
    Ok(URL_SAFE_NO_PAD.encode(out))
}

/// 申請者：以自己的私鑰解開 [`wrap_for`] 的內容。
pub fn unwrap_with(secret: &str, sealed: &str) -> Result<String, SealError> {
    let b: [u8; KEY_LEN] = decode(secret)?.try_into().map_err(|_| SealError)?;
    let secret = StaticSecret::from(b);
    let all = decode(sealed)?;
    let (e, body) = all.split_at_checked(KEY_LEN).ok_or(SealError)?;
    let e: [u8; KEY_LEN] = e.try_into().map_err(|_| SealError)?;
    let ephemeral = PublicKey::from(e);
    let k = shared(&secret, &ephemeral, &ephemeral, &PublicKey::from(&secret))?;
    text(decrypt(&k, b"", body)?)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn team() -> To {
        To::Faction {
            id: Some("all".into()),
        }
    }

    #[test]
    fn key_text_roundtrip_and_debug_is_redacted() {
        let k = SessionKey::generate();
        assert_eq!(k.encode().len(), 43);
        assert_eq!(SessionKey::parse(&k.encode()).unwrap(), k);
        assert!(SessionKey::parse("短").is_err());
        assert!(SessionKey::parse("AAAA").is_err());
        assert!(!format!("{k:?}").contains(&k.encode()));
    }

    #[test]
    fn content_is_bound_to_sender_scope_and_key() {
        let k = SessionKey::generate();
        let s = k.seal("room", "a", &team(), Some("M1"), "內容");
        assert_ne!(s, k.seal("room", "a", &team(), Some("M1"), "內容"));
        assert_eq!(
            k.open("room", "a", &team(), Some("M1"), &s).unwrap(),
            "內容"
        );
        let dm = To::Member { id: "b".into() };
        for (room, from, to, key) in [
            ("room2", "a", team(), Some("M1")),
            ("room", "b", team(), Some("M1")),
            ("room", "a", dm, Some("M1")),
            ("room", "a", team(), Some("M2")),
            ("room", "a", team(), None),
        ] {
            assert_eq!(k.open(room, from, &to, key, &s), Err(SealError));
        }
        let other = SessionKey::generate();
        assert!(other.open("room", "a", &team(), Some("M1"), &s).is_err());
        assert!(k.open("room", "a", &team(), Some("M1"), "AAAA").is_err());
    }

    #[test]
    fn names_and_blobs() {
        let k = SessionKey::generate();
        let n = k.seal_name("野狼");
        assert_eq!(k.open_name(&n).unwrap(), "野狼");
        assert!(SessionKey::generate().open_name(&n).is_err());

        let (key, mut c) = seal_blob(b"jpeg");
        assert_eq!(open_blob(&key, &c).unwrap(), b"jpeg");
        c[20] ^= 1;
        assert!(open_blob(&key, &c).is_err());
    }

    #[test]
    fn request_exchange() {
        let (secret, public) = request_keys();
        let w = wrap_for(&public, "場次金鑰").unwrap();
        assert_eq!(unwrap_with(&secret, &w).unwrap(), "場次金鑰");
        let (other, _) = request_keys();
        assert!(unwrap_with(&other, &w).is_err());
        // 全零公鑰會得到可預測的共用秘密，必須拒絕。
        let zero = URL_SAFE_NO_PAD.encode([0u8; 32]);
        assert!(wrap_for(&zero, "x").is_err());
    }
}
