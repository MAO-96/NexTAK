//! GeoChat（`b-t-f`）↔ NexTAK [`ChatMessage`]。
//!
//! 格式依公開 CoT 說明與實機錄製（TAK-COMPATIBILITY #9）：
//! - 公開聊天室：`__chat` 的 `id`、`chatgrp uid1`、`remarks to` 都是 `All Chat Rooms`。
//! - 私訊：上述三處為收件人 uid，`chatroom` 為收件人呼號，另加 `<marti><dest callsign>`。
//! - `chatroom` 是隨手機語言改變的顯示名稱（例如「所有聊天室」），判斷聊天室一律用 `id`。
//! - 送達／已讀回條（ROADMAP 1.23）：類型 `b-t-f-d`／`b-t-f-r`，detail 為 `__chatreceipt`
//!   （欄位同原訊息的 `__chat`），event uid 為原訊息的 messageId。
//! - 自訂群組：`id` 為群組代碼、`chatroom` 為群組名稱，`chatgrp uid0…uidN` 列出寄件者與成員。
//! - NexTAK 延伸內容（回覆、附件、表情、置頂）放在 `<__nextak chat="JSON">`；表情與置頂使用
//!   自訂類型 `t-x-nx-chat`，一般 TAK 用戶端會忽略。

use chrono::{DateTime, Duration, Utc};
use nextak_model::{ChatMessage, ChatReceipt, ChatSignal, ChatTarget, ReceiptKind};
use quick_xml::escape::escape;

use crate::cot::{detail_attr, detail_text, format_time, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::error::CotError;

/// GeoChat 的 CoT 類型。
pub const CHAT_TYPE: &str = "b-t-f";
/// 聊天附屬動作（[`ChatSignal`]）的 CoT 類型。
pub const SIGNAL_TYPE: &str = "t-x-nx-chat";
/// 公開聊天室的 id。
pub const ALL_CHAT_ROOMS: &str = "All Chat Rooms";
/// 聊天事件的有效期限。
const CHAT_STALE_HOURS: i64 = 24;

/// 群組成員數上限，避免單則訊息過大。
const MAX_GROUP: usize = 100;

/// `<__chat>` 與相關欄位：（聊天室 id、名稱、`chatgrp` 收件者屬性、`marti`）。
fn address(target: &ChatTarget, sender: &str) -> (String, String, String, String) {
    let one = |uid: &str| format!("uid1=\"{}\"", escape(uid));
    match target {
        ChatTarget::All => (
            ALL_CHAT_ROOMS.to_string(),
            ALL_CHAT_ROOMS.to_string(),
            one(ALL_CHAT_ROOMS),
            String::new(),
        ),
        ChatTarget::Direct { uid, callsign } => (
            uid.clone(),
            callsign.clone(),
            one(uid),
            format!("<marti><dest callsign=\"{}\"/></marti>", escape(callsign)),
        ),
        ChatTarget::Group { id, name, members } => {
            let uids: Vec<String> = members
                .iter()
                .filter(|m| *m != sender)
                .take(MAX_GROUP)
                .enumerate()
                .map(|(i, m)| format!("uid{}=\"{}\"", i + 1, escape(m)))
                .collect();
            (id.clone(), name.clone(), uids.join(" "), String::new())
        }
    }
}

/// 群組訊息的對象；不是群組時為 None。
///
/// 只給房間使用：經 TAK Server 收到的 ATAK 群組仍以私訊呈現，因為回覆時伺服器不會替
/// NexTAK 限制收件者。
pub(crate) fn group_target(e: &CotEvent) -> Option<ChatTarget> {
    let d = &e.detail_xml;
    let id = detail_attr(d, b"__chat", b"id")?;
    let mut members = vec![detail_attr(d, b"chatgrp", b"uid0")?];
    for i in 1..=MAX_GROUP {
        match detail_attr(d, b"chatgrp", format!("uid{i}").as_bytes()) {
            Some(u) if u == id => return None,
            Some(u) => members.push(u),
            None => break,
        }
    }
    if members.len() < 2 {
        return None;
    }
    let name = detail_attr(d, b"__chat", b"chatroom").unwrap_or_else(|| id.clone());
    Some(ChatTarget::Group { id, name, members })
}

/// 聊天附屬動作 → CoT。
pub fn signal_to_cot(s: &ChatSignal) -> Result<CotEvent, CotError> {
    let time = DateTime::<Utc>::from_timestamp_millis(s.timestamp_ms).ok_or_else(|| {
        CotError::InvalidValue {
            name: "time",
            value: s.timestamp_ms.to_string(),
        }
    })?;
    let (id, name, uids, _) = address(&s.target, &s.sender_uid);
    let id = escape(&id);
    let key = s
        .key
        .as_ref()
        .map_or_else(String::new, |k| format!(" key=\"{}\"", escape(k)));
    let detail = format!(
        "<__chat id=\"{id}\" chatroom=\"{}\"><chatgrp uid0=\"{}\" {uids} id=\"{id}\"/></__chat>\
<__nextak{key} chat=\"{}\"/>",
        escape(&name),
        escape(&s.sender_uid),
        escape(&s.json),
    );
    Ok(CotEvent {
        version: "2.0".into(),
        uid: s.id.clone(),
        cot_type: SIGNAL_TYPE.into(),
        how: "h-g-i-g-o".into(),
        time,
        start: time,
        stale: time + Duration::hours(CHAT_STALE_HOURS),
        point: CotPoint {
            lat: 0.0,
            lon: 0.0,
            hae: UNKNOWN_ERROR,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: detail,
    })
}

/// CoT → 聊天附屬動作。
pub fn cot_to_signal(e: &CotEvent) -> Option<ChatSignal> {
    if e.cot_type != SIGNAL_TYPE {
        return None;
    }
    let d = &e.detail_xml;
    let id = detail_attr(d, b"__chat", b"id")?;
    let target = if id == ALL_CHAT_ROOMS {
        ChatTarget::All
    } else {
        group_target(e).unwrap_or_else(|| ChatTarget::Direct {
            callsign: detail_attr(d, b"__chat", b"chatroom").unwrap_or_else(|| id.clone()),
            uid: id,
        })
    };
    Some(ChatSignal {
        id: e.uid.clone(),
        sender_uid: detail_attr(d, b"chatgrp", b"uid0")?,
        target,
        key: detail_attr(d, b"__nextak", b"key"),
        json: detail_attr(d, b"__nextak", b"chat")?,
        timestamp_ms: e.start.timestamp_millis(),
    })
}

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
    let (room_id, room_name, uids, marti) = address(&msg.target, &msg.sender_uid);
    let su = escape(&msg.sender_uid);
    let room = escape(&room_id);
    let detail = format!(
        "<__chat parent=\"RootContactGroup\" groupOwner=\"false\" messageId=\"{mid}\" chatroom=\"{rn}\" id=\"{room}\" senderCallsign=\"{cs}\">\
<chatgrp uid0=\"{su}\" {uids} id=\"{room}\"/></__chat>\
<link uid=\"{su}\" type=\"a-f-G-U-C\" relation=\"p-p\"/>\
<remarks source=\"BAO.F.ATAK.{su}\" to=\"{room}\" time=\"{t}\">{text}</remarks>{marti}{nx}",
        mid = escape(&msg.message_id),
        rn = escape(&room_name),
        cs = escape(&msg.sender_callsign),
        t = format_time(&time),
        text = escape(&msg.text),
        nx = msg
            .ext
            .as_ref()
            .map_or_else(String::new, |j| format!("<__nextak chat=\"{}\"/>", escape(j))),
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
        ext: detail_attr(d, b"__nextak", b"chat"),
    })
}

/// 回條的有效期限。
const RECEIPT_STALE_MINUTES: i64 = 10;

/// 對收到的私訊 `original` 回送達／已讀回條。`me_uid` 為自己的 uid，`now_ms` 為現在時間。
/// 只對私訊回條；公開聊天室的訊息回傳錯誤。
pub fn receipt_to_cot(
    original: &ChatMessage,
    kind: ReceiptKind,
    me_uid: &str,
    position: Option<(f64, f64)>,
    now_ms: i64,
) -> Result<CotEvent, CotError> {
    let ChatTarget::Direct {
        uid: room_id,
        callsign: room_name,
    } = &original.target
    else {
        return Err(CotError::InvalidValue {
            name: "receipt",
            value: "只對私訊回條".into(),
        });
    };
    if original.message_id.is_empty() || me_uid.is_empty() || original.sender_uid.is_empty() {
        return Err(CotError::InvalidValue {
            name: "receipt",
            value: "message_id／uid 不可為空".into(),
        });
    }
    let time =
        DateTime::<Utc>::from_timestamp_millis(now_ms).ok_or_else(|| CotError::InvalidValue {
            name: "time",
            value: now_ms.to_string(),
        })?;
    let su = escape(&original.sender_uid);
    let room = escape(room_id);
    let detail = format!(
        "<__chatreceipt parent=\"RootContactGroup\" groupOwner=\"false\" messageId=\"{mid}\" chatroom=\"{rn}\" id=\"{room}\" senderCallsign=\"{cs}\">\
<chatgrp uid0=\"{su}\" uid1=\"{room}\" id=\"{room}\"/></__chatreceipt>\
<link uid=\"{me}\" type=\"a-f-G-U-C\" relation=\"p-p\"/>\
<marti><dest callsign=\"{cs}\"/></marti>",
        mid = escape(&original.message_id),
        rn = escape(room_name),
        cs = escape(&original.sender_callsign),
        me = escape(me_uid),
    );
    let (lat, lon) = position.unwrap_or((0.0, 0.0));
    Ok(CotEvent {
        version: "2.0".into(),
        uid: original.message_id.clone(),
        cot_type: kind.cot_type().into(),
        how: "h-g-i-g-o".into(),
        time,
        start: time,
        stale: time + Duration::minutes(RECEIPT_STALE_MINUTES),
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

/// CoT → 回條。不是 `b-t-f-d`／`b-t-f-r` 時回傳 None。
pub fn cot_to_receipt(e: &CotEvent) -> Option<ChatReceipt> {
    let kind = ReceiptKind::from_cot_type(&e.cot_type)?;
    let message_id = detail_attr(&e.detail_xml, b"__chatreceipt", b"messageId")
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| e.uid.clone());
    if message_id.is_empty() {
        return None;
    }
    let from = detail_attr(&e.detail_xml, b"link", b"uid").filter(|s| !s.is_empty());
    Some(ChatReceipt {
        message_id,
        kind,
        from,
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
            ext: None,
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
    fn groups_extras_and_signals_roundtrip() {
        let target = ChatTarget::Group {
            id: "g1".into(),
            name: "一隊".into(),
            members: vec!["NEXTAK-TEST".into(), "A".into(), "B".into()],
        };
        let m = ChatMessage {
            ext: Some(r#"{"re":"<x>&\"1\""}"#.into()),
            ..msg(target.clone(), "hi")
        };
        let e = CotEvent::from_xml(&chat_to_cot(&m, None).unwrap().to_xml()).unwrap();
        assert_eq!(group_target(&e), Some(target.clone()));
        assert_eq!(cot_to_chat(&e).unwrap().ext, m.ext);
        let plain = chat_to_cot(&msg(ChatTarget::All, "x"), None).unwrap();
        assert_eq!(group_target(&plain), None);
        for t in [ChatTarget::All, target] {
            let s = ChatSignal {
                id: "s1".into(),
                sender_uid: "NEXTAK-TEST".into(),
                target: t,
                key: Some("chat.pin".into()),
                json: r#"{"a":1}"#.into(),
                timestamp_ms: 1_767_225_600_000,
            };
            let e = CotEvent::from_xml(&signal_to_cot(&s).unwrap().to_xml()).unwrap();
            assert_eq!(cot_to_signal(&e), Some(s));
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

    #[test]
    fn receipt_roundtrip_and_shape() {
        let original = ChatMessage {
            sender_uid: "ANDROID-1".into(),
            sender_callsign: "BRAVO".into(),
            ..msg(
                ChatTarget::Direct {
                    uid: "NEXTAK-TEST".into(),
                    callsign: "ALPHA".into(),
                },
                "hi",
            )
        };
        for kind in [ReceiptKind::Delivered, ReceiptKind::Read] {
            let e =
                receipt_to_cot(&original, kind, "NEXTAK-TEST", None, 1_767_225_660_000).unwrap();
            assert_eq!(e.cot_type, kind.cot_type());
            assert_eq!(e.uid, original.message_id);
            assert!(e
                .detail_xml
                .contains("<marti><dest callsign=\"BRAVO\"/></marti>"));
            let again = CotEvent::from_xml(&e.to_xml()).unwrap();
            assert_eq!(
                cot_to_receipt(&again).unwrap(),
                ChatReceipt {
                    message_id: original.message_id.clone(),
                    kind,
                    from: Some("NEXTAK-TEST".into()),
                }
            );
            // 回條不是聊天訊息。
            assert!(cot_to_chat(&again).is_none());
        }
    }

    #[test]
    fn no_receipt_for_group_chat() {
        assert!(
            receipt_to_cot(&msg(ChatTarget::All, "x"), ReceiptKind::Read, "ME", None, 0).is_err()
        );
    }

    #[test]
    fn receipt_falls_back_to_event_uid() {
        let mut e = chat_to_cot(&msg(ChatTarget::All, "x"), None).unwrap();
        e.cot_type = "b-t-f-r".into();
        e.uid = "MSG-1".into();
        e.detail_xml = "<__chatreceipt id=\"x\"/>".into();
        assert_eq!(cot_to_receipt(&e).unwrap().message_id, "MSG-1");
    }
}
