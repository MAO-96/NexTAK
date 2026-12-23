//! 自助場次的端對端加密（docs/ROOM-SERVER.md §8）。金鑰只在手機之間傳遞，不送到伺服器。

use nextak_room::seal::{self, SealError, SessionKey};

fn invalid(e: SealError) -> anyhow::Error {
    anyhow::anyhow!("{e}")
}

/// 產生新的場次金鑰。
#[flutter_rust_bridge::frb(sync)]
pub fn session_new_key() -> String {
    SessionKey::generate().encode()
}

/// 以場次金鑰加密名稱（場次名稱或呼號）。
#[flutter_rust_bridge::frb(sync)]
pub fn session_seal_name(key: String, name: String) -> anyhow::Result<String> {
    SessionKey::parse(&key)
        .map(|k| k.seal_name(&name))
        .map_err(invalid)
}

/// 加密後的附件與其金鑰。金鑰放在聊天訊息裡傳給對方。
#[derive(Debug, Clone, PartialEq)]
pub struct SealedBlobDto {
    pub key: String,
    pub data: Vec<u8>,
}

pub fn session_seal_blob(data: Vec<u8>) -> SealedBlobDto {
    let (key, data) = seal::seal_blob(&data);
    SealedBlobDto { key, data }
}

pub fn session_open_blob(key: String, data: Vec<u8>) -> anyhow::Result<Vec<u8>> {
    seal::open_blob(&key, &data).map_err(invalid)
}

/// 申請加入公開場次用的一次性金鑰對。
#[derive(Debug, Clone, PartialEq)]
pub struct RequestKeysDto {
    pub secret: String,
    pub public_key: String,
}

#[flutter_rust_bridge::frb(sync)]
pub fn session_request_keys() -> RequestKeysDto {
    let (secret, public_key) = seal::request_keys();
    RequestKeysDto { secret, public_key }
}

/// 開場者：把邀請包給申請者的公鑰。
#[flutter_rust_bridge::frb(sync)]
pub fn session_wrap(public_key: String, plain: String) -> anyhow::Result<String> {
    seal::wrap_for(&public_key, &plain).map_err(invalid)
}

/// 申請者：以自己的私鑰解開邀請。
#[flutter_rust_bridge::frb(sync)]
pub fn session_unwrap(secret: String, sealed: String) -> anyhow::Result<String> {
    seal::unwrap_with(&secret, &sealed).map_err(invalid)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn invite_reaches_only_the_requester() {
        let k = session_request_keys();
        let sealed = session_wrap(k.public_key, "invite".into()).unwrap();
        assert_eq!(session_unwrap(k.secret, sealed.clone()).unwrap(), "invite");
        let e = session_unwrap(session_request_keys().secret, sealed).unwrap_err();
        assert_eq!(e.to_string(), "SEAL_INVALID");
        assert!(session_seal_name("bad".into(), "x".into()).is_err());
    }
}
