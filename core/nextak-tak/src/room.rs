//! NexTAK 房間連線：CoT 內容放進房間訊息的 `data`（docs/ROOM-SERVER.md §7）。
//!
//! 房間裡的 uid 是 `NXR-<成員代碼>-<陣營序號>`，換陣營就換 uid。這有兩個作用：
//! - 收到的內容可以和伺服器填寫的寄件者核對，冒用他人身分的內容直接丟棄。
//! - 標記、圖形與路線都記錄建立者，以前（包括其他場次、其他陣營）建立的不會被當成
//!   「自己的」而自動送進目前的陣營。

use std::collections::HashMap;
use std::time::Instant;

use chrono::Utc;
use nextak_model::{ChatTarget, UnitKind};
use nextak_room::client::{connect, RoomConnection, RoomError};
use nextak_room::wire::{
    codes, ClientMsg, Faction, MemberInfo, Role, RoomState, ServerMsg, To, MAX_FRAME_BYTES,
    MAX_KEY_BYTES, MAX_TTL_S,
};

use crate::chat::{ALL_CHAT_ROOMS, CHAT_TYPE};
use crate::client::{interpret, ClientEvent, CONNECT_TIMEOUT, POLL};
use crate::cot::{detail_attr, CotEvent};
use crate::exercise::cot_exercise;
use crate::link::{EventLink, Lost};

const UID_PREFIX: &str = "NXR-";
/// JSON 外層與跳脫字元的餘裕。
const MAX_DATA_BYTES: usize = MAX_FRAME_BYTES - 4 * 1024;

/// 連線房間所需的資料。
#[derive(Clone, PartialEq, Eq)]
pub struct RoomTicket {
    /// `https://` 網址。
    pub url: String,
    /// 入場資格（秘密）。
    pub credential: String,
}

impl std::fmt::Debug for RoomTicket {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("RoomTicket")
            .field("url", &self.url)
            .finish_non_exhaustive()
    }
}

/// 目前房間與自己的狀態。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RoomStatus {
    pub name: String,
    /// `standby` 或 `active`。
    pub state: String,
    pub organizer: bool,
    /// 自己的陣營名稱；待分配為 `None`。
    pub faction: Option<String>,
    /// 自己在房間裡的 uid 與呼號。
    pub uid: String,
    pub callsign: String,
    /// 剛（重新）進入或換了陣營：先前收到的成員與物件必須清除；`uid` 也不同時，
    /// 表示陣營已改變，聊天紀錄一併清除。
    pub reset: bool,
}

/// 房間 uid 對應的成員代碼。
fn member_of(uid: &str) -> Option<&str> {
    uid.strip_prefix(UID_PREFIX)?
        .rsplit_once('-')
        .map(|(m, _)| m)
}

fn uid_of(m: &MemberInfo, factions: &[Faction]) -> String {
    let n = m
        .faction
        .as_ref()
        .and_then(|f| factions.iter().position(|x| x.id == *f));
    match n {
        Some(n) => format!("{UID_PREFIX}{}-{n}", m.id),
        None => format!("{UID_PREFIX}{}-x", m.id),
    }
}

/// 不涉及連線的部分，方便測試。
struct RoomView {
    name: String,
    state: RoomState,
    factions: Vec<Faction>,
    me: MemberInfo,
    epoch: u64,
    members: HashMap<String, MemberInfo>,
    /// 收到的物件 uid → 寄件成員。
    seen: HashMap<String, String>,
}

impl RoomView {
    fn uid(&self) -> String {
        uid_of(&self.me, &self.factions)
    }

    fn status(&self, reset: bool) -> ClientEvent {
        let faction = self.me.faction.as_ref().map(|id| {
            self.factions
                .iter()
                .find(|f| f.id == *id)
                .map_or_else(|| id.clone(), |f| f.name.clone())
        });
        ClientEvent::Room(RoomStatus {
            name: self.name.clone(),
            state: self.state.as_str().into(),
            organizer: self.me.role == Role::Organizer,
            faction,
            uid: self.uid(),
            callsign: self.me.name.clone(),
            reset,
        })
    }

    /// 決定要送給誰、怎麼保留。`None` 表示不送。
    fn outgoing(&self, mut e: CotEvent) -> Option<ClientMsg> {
        let me = self.uid();
        let organizer = self.me.role == Role::Organizer;
        // 主辦方不屬於任何陣營：內容給全場，自己的位置只給其他主辦方。
        let team = if organizer {
            To::Room
        } else {
            To::Faction { id: None }
        };
        let left = (e.stale - Utc::now()).num_seconds();
        let keep = left.clamp(0, i64::from(MAX_TTL_S)) as u32;
        let t = e.cot_type.as_str();
        let d = &e.detail_xml;
        let direct = |uid: Option<String>| {
            uid.as_deref()
                .and_then(member_of)
                .map(|m| To::Member { id: m.to_string() })
        };
        let (author, to, key, ttl_s) = match t {
            CHAT_TYPE => {
                let to = match detail_attr(d, b"__chat", b"id")? {
                    id if id == ALL_CHAT_ROOMS => team,
                    id => direct(Some(id))?,
                };
                (detail_attr(d, b"chatgrp", b"uid0"), to, None, 0)
            }
            "b-t-f-d" | "b-t-f-r" => {
                let to = direct(detail_attr(d, b"chatgrp", b"uid0"))?;
                (detail_attr(d, b"link", b"uid"), to, None, 0)
            }
            "t-x-d-d" => {
                let key = detail_attr(d, b"link", b"uid")?;
                (Some(me.clone()), team, Some(key), 0)
            }
            crate::route::ROUTE_TYPE => (
                detail_attr(d, b"creator", b"uid"),
                team,
                Some(e.uid.clone()),
                keep,
            ),
            t if crate::shape::is_shape_type(t) => (
                detail_attr(d, b"creator", b"uid"),
                team,
                Some(e.uid.clone()),
                keep,
            ),
            t if t.starts_with("b-a-") => {
                // 取消警報後不保留。
                let ttl = if t == "b-a-o-can" { 0 } else { keep };
                let author = detail_attr(d, b"link", b"uid");
                (author, team, Some(e.uid.clone()), ttl)
            }
            nextak_model::exercise::EXERCISE_COT_TYPE => {
                (cot_exercise(&e).map(|x| x.actor_uid), team, None, 0)
            }
            _ if member_of(&e.uid).is_some() => {
                let to = if organizer { To::Organizers } else { team };
                (Some(e.uid.clone()), to, Some("pos".into()), keep)
            }
            _ => (
                detail_attr(d, b"link", b"uid"),
                team,
                Some(e.uid.clone()),
                keep,
            ),
        };
        // 以前或換陣營前建立的內容不送，避免把舊陣營的資訊帶進來。
        if author.as_deref() != Some(me.as_str()) {
            return None;
        }
        if key.as_ref().is_some_and(|k| k.len() > MAX_KEY_BYTES) {
            return None;
        }
        // 對方以伺服器的成員名稱顯示，這裡只需確保不帶出其他身分。
        if e.cot_type.starts_with("a-") && member_of(&e.uid).is_some() {
            e.uid = me;
        }
        let data = e.to_xml();
        (data.len() <= MAX_DATA_BYTES).then_some(ClientMsg::Send {
            epoch: self.epoch,
            to,
            key,
            ttl_s,
            data,
        })
    }

    /// 清除某人（或所有人）送來的物件。
    fn forget(&mut self, from: Option<&str>) -> Vec<ClientEvent> {
        let gone: Vec<String> = self
            .seen
            .iter()
            .filter(|(_, m)| from.is_none_or(|f| f == *m))
            .map(|(uid, _)| uid.clone())
            .collect();
        gone.into_iter()
            .map(|uid| {
                self.seen.remove(&uid);
                ClientEvent::UnitRemoved(uid)
            })
            .collect()
    }

    fn incoming(&mut self, msg: ServerMsg) -> Vec<ClientEvent> {
        match msg {
            ServerMsg::Member { member } => {
                self.members.insert(member.id.clone(), member);
                Vec::new()
            }
            ServerMsg::Gone { id } => {
                self.members.remove(&id);
                self.forget(Some(&id))
            }
            ServerMsg::Faction { faction, epoch } => {
                self.me.faction = faction;
                self.epoch = epoch;
                self.members.clear();
                let mut out = self.forget(None);
                out.push(self.status(true));
                out
            }
            ServerMsg::State { state } => {
                self.state = state;
                vec![self.status(false)]
            }
            ServerMsg::Msg { from, to, data, .. } => self.relayed(&from, &to, &data),
            ServerMsg::Hello { .. } | ServerMsg::Error { .. } | ServerMsg::Bye { .. } => Vec::new(),
        }
    }

    fn relayed(&mut self, from: &str, to: &To, data: &str) -> Vec<ClientEvent> {
        let Some(sender) = self.members.get(from) else {
            return Vec::new();
        };
        let name = sender.name.clone();
        let sender_uid = uid_of(sender, &self.factions);
        let Ok(e) = CotEvent::from_xml(data) else {
            return Vec::new();
        };
        let me = self.uid();
        let mut out = Vec::new();
        for ev in interpret(&e, &me) {
            match ev {
                ClientEvent::Unit(mut u) => {
                    let person = u.kind == UnitKind::Contact || member_of(&u.report.uid).is_some();
                    if person {
                        if u.report.uid != sender_uid {
                            continue;
                        }
                        u.report.callsign = name.clone();
                    }
                    if self.claim(&u.report.uid, from) {
                        out.push(ClientEvent::Unit(u));
                    }
                }
                ClientEvent::Route(r) => {
                    if self.claim(&r.uid, from) {
                        out.push(ClientEvent::Route(r));
                    }
                }
                ClientEvent::Shape(s) => {
                    if self.claim(&s.uid, from) {
                        out.push(ClientEvent::Shape(s));
                    }
                }
                // 只有原寄件者能刪除自己的物件。
                ClientEvent::UnitRemoved(uid) => {
                    if self.seen.get(&uid).is_some_and(|m| m == from) {
                        self.seen.remove(&uid);
                        out.push(ClientEvent::UnitRemoved(uid));
                    }
                }
                ClientEvent::Chat(mut m) => {
                    if m.sender_uid != sender_uid {
                        continue;
                    }
                    m.sender_callsign = name.clone();
                    if let To::Member { id } = to {
                        if *id != self.me.id {
                            // 主辦方看到玩家之間的私訊：放在公開聊天室並標明雙方。
                            let peer = self.members.get(id).map_or("?", |p| p.name.as_str());
                            m.sender_callsign = format!("{name} → {peer}");
                            m.target = ChatTarget::All;
                        }
                    } else {
                        m.target = ChatTarget::All;
                    }
                    out.push(ClientEvent::Chat(m));
                }
                ClientEvent::ChatReceipt(mut r) => {
                    if matches!(to, To::Member { id } if *id == self.me.id) {
                        r.from = Some(sender_uid.clone());
                        out.push(ClientEvent::ChatReceipt(r));
                    }
                }
                ClientEvent::Exercise(x) if x.actor_uid == sender_uid => {
                    out.push(ClientEvent::Exercise(x));
                }
                ClientEvent::Emergency(a) if a.author_uid == sender_uid => {
                    out.push(ClientEvent::Emergency(a));
                }
                _ => {}
            }
        }
        out
    }

    /// 物件屬於第一個送出的人；別人不能用同一個 uid 覆蓋。
    fn claim(&mut self, uid: &str, from: &str) -> bool {
        match self.seen.get(uid) {
            Some(owner) => owner == from,
            None => {
                self.seen.insert(uid.into(), from.into());
                true
            }
        }
    }
}

pub(crate) struct RoomLink {
    conn: RoomConnection,
    view: RoomView,
    /// 尚未交給上層的事件。
    ready: Vec<ClientEvent>,
}

fn lost(e: RoomError) -> Lost {
    Lost {
        code: e.code().into(),
        detail: e.to_string(),
        fatal: e.is_final(),
    }
}

fn bye(code: String) -> Lost {
    let fatal = matches!(
        code.as_str(),
        codes::REMOVED | codes::REPLACED | codes::ROOM_ENDED
    );
    Lost {
        code,
        detail: String::new(),
        fatal,
    }
}

impl RoomLink {
    pub fn open(t: &RoomTicket) -> Result<Self, Lost> {
        let mut conn = connect(&t.url, &t.credential, CONNECT_TIMEOUT, POLL).map_err(lost)?;
        let until = Instant::now() + CONNECT_TIMEOUT;
        loop {
            match conn.poll().map_err(lost)? {
                Some(ServerMsg::Hello {
                    room_name,
                    state,
                    factions,
                    me,
                    epoch,
                    ..
                }) => {
                    let view = RoomView {
                        name: room_name,
                        state,
                        factions,
                        me,
                        epoch,
                        members: HashMap::new(),
                        seen: HashMap::new(),
                    };
                    let ready = vec![view.status(true)];
                    return Ok(Self { conn, view, ready });
                }
                Some(ServerMsg::Bye { code }) => return Err(bye(code)),
                _ if Instant::now() > until => {
                    return Err(Lost::retry("NET_TIMEOUT", String::new()));
                }
                _ => {}
            }
        }
    }
}

impl EventLink for RoomLink {
    fn send(&mut self, e: CotEvent) -> Result<(), Lost> {
        match self.view.outgoing(e) {
            Some(m) => self.conn.send(&m).map_err(lost),
            None => Ok(()),
        }
    }

    fn poll(&mut self) -> Result<Vec<ClientEvent>, Lost> {
        if !self.ready.is_empty() {
            return Ok(std::mem::take(&mut self.ready));
        }
        match self.conn.poll().map_err(lost)? {
            Some(ServerMsg::Bye { code }) => Err(bye(code)),
            Some(m) => Ok(self.view.incoming(m)),
            None => Ok(Vec::new()),
        }
    }

    fn needs_ping(&self) -> bool {
        false
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use nextak_model::{ChatMessage, MapMarker, MarkerAffiliation, PositionReport};

    use crate::chat::chat_to_cot;
    use crate::mapping::position_to_cot_with;
    use crate::marker::marker_to_cot;
    use crate::route::delete_cot;

    fn info(id: &str, role: Role, faction: Option<&str>) -> MemberInfo {
        MemberInfo {
            id: id.into(),
            name: format!("{id}-名稱"),
            role,
            faction: faction.map(Into::into),
            online: true,
        }
    }

    fn view(me: MemberInfo) -> RoomView {
        let f = |id: &str, name: &str| Faction {
            id: id.into(),
            name: name.into(),
        };
        RoomView {
            name: "早場".into(),
            state: RoomState::Active,
            factions: vec![f("red", "紅隊"), f("blue", "藍隊")],
            me,
            epoch: 1,
            members: HashMap::new(),
            seen: HashMap::new(),
        }
    }

    fn now() -> i64 {
        Utc::now().timestamp_millis()
    }

    fn chat(from: &str, to: ChatTarget) -> CotEvent {
        let m = ChatMessage {
            message_id: "m1".into(),
            sender_uid: from.into(),
            sender_callsign: "自稱的名字".into(),
            target: to,
            text: "哈囉".into(),
            timestamp_ms: now(),
        };
        chat_to_cot(&m, None).unwrap()
    }

    fn marker(uid: &str, creator: &str) -> CotEvent {
        marker_to_cot(&MapMarker {
            uid: uid.into(),
            name: "集合點".into(),
            affiliation: MarkerAffiliation::Friendly,
            lat: 25.0,
            lon: 121.0,
            remarks: String::new(),
            creator_uid: creator.into(),
            creator_callsign: "x".into(),
            timestamp_ms: now(),
            stale_ms: now() + 600_000,
        })
        .unwrap()
    }

    fn position(uid: &str) -> CotEvent {
        let p = PositionReport {
            uid: uid.into(),
            callsign: "自稱的名字".into(),
            lat: 25.0,
            lon: 121.0,
            hae_m: None,
            accuracy_m: None,
            timestamp_ms: now(),
            stale_ms: now() + 120_000,
        };
        position_to_cot_with(&p, None, Default::default()).unwrap()
    }

    fn sent(v: &RoomView, e: CotEvent) -> Option<(To, Option<String>, u32)> {
        v.outgoing(e).map(|m| {
            let ClientMsg::Send { to, key, ttl_s, .. } = m;
            (to, key, ttl_s)
        })
    }

    fn receive(v: &mut RoomView, from: &str, to: To, e: &CotEvent) -> Vec<ClientEvent> {
        v.incoming(ServerMsg::Msg {
            from: from.into(),
            to,
            key: None,
            data: e.to_xml(),
        })
    }

    const TEAM: To = To::Faction { id: None };

    #[test]
    fn uid_follows_faction_and_survives_dashes() {
        let mut v = view(info("a-b_c", Role::Player, Some("blue")));
        assert_eq!(v.uid(), "NXR-a-b_c-1");
        assert_eq!(member_of(&v.uid()), Some("a-b_c"));
        v.me.faction = None;
        assert_eq!(v.uid(), "NXR-a-b_c-x");
        assert_eq!(member_of("NEXTAK-0001"), None);
    }

    #[test]
    fn only_content_made_in_this_faction_is_sent() {
        let v = view(info("me", Role::Player, Some("red")));
        let me = v.uid();
        let (to, key, ttl) = sent(&v, marker("M1", &me)).unwrap();
        assert_eq!((to, key.as_deref()), (TEAM, Some("M1")));
        assert!((500..=600).contains(&ttl));
        // 以前的標記、其他陣營時的標記與聊天都不送。
        assert_eq!(sent(&v, marker("M2", "NEXTAK-0001")), None);
        assert_eq!(sent(&v, marker("M3", "NXR-me-1")), None);
        assert_eq!(sent(&v, chat("NXR-me-1", ChatTarget::All)), None);
        assert_eq!(sent(&v, position("NEXTAK-0001")), None);
        assert_eq!(sent(&v, position(&me)).unwrap().1.as_deref(), Some("pos"));
        let del = delete_cot(&me, "M1", "a-f-G", now());
        assert_eq!(sent(&v, del), Some((TEAM, Some("M1".into()), 0)));
    }

    #[test]
    fn chat_addresses() {
        let v = view(info("me", Role::Player, Some("red")));
        let dm = |uid: &str| ChatTarget::Direct {
            uid: uid.into(),
            callsign: "x".into(),
        };
        let me = v.uid();
        assert_eq!(sent(&v, chat(&me, ChatTarget::All)).unwrap().0, TEAM);
        let to = sent(&v, chat(&me, dm("NXR-peer-0"))).unwrap().0;
        assert_eq!(to, To::Member { id: "peer".into() });
        assert_eq!(sent(&v, chat(&me, dm("ANDROID-1"))), None);
        // 主辦方對全場說話，自己的位置不讓玩家看到。
        let v = view(info("org", Role::Organizer, None));
        assert_eq!(
            sent(&v, chat(&v.uid(), ChatTarget::All)).unwrap().0,
            To::Room
        );
        assert_eq!(sent(&v, position(&v.uid())).unwrap().0, To::Organizers);
    }

    #[test]
    fn impersonation_is_dropped_and_names_come_from_server() {
        let mut v = view(info("me", Role::Player, Some("red")));
        for id in ["a", "b"] {
            let member = info(id, Role::Player, Some("red"));
            v.incoming(ServerMsg::Member { member });
        }
        let got = receive(&mut v, "a", TEAM, &position("NXR-a-0"));
        assert!(matches!(&got[..], [ClientEvent::Unit(u)] if u.report.callsign == "a-名稱"));
        assert!(receive(&mut v, "a", TEAM, &position("NXR-b-0")).is_empty());
        assert!(receive(&mut v, "a", TEAM, &position("ANDROID-1")).is_empty());
        assert!(receive(&mut v, "a", TEAM, &chat("NXR-b-0", ChatTarget::All)).is_empty());
        let got = receive(&mut v, "a", TEAM, &chat("NXR-a-0", ChatTarget::All));
        assert!(matches!(&got[..], [ClientEvent::Chat(m)] if m.sender_callsign == "a-名稱"));
        assert!(receive(&mut v, "陌生人", TEAM, &position("NXR-a-0")).is_empty());

        // 別人不能覆蓋或刪除 a 的標記。
        assert_eq!(
            receive(&mut v, "a", TEAM, &marker("M1", "NXR-a-0")).len(),
            1
        );
        assert!(receive(&mut v, "b", TEAM, &marker("M1", "NXR-b-0")).is_empty());
        let del = delete_cot("x", "M1", "a-f-G", now());
        assert!(receive(&mut v, "b", TEAM, &del).is_empty());
        assert_eq!(
            receive(&mut v, "a", TEAM, &del),
            [ClientEvent::UnitRemoved("M1".into())]
        );
    }

    #[test]
    fn leaving_and_switching_clear_content() {
        let mut v = view(info("me", Role::Player, Some("red")));
        for id in ["a", "b"] {
            let member = info(id, Role::Player, Some("red"));
            v.incoming(ServerMsg::Member { member });
            let uid = format!("NXR-{id}-0");
            receive(&mut v, id, TEAM, &position(&uid));
            receive(&mut v, id, TEAM, &marker(&format!("M-{id}"), &uid));
        }
        let gone = v.incoming(ServerMsg::Gone { id: "a".into() });
        assert_eq!(gone.len(), 2);
        assert!(gone.contains(&ClientEvent::UnitRemoved("M-a".into())));
        let out = v.incoming(ServerMsg::Faction {
            faction: Some("blue".into()),
            epoch: 2,
        });
        assert_eq!(out.len(), 3);
        let Some(ClientEvent::Room(s)) = out.last() else {
            panic!("{out:?}")
        };
        assert_eq!((s.uid.as_str(), s.reset), ("NXR-me-1", true));
        assert_eq!(s.faction.as_deref(), Some("藍隊"));
        // 換邊後才到的舊隊友內容不會顯示。
        assert!(receive(&mut v, "b", TEAM, &position("NXR-b-0")).is_empty());
    }

    #[test]
    fn organizer_sees_private_messages_labelled() {
        let mut v = view(info("org", Role::Organizer, None));
        for id in ["a", "b"] {
            let member = info(id, Role::Player, Some("red"));
            v.incoming(ServerMsg::Member { member });
        }
        let dm = ChatTarget::Direct {
            uid: "NXR-b-0".into(),
            callsign: "b".into(),
        };
        let got = receive(
            &mut v,
            "a",
            To::Member { id: "b".into() },
            &chat("NXR-a-0", dm),
        );
        assert!(matches!(
            &got[..],
            [ClientEvent::Chat(m)] if m.sender_callsign == "a-名稱 → b-名稱"
                && m.target == ChatTarget::All
        ));
    }

    #[test]
    fn credential_is_not_in_debug_output() {
        let t = RoomTicket {
            url: "https://room.example.com".into(),
            credential: "secret".into(),
        };
        assert!(!format!("{t:?}").contains("secret"));
    }
}
