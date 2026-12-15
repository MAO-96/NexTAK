//! TAK 封包（V1 埠 72、V2 埠 78）與 NexTAK 模型的轉換。
//!
//! V1 只有位置（PLI）與 GeoChat；V2 另有標記、圖形等，本版把有座標的 V2 物件顯示為地圖單位，
//! 聊天回條與分段封包略過。

use nextak_model::{ChatMessage, ChatTarget, PositionReport};

use crate::error::MeshError;
use crate::proto::{
    geo_chat::ReceiptType, tak_packet, tak_packet_v2, Contact, CotHow, CotType, GeoChat,
    GeoPointSource, Group, MemberRole, Pli, Status, TakPacket, TakPacketV2, Team,
};
use crate::v2;

/// ATAK 的公開聊天室名稱。
pub const ALL_CHAT_ROOMS: &str = "All Chat Rooms";
/// 自己位置的 CoT 類型（友軍地面單位）。
pub const SELF_COT_TYPE: &str = "a-f-G-U-C";
/// 對方沒有給有效期限時使用的值（毫秒）。
pub const DEFAULT_STALE_MS: i64 = 10 * 60 * 1000;
/// 位置有效期限下限：Mesh 更新慢，太短會讓圖示閃爍（毫秒）。
pub const MIN_STALE_MS: i64 = 2 * 60 * 1000;
/// GeoChat 與文字內容上限（位元組，ADR-012）。
pub const MAX_CHAT_BYTES: usize = 200;

/// 從 TAK 封包解出的內容。
#[derive(Debug, Clone, PartialEq)]
pub enum TakItem {
    /// 單位或標記的位置。
    Unit {
        report: PositionReport,
        is_contact: bool,
        cot_type: String,
    },
    Chat(ChatMessage),
}

/// 自己送出時附帶的身分與狀態。
#[derive(Debug, Clone, PartialEq)]
pub struct SelfInfo {
    pub uid: String,
    pub callsign: String,
    /// 0–100；未知為 None。
    pub battery: Option<u32>,
    pub app_version: String,
}

fn to_e7(v: f64) -> i32 {
    (v * 1e7).round() as i32
}

fn from_e7(v: i32) -> f64 {
    f64::from(v) / 1e7
}

/// CoT 類型字串 → V2 列舉；沒有對應時回傳 `Other`（類型字串另放 `cot_type_str`）。
pub fn cot_type_id(cot_type: &str) -> CotType {
    CotType::from_str_name(&format!("CotType_{}", cot_type.replace('-', "_")))
        .unwrap_or(CotType::Other)
}

fn cot_type_string(p: &TakPacketV2) -> String {
    match CotType::try_from(p.cot_type_id) {
        Ok(CotType::Other) | Err(_) => p.cot_type_str.clone(),
        Ok(t) => t
            .as_str_name()
            .trim_start_matches("CotType_")
            .replace('_', "-"),
    }
}

fn stale_ms(now_ms: i64, stale_seconds: u32) -> i64 {
    if stale_seconds == 0 {
        now_ms + DEFAULT_STALE_MS
    } else {
        now_ms + (i64::from(stale_seconds) * 1000).max(MIN_STALE_MS)
    }
}

/// GeoChat 事件 uid：`GeoChat.<寄件者 uid>.<聊天室>.<訊息 id>`。
fn geochat_uid(m: &ChatMessage) -> String {
    let room = match &m.target {
        ChatTarget::All => ALL_CHAT_ROOMS,
        ChatTarget::Direct { uid, .. } => uid.as_str(),
    };
    format!("GeoChat.{}.{}.{}", m.sender_uid, room, m.message_id)
}

fn check_chat(m: &ChatMessage) -> Result<(), MeshError> {
    if m.text.len() > MAX_CHAT_BYTES {
        return Err(MeshError::TooLarge(m.text.len()));
    }
    Ok(())
}

// ---------------------------------------------------------------- V2

/// 自己的位置 → V2 封包（埠 78 線上格式）。
pub fn position_to_v2(p: &PositionReport, me: &SelfInfo) -> Result<Vec<u8>, MeshError> {
    let packet = TakPacketV2 {
        cot_type_id: cot_type_id(SELF_COT_TYPE) as i32,
        how: CotHow::MG as i32,
        callsign: p.callsign.clone(),
        team: Team::Cyan as i32,
        role: MemberRole::TeamMember as i32,
        latitude_i: to_e7(p.lat),
        longitude_i: to_e7(p.lon),
        altitude: p.hae_m.map(|h| h.round() as i32).unwrap_or(0),
        battery: me.battery.unwrap_or(0),
        geo_src: GeoPointSource::Gps as i32,
        alt_src: if p.hae_m.is_some() {
            GeoPointSource::Gps as i32
        } else {
            GeoPointSource::Unspecified as i32
        },
        uid: p.uid.clone(),
        device_callsign: p.callsign.clone(),
        stale_seconds: ((p.stale_ms - p.timestamp_ms).max(0) / 1000) as u32,
        tak_version: me.app_version.clone(),
        tak_platform: "NexTAK".into(),
        endpoint: "*:-1:stcp".into(),
        ..Default::default()
    };
    v2::encode(&packet, SELF_COT_TYPE)
}

/// 聊天 → V2 封包。
pub fn chat_to_v2(
    m: &ChatMessage,
    pos: Option<(f64, f64)>,
    _me: &SelfInfo,
) -> Result<Vec<u8>, MeshError> {
    check_chat(m)?;
    let (lat, lon) = pos.unwrap_or((0.0, 0.0));
    let to = match &m.target {
        ChatTarget::All => None,
        ChatTarget::Direct { uid, .. } => Some(uid.clone()),
    };
    let packet = TakPacketV2 {
        cot_type_id: CotType::BTF as i32,
        how: CotHow::HGIGO as i32,
        callsign: m.sender_callsign.clone(),
        latitude_i: to_e7(lat),
        longitude_i: to_e7(lon),
        uid: geochat_uid(m),
        stale_seconds: 120,
        payload_variant: Some(tak_packet_v2::PayloadVariant::Chat(GeoChat {
            message: m.text.clone(),
            to,
            // 接收端以此重建 `__chat senderCallsign`。
            to_callsign: Some(m.sender_callsign.clone()),
            ..Default::default()
        })),
        ..Default::default()
    };
    v2::encode(&packet, "b-t-f")
}

/// V2 封包 → NexTAK 內容。不支援或不需顯示的內容（回條、刪除、沒有座標的物件）回傳 None。
pub fn from_v2(p: &TakPacketV2, now_ms: i64) -> Option<TakItem> {
    let cot_type = cot_type_string(p);
    match &p.payload_variant {
        Some(tak_packet_v2::PayloadVariant::Chat(c)) => {
            if c.receipt_type != ReceiptType::None as i32 || c.message.is_empty() {
                return None;
            }
            let mut parts = p.uid.splitn(4, '.');
            let (sender_uid, room, message_id) =
                match (parts.next(), parts.next(), parts.next(), parts.next()) {
                    (Some("GeoChat"), Some(s), Some(r), Some(id)) => {
                        (s.to_string(), r.to_string(), id.to_string())
                    }
                    _ => (
                        p.device_callsign.clone(),
                        c.to.clone().unwrap_or_else(|| ALL_CHAT_ROOMS.into()),
                        p.uid.clone(),
                    ),
                };
            let sender_callsign = c
                .to_callsign
                .clone()
                .filter(|s| !s.is_empty())
                .unwrap_or_else(|| p.callsign.clone());
            let target = if room == ALL_CHAT_ROOMS {
                ChatTarget::All
            } else {
                ChatTarget::Direct {
                    callsign: room.clone(),
                    uid: room,
                }
            };
            Some(TakItem::Chat(ChatMessage {
                message_id,
                sender_callsign: if sender_callsign.is_empty() {
                    sender_uid.clone()
                } else {
                    sender_callsign
                },
                sender_uid,
                target,
                text: c.message.clone(),
                timestamp_ms: now_ms,
            }))
        }
        None | Some(tak_packet_v2::PayloadVariant::Marker(_)) => {
            if !cot_type.starts_with("a-") && !cot_type.starts_with("b-m-p") {
                return None;
            }
            if p.uid.is_empty() || (p.latitude_i == 0 && p.longitude_i == 0) {
                return None;
            }
            let report = PositionReport {
                uid: p.uid.clone(),
                callsign: if p.callsign.is_empty() {
                    p.uid.clone()
                } else {
                    p.callsign.clone()
                },
                lat: from_e7(p.latitude_i),
                lon: from_e7(p.longitude_i),
                hae_m: (p.altitude != 0).then_some(f64::from(p.altitude)),
                accuracy_m: None,
                timestamp_ms: now_ms,
                stale_ms: stale_ms(now_ms, p.stale_seconds),
            };
            if !report.is_valid() {
                return None;
            }
            // 沒有 payload 的 a- 類型是 PLI：有通訊端點的人員。
            let is_contact = p.payload_variant.is_none() && cot_type.starts_with("a-");
            Some(TakItem::Unit {
                report,
                is_contact,
                cot_type,
            })
        }
        _ => None,
    }
}

// ---------------------------------------------------------------- V1

/// V1 寄件者欄位可能夾帶訊息 id：`<uid>|<訊息 id>`。
fn split_device_callsign(s: &str) -> (String, Option<String>) {
    match s.split_once('|') {
        Some((uid, id)) if !id.is_empty() => (uid.to_string(), Some(id.to_string())),
        Some((uid, _)) => (uid.to_string(), None),
        None => (s.to_string(), None),
    }
}

/// 自己的位置 → V1 封包（埠 72，protobuf）。
pub fn position_to_v1(p: &PositionReport, me: &SelfInfo) -> Vec<u8> {
    use prost::Message;
    TakPacket {
        is_compressed: false,
        contact: Some(Contact {
            callsign: p.callsign.clone(),
            device_callsign: p.uid.clone(),
        }),
        group: Some(Group {
            role: MemberRole::TeamMember as i32,
            team: Team::Cyan as i32,
        }),
        status: Some(Status {
            battery: me.battery.unwrap_or(0),
        }),
        payload_variant: Some(tak_packet::PayloadVariant::Pli(Pli {
            latitude_i: to_e7(p.lat),
            longitude_i: to_e7(p.lon),
            altitude: p.hae_m.map(|h| h.round() as i32).unwrap_or(0),
            speed: 0,
            course: 0,
        })),
    }
    .encode_to_vec()
}

/// 聊天 → V1 封包。
pub fn chat_to_v1(m: &ChatMessage) -> Result<Vec<u8>, MeshError> {
    use prost::Message;
    check_chat(m)?;
    let to = match &m.target {
        ChatTarget::All => ALL_CHAT_ROOMS.to_string(),
        ChatTarget::Direct { uid, .. } => uid.clone(),
    };
    Ok(TakPacket {
        is_compressed: false,
        contact: Some(Contact {
            callsign: m.sender_callsign.clone(),
            device_callsign: format!("{}|{}", m.sender_uid, m.message_id),
        }),
        group: None,
        status: None,
        payload_variant: Some(tak_packet::PayloadVariant::Chat(GeoChat {
            message: m.text.clone(),
            to: Some(to),
            ..Default::default()
        })),
    }
    .encode_to_vec())
}

/// V1 封包 → NexTAK 內容。`fallback_id` 用於對方沒有夾帶訊息 id 的聊天。
pub fn from_v1(p: &TakPacket, now_ms: i64, fallback_id: &str) -> Option<TakItem> {
    let contact = p.contact.clone().unwrap_or_default();
    let (uid, msg_id) = split_device_callsign(&contact.device_callsign);
    let callsign = if contact.callsign.is_empty() {
        uid.clone()
    } else {
        contact.callsign.clone()
    };
    if uid.is_empty() {
        return None;
    }
    match &p.payload_variant {
        Some(tak_packet::PayloadVariant::Pli(pli)) => {
            let report = PositionReport {
                uid,
                callsign,
                lat: from_e7(pli.latitude_i),
                lon: from_e7(pli.longitude_i),
                hae_m: (pli.altitude != 0).then_some(f64::from(pli.altitude)),
                accuracy_m: None,
                timestamp_ms: now_ms,
                stale_ms: now_ms + DEFAULT_STALE_MS,
            };
            (report.is_valid() && (pli.latitude_i != 0 || pli.longitude_i != 0)).then_some(
                TakItem::Unit {
                    report,
                    is_contact: true,
                    cot_type: SELF_COT_TYPE.into(),
                },
            )
        }
        Some(tak_packet::PayloadVariant::Chat(c)) => {
            // 已讀／送達回條（`ACK:D:<id>`、`ACK:R:<id>`）不顯示。
            if c.message.is_empty() || c.message.starts_with("ACK:") {
                return None;
            }
            let to = c.to.clone().unwrap_or_else(|| ALL_CHAT_ROOMS.into());
            let target = if to == ALL_CHAT_ROOMS {
                ChatTarget::All
            } else {
                ChatTarget::Direct {
                    callsign: c.to_callsign.clone().unwrap_or_else(|| to.clone()),
                    uid: to,
                }
            };
            Some(TakItem::Chat(ChatMessage {
                message_id: msg_id.unwrap_or_else(|| fallback_id.to_string()),
                sender_uid: uid,
                sender_callsign: callsign,
                target,
                text: c.message.clone(),
                timestamp_ms: now_ms,
            }))
        }
        _ => None,
    }
}
