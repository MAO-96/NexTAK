//! GeoChat（`b-t-f`）↔ NexTAK [`ChatMessage`]。
//!
//! 格式依公開 CoT 說明與實機錄製（TAK-COMPATIBILITY #9）：
//! - 公開聊天室：`__chat` 的 `id`、`chatgrp uid1`、`remarks to` 都是 `All Chat Rooms`。
//! - 私訊：上述三處為收件人 uid，`chatroom` 為收件人呼號，另加 `<marti><dest callsign>`。
//! - `chatroom` 是隨手機語言改變的顯示名稱（例如「所有聊天室」），判斷聊天室一律用 `id`。

use chrono::{DateTime, Duration, Utc};
use nextak_model::{ChatMessage, ChatTarget};
use quick_xml::escape::escape;

use crate::cot::{detail_attr, detail_text, format_time, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;

/// GeoChat 的 CoT 類型。
pub const CHAT_TYPE: &str = "b-t-f";
/// 公開聊天室的 id。
pub const ALL_CHAT_ROOMS: &str = "All Chat Rooms";
/// 聊天事件的有效期限。
const CHAT_STALE_HOURS: i64 = 24;

/// 聊天訊息 → CoT。`position` 為發送者目前位置（沒有時用 0,0，ATAK 只用於顯示）。
pub fn chat_to_cot(msg: &ChatMessage, position: Option<(f64, f64)>) -> Result<CotEvent, CotError> {
    if msg.sender_uid.is_empty() || msg.message_id.is_empty() {
        return Err(CotError::InvalidValue {
            name: "chat",
            value: "sender_uid／message_id 不可為空".into(),
        });
    }
    let time = DateTime::<Utc>::from_timestamp_millis(msg.timestamp_ms).ok_or_else(|| {
        CotError::InvalidValue {
            name: "time",
            value: msg.timestamp_ms.to_string(),
        }
    })?;
    let (room_id, room_name, marti) = match &msg.target {
        ChatTarget::All => (
            ALL_CHAT_ROOMS.to_string(),
            ALL_CHAT_ROOMS.to_string(),
            String::new(),
        ),
        ChatTarget::Direct { uid, callsign } => (
            uid.clone(),
            callsign.clone(),
            format!("<marti><dest callsign=\"{}\"/></marti>", escape(callsign)),
        ),
    };
    let su = escape(&msg.sender_uid);
    let room = escape(&room_id);
    let detail = format!(
        "<__chat parent=\"RootContactGroup\" groupOwner=\"false\" messageId=\"{mid}\" chatroom=\"{rn}\" id=\"{room}\" senderCallsign=\"{cs}\">\
<chatgrp uid0=\"{su}\" uid1=\"{room}\" id=\"{room}\"/></__chat>\
<link uid=\"{su}\" type=\"a-f-G-U-C\" relation=\"p-p\"/>\
<remarks source=\"BAO.F.ATAK.{su}\" to=\"{room}\" time=\"{t}\">{text}</remarks>{marti}",
        mid = escape(&msg.message_id),
        rn = escape(&room_name),
        cs = escape(&msg.sender_callsign),
        t = format_time(&time),
        text = escape(&msg.text),
    );
    let (lat, lon) = position.unwrap_or((0.0, 0.0));
    Ok(CotEvent {
        version: "2.0".into(),
        uid: format!("GeoChat.{}.{}.{}", msg.sender_uid, room_id, msg.message_id),
        cot_type: CHAT_TYPE.into(),
        how: "h-g-i-g-o".into(),
        time,
        start: time,
        stale: time + Duration::hours(CHAT_STALE_HOURS),
        point: CotPoint {
            lat,
            lon,
            hae: UNKNOWN_ERROR,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: detail,
    })
}

/// CoT → 聊天訊息。不是 GeoChat 或缺必要欄位時回傳 None。
pub fn cot_to_chat(e: &CotEvent) -> Option<ChatMessage> {
    if e.cot_type != CHAT_TYPE {
        return None;
    }
    let d = &e.detail_xml;
    let room_id = detail_attr(d, b"__chat", b"id")?;
    let room_name = detail_attr(d, b"__chat", b"chatroom").unwrap_or_else(|| room_id.clone());
    let sender_uid =
        detail_attr(d, b"chatgrp", b"uid0").or_else(|| detail_attr(d, b"link", b"uid"))?;
    let sender_callsign =
        detail_attr(d, b"__chat", b"senderCallsign").unwrap_or_else(|| sender_uid.clone());
    let message_id = detail_attr(d, b"__chat", b"messageId").unwrap_or_else(|| e.uid.clone());
    let text = detail_text(d, b"remarks").unwrap_or_default();
    let target = if room_id == ALL_CHAT_ROOMS {
        ChatTarget::All
    } else {
        ChatTarget::Direct {
            uid: room_id,
            callsign: room_name,
        }
    };
    Some(ChatMessage {
        message_id,
        sender_uid,
        sender_callsign,
        target,
        text,
        // 用 start（發送端時間）而非 time（伺服器可能改寫）；裝置時鐘誤差由 UI 容忍。
        timestamp_ms: e.start.timestamp_millis(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fixture(name: &str) -> String {
        let path = format!(
            "{}/../../tests/fixtures/atak/{name}",
            env!("CARGO_MANIFEST_DIR")
        );
        std::fs::read_to_string(path).unwrap()
    }

    #[test]
    fn decode_recorded_all_chat_rooms() {
        let e = CotEvent::from_xml(&fixture("geochat-all-chat-rooms.sanitized.cot.xml")).unwrap();
        let m = cot_to_chat(&e).unwrap();
        assert_eq!(m.target, ChatTarget::All);
        assert_eq!(m.sender_uid, "ANDROID-0000000000000001");
        assert_eq!(m.sender_callsign, "TEST-ATAK");
        assert_eq!(m.text, "reply from atak");
        assert_eq!(m.message_id, "00000000-0000-4000-8000-000000000001");
    }

    #[test]
    fn decode_recorded_direct_message() {
        let e = CotEvent::from_xml(&fixture("geochat-direct.sanitized.cot.xml")).unwrap();
        let m = cot_to_chat(&e).unwrap();
        assert_eq!(
            m.target,
            ChatTarget::Direct {
                uid: "NEXTAK-SMOKE-FIXED".into(),
                callsign: "NEXTAK-SMOKE".into()
            }
        );
        assert_eq!(m.text, "收到 中文回覆3");
        // start（手機時間）而非 time（伺服器時間）。
        assert_eq!(
            m.timestamp_ms,
            DateTime::parse_from_rfc3339("2026-12-14T15:48:20Z")
                .unwrap()
                .timestamp_millis()
        );
    }

    fn msg(target: ChatTarget, text: &str) -> ChatMessage {
        ChatMessage {
            message_id: "11111111-2222-4333-8444-555555555555".into(),
            sender_uid: "NEXTAK-TEST".into(),
            sender_callsign: "ALPHA <1>".into(),
            target,
            text: text.into(),
            timestamp_ms: 1_767_225_600_000,
        }
    }

    #[test]
    fn roundtrip_all_and_direct() {
        for target in [
            ChatTarget::All,
            ChatTarget::Direct {
                uid: "ANDROID-1".into(),
                callsign: "BRAVO".into(),
            },
        ] {
            let m = msg(target, "中文 & <特殊> \"字元\"");
            let e = chat_to_cot(&m, Some((25.0, 121.5))).unwrap();
            let again = CotEvent::from_xml(&e.to_xml()).unwrap();
            assert_eq!(cot_to_chat(&again).unwrap(), m);
        }
    }

    #[test]
    fn direct_message_has_marti_dest() {
        let m = msg(
            ChatTarget::Direct {
                uid: "ANDROID-1".into(),
                callsign: "BRAVO".into(),
            },
            "hi",
        );
        let e = chat_to_cot(&m, None).unwrap();
        assert!(e
            .detail_xml
            .contains("<marti><dest callsign=\"BRAVO\"/></marti>"));
        assert_eq!(
            e.uid,
            "GeoChat.NEXTAK-TEST.ANDROID-1.11111111-2222-4333-8444-555555555555"
        );
    }

    #[test]
    fn non_chat_is_ignored() {
        let e = chat_to_cot(&msg(ChatTarget::All, "x"), None).unwrap();
        let mut other = e.clone();
        other.cot_type = "a-f-G-U-C".into();
        assert!(cot_to_chat(&other).is_none());
    }
}
