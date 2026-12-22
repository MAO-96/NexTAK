//! 隨機代碼與入場資格。資料庫只存資格的 SHA-256，外洩時無法還原。

use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;
use ring::digest::{digest, SHA256};
use ring::rand::{SecureRandom, SystemRandom};

fn random<const N: usize>() -> String {
    let mut b = [0u8; N];
    // 系統亂數失敗時不可退回可預測的值，直接中止。
    SystemRandom::new().fill(&mut b).expect("系統亂數不可用");
    URL_SAFE_NO_PAD.encode(b)
}

/// 房間與成員代碼（128 位元，不是秘密）。
pub fn new_id() -> String {
    random::<16>()
}

/// 入場資格（256 位元，秘密）。
pub fn new_credential() -> String {
    random::<32>()
}

pub fn hash(secret: &str) -> [u8; 32] {
    let mut out = [0u8; 32];
    out.copy_from_slice(digest(&SHA256, secret.as_bytes()).as_ref());
    out
}

/// 固定時間比較，避免從回應時間推測內容。
pub fn same(a: &[u8; 32], b: &[u8; 32]) -> bool {
    a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}
