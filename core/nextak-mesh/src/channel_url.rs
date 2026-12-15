//! Meshtastic 頻道分享網址（`https://meshtastic.org/e/#<資料>`）：
//! `<資料>` 是 URL-safe Base64（無補位）編碼的 `ChannelSet`（頻道設定＋LoRa 設定）。
//! 網址含 `?add=true` 時表示「加入為次要頻道」，否則為「取代」。

use base64::engine::general_purpose::{URL_SAFE, URL_SAFE_NO_PAD};
use base64::Engine;
use prost::Message;

use crate::error::MeshError;
use crate::proto::ChannelSet;

/// 產生網址用的前綴。
pub const URL_PREFIX: &str = "https://meshtastic.org/e/";

/// 解析後的頻道網址。
#[derive(Debug, Clone, PartialEq)]
pub struct ChannelUrl {
    pub set: ChannelSet,
    /// 網址要求加入為次要頻道（`?add=true`）。
    pub add: bool,
}

/// 解析頻道網址或 QR 內容。也接受只有 Base64 資料的字串。
pub fn parse(input: &str) -> Result<ChannelUrl, MeshError> {
    let s = input.trim();
    let (head, data) = match s.split_once('#') {
        Some((h, d)) => (h, d),
        None if !s.contains('/') => ("", s),
        None => return Err(MeshError::InvalidChannelUrl),
    };
    if !head.is_empty() {
        let lower = head.to_ascii_lowercase();
        if !lower.contains("meshtastic.org/e") {
            return Err(MeshError::InvalidChannelUrl);
        }
    }
    let add = head.contains("add=true");
    // 有些分享工具會在資料後面附查詢字串。
    let data = data.split(['?', '&']).next().unwrap_or("").trim();
    if data.is_empty() {
        return Err(MeshError::InvalidChannelUrl);
    }
    let bytes = URL_SAFE_NO_PAD
        .decode(data.trim_end_matches('='))
        .or_else(|_| URL_SAFE.decode(data))
        .map_err(|_| MeshError::InvalidChannelUrl)?;
    let set = ChannelSet::decode(bytes.as_slice()).map_err(|_| MeshError::InvalidChannelUrl)?;
    if set.settings.is_empty() {
        return Err(MeshError::InvalidChannelUrl);
    }
    Ok(ChannelUrl { set, add })
}

/// 產生頻道網址。
pub fn generate(set: &ChannelSet, add: bool) -> String {
    let data = URL_SAFE_NO_PAD.encode(set.encode_to_vec());
    if add {
        format!("{URL_PREFIX}?add=true#{data}")
    } else {
        format!("{URL_PREFIX}#{data}")
    }
}

/// Meshtastic 預設金鑰（單一位元組 1 展開後的 AES-128 金鑰）。
const DEFAULT_PSK: [u8; 16] = [
    0xd4, 0xf1, 0xbb, 0x3a, 0x20, 0x29, 0x07, 0x59, 0xf0, 0xbc, 0xff, 0xab, 0xcf, 0x4e, 0x69, 0x01,
];

/// 金鑰是否等同公開：沒有加密、單一位元組的預設金鑰簡寫，或預設金鑰本身。
pub fn is_public_key(psk: &[u8]) -> bool {
    psk.is_empty() || psk.len() == 1 || psk == DEFAULT_PSK
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::proto::{config::lo_ra_config::RegionCode, config::LoRaConfig, ChannelSettings};

    fn sample() -> ChannelSet {
        ChannelSet {
            settings: vec![ChannelSettings {
                name: "TEAM".into(),
                psk: vec![7; 32],
                ..Default::default()
            }],
            lora_config: Some(LoRaConfig {
                region: RegionCode::Tw as i32,
                use_preset: true,
                tx_enabled: true,
                hop_limit: 3,
                ..Default::default()
            }),
        }
    }

    #[test]
    fn roundtrip_replace_and_add() {
        let url = generate(&sample(), false);
        assert!(url.starts_with("https://meshtastic.org/e/#"));
        let p = parse(&url).unwrap();
        assert_eq!(p.set, sample());
        assert!(!p.add);
        let p = parse(&generate(&sample(), true)).unwrap();
        assert!(p.add);
        // 只有資料、大小寫不同的主機、尾端補位都接受。
        let data = url.split('#').nth(1).unwrap();
        assert_eq!(parse(data).unwrap().set, sample());
        assert!(parse(&format!("HTTPS://MESHTASTIC.ORG/E/#{data}")).is_ok());
    }

    #[test]
    fn default_longfast_url() {
        // 預設 LongFast 頻道：金鑰簡寫 1、區域 US、跳數 3。
        let p = parse("https://meshtastic.org/e/#CgMSAQESCAgBOAFAA0gB").unwrap();
        assert_eq!(p.set.settings[0].psk, vec![1]);
        assert!(is_public_key(&p.set.settings[0].psk));
        let lora = p.set.lora_config.unwrap();
        assert_eq!(lora.region, RegionCode::Us as i32);
        assert_eq!(lora.hop_limit, 3);
    }

    #[test]
    fn rejects_garbage() {
        for s in [
            "",
            "https://example.com/e/#CgMSAQE",
            "https://meshtastic.org/e/#",
            "https://meshtastic.org/e/#!!!",
            "https://meshtastic.org/e/",
        ] {
            assert_eq!(parse(s), Err(MeshError::InvalidChannelUrl), "{s}");
        }
        assert!(!is_public_key(&[9u8; 32]));
    }
}
