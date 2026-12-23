//! NexTAK 房間連線：CoT 內容放進房間訊息的 `data`（docs/ROOM-SERVER.md §7）。
//!
//! 房間裡的 uid 是 `NXR-<成員代碼>-<陣營序號>`，換陣營就換 uid。這有兩個作用：
//! - 收到的內容可以和伺服器填寫的寄件者核對，冒用他人身分的內容直接丟棄。
//! - 標記、圖形與路線都記錄建立者，以前（包括其他場次、其他陣營）建立的不會被當成
//!   「自己的」而自動送進目前的陣營。
//!
//! 自助場次的名稱與內容都以場次金鑰加密（§8）。連線雙方對是否加密的認知不一致時直接停止，
//! 避免伺服器以「未加密房間」誘使用戶端送出明文。

use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::{Duration, Instant};

use chrono::Utc;
use nextak_model::{ChatTarget, UnitKind};
use nextak_room::client::{connect, RoomConnection, RoomError};
use nextak_room::seal::SessionKey;
use nextak_room::wire::{
    codes, ClientMsg, Faction, MemberInfo, Role, RoomState, ServerMsg, To, MAX_ACK_BYTES,
    MAX_FRAME_BYTES, MAX_KEY_BYTES, MAX_TTL_S,
};

use crate::chat::{group_target, ALL_CHAT_ROOMS, CHAT_TYPE, SIGNAL_TYPE};
use crate::client::{interpret, ClientEvent, CONNECT_TIMEOUT, POLL};
use crate::cot::{detail_attr, CotEvent};
use crate::exercise::cot_exercise;
use crate::link::{EventLink, Lost};

const UID_PREFIX: &str = "NXR-";
/// JSON 外層與跳脫字元的餘裕。
const MAX_DATA_BYTES: usize = MAX_FRAME_BYTES - 4 * 1024;

/// 位置內容使用的 `key`。
const POSITION_KEY: &str = "pos";
/// 成員異動後等這麼久才回報，合併進場時的大量異動。
const MEMBERS_DELAY: Duration = Duration::from_millis(500);

/// 連線房間所需的資料。
#[derive(Clone)]
pub struct RoomTicket {
    /// `https://` 網址。
    pub url: String,
    /// 入場資格（秘密）。
    pub credential: String,
    /// 場次金鑰（秘密）；一般房間為 None。
    pub key: Option<SessionKey>,
    /// 已收到的訊息紀錄序號，重連時只補收之後的。
    pub after: Arc<AtomicU64>,
}

impl RoomTicket {
    pub fn new(url: String, credential: String, key: Option<SessionKey>) -> Self {
        Self {
            url,
            credential,
            key,
            after: Arc::default(),
        }
    }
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
    /// 自助場次的開場者。
    pub host: bool,
    /// 自助場次（端對端加密）。
    pub session: bool,
}

/// 房間裡的其他成員。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RoomMember {
    /// 伺服器的成員代碼，管理操作使用。
    pub id: String,
    pub uid: String,
    pub name: String,
    pub organizer: bool,
    pub host: bool,
    pub online: bool,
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
    id: String,
    key: Option<SessionKey>,
    name: String,
    state: RoomState,
    factions: Vec<Faction>,
    me: MemberInfo,
    epoch: u64,
    members: HashMap<String, MemberInfo>,
    /// 收到的物件 uid → 寄件成員。
    seen: HashMap<String, String>,
    /// 還沒收到全部回覆的聊天：代號 →（剩餘份數、是否有人收下）。
    waiting: HashMap<String, (usize, bool)>,
    /// 成員清單有異動、尚未回報。
    changed: Option<Instant>,
}

/// 解開成員名稱。解不開時不顯示伺服器給的原文。
fn open_name(key: Option<&SessionKey>, m: &mut MemberInfo) {
    if let Some(k) = key {
        m.name = k.open_name(&m.name).unwrap_or_else(|_| "?".into());
    }
}

/// uid 對應的單一成員範圍。
fn to_member(uid: &str) -> Option<To> {
    member_of(uid).map(|m| To::Member { id: m.to_string() })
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
            host: self.me.host,
            session: self.key.is_some(),
        })
    }

    fn member_list(&self) -> ClientEvent {
        let mut list: Vec<RoomMember> = self
            .members
            .values()
            .map(|m| RoomMember {
                id: m.id.clone(),
                uid: uid_of(m, &self.factions),
                name: m.name.clone(),
                organizer: m.role == Role::Organizer,
                host: m.host,
                online: m.online,
            })
            .collect();
        list.sort_by(|a, b| a.name.cmp(&b.name).then_with(|| a.id.cmp(&b.id)));
        ClientEvent::RoomMembers(list)
    }

    /// 該回報的成員清單。
    fn take_members(&mut self) -> Option<ClientEvent> {
        self.changed.filter(|t| t.elapsed() >= MEMBERS_DELAY)?;
        self.changed = None;
        Some(self.member_list())
    }

    /// 聊天與附屬動作的收件範圍。群組逐一送給目前在房間裡的成員，其他人收不到。
    fn chat_scope(&self, e: &CotEvent, team: &To) -> Vec<To> {
        let id = detail_attr(&e.detail_xml, b"__chat", b"id");
        if id.as_deref() == Some(ALL_CHAT_ROOMS) {
            return vec![team.clone()];
        }
        if let Some(ChatTarget::Group { members, .. }) = group_target(e) {
            return members
                .iter()
                .filter(|u| member_of(u).is_some_and(|m| self.members.contains_key(m)))
                .filter_map(|u| to_member(u))
                .collect();
        }
        id.as_deref().and_then(to_member).into_iter().collect()
    }

    /// 決定要送給誰、怎麼保留。空清單表示不送。
    fn outgoing(&mut self, mut e: CotEvent) -> Vec<ClientMsg> {
        let me = self.uid();
        let organizer = self.me.role == Role::Organizer;
        // 主辦方不屬於任何陣營：內容給全場，自己的位置只給其他主辦方。
        let team = if organizer {
            To::Room
        } else {
            To::Faction {
                // 加密時收件範圍是驗證資料的一部分，必須寫明。
                id: self.key.as_ref().and_then(|_| self.me.faction.clone()),
            }
        };
        let left = (e.stale - Utc::now()).num_seconds();
        let keep = left.clamp(0, i64::from(MAX_TTL_S)) as u32;
        let cot_type = e.cot_type.clone();
        let t = cot_type.as_str();
        let d = &e.detail_xml;
        let attr = |element: &[u8], name: &[u8]| detail_attr(d, element, name);
        let uid = Some(e.uid.clone());
        let mut ack = None;
        let (author, to, key, ttl_s) = match t {
            CHAT_TYPE => {
                ack = attr(b"__chat", b"messageId");
                let to = self.chat_scope(&e, &team);
                (attr(b"chatgrp", b"uid0"), to, None, 0)
            }
            SIGNAL_TYPE => {
                let key = attr(b"__nextak", b"key");
                let ttl = if key.is_some() { MAX_TTL_S } else { 0 };
                if key.is_none() {
                    ack = uid;
                }
                let to = self.chat_scope(&e, &team);
                (attr(b"chatgrp", b"uid0"), to, key, ttl)
            }
            "b-t-f-d" | "b-t-f-r" => {
                let to = attr(b"chatgrp", b"uid0").as_deref().and_then(to_member);
                (attr(b"link", b"uid"), to.into_iter().collect(), None, 0)
            }
            "t-x-d-d" => {
                let Some(target) = attr(b"link", b"uid") else {
                    return Vec::new();
                };
                (Some(me.clone()), vec![team], Some(target), 0)
            }
            crate::route::ROUTE_TYPE => (attr(b"creator", b"uid"), vec![team], uid, keep),
            t if crate::shape::is_shape_type(t) => {
                (attr(b"creator", b"uid"), vec![team], uid, keep)
            }
            t if t.starts_with("b-a-") => {
                // 取消警報後不保留。
                let ttl = if t == "b-a-o-can" { 0 } else { keep };
                (attr(b"link", b"uid"), vec![team], uid, ttl)
            }
            nextak_model::exercise::EXERCISE_COT_TYPE => {
                let actor = cot_exercise(&e).map(|x| x.actor_uid);
                (actor, vec![team], None, 0)
            }
            _ if member_of(&e.uid).is_some() => {
                // 待命時不分享自己的位置。
                if self.state == RoomState::Standby {
                    return Vec::new();
                }
                let to = if organizer { To::Organizers } else { team };
                (uid, vec![to], Some(POSITION_KEY.into()), keep)
            }
            _ => (attr(b"link", b"uid"), vec![team], uid, keep),
        };
        // 以前或換陣營前建立的內容不送，避免把舊陣營的資訊帶進來。
        if author.as_deref() != Some(me.as_str()) {
            return Vec::new();
        }
        if key.as_ref().is_some_and(|k| k.len() > MAX_KEY_BYTES) {
            return Vec::new();
        }
        // 對方以伺服器的成員名稱顯示，這裡只需確保不帶出其他身分。
        if t.starts_with("a-") && member_of(&e.uid).is_some() {
            e.uid = me;
        }
        // 一次性的聊天內容要求回覆並記入房間紀錄，斷線的人之後補收。
        let ack = ack.filter(|a| !a.is_empty() && a.len() <= MAX_ACK_BYTES);
        let xml = e.to_xml();
        let out: Vec<ClientMsg> = to
            .into_iter()
            .filter_map(|to| {
                let data = match &self.key {
                    Some(k) => k.seal(&self.id, &self.me.id, &to, key.as_deref(), &xml),
                    None => xml.clone(),
                };
                (data.len() <= MAX_DATA_BYTES).then(|| ClientMsg::Send {
                    epoch: self.epoch,
                    to,
                    key: key.clone(),
                    ttl_s,
                    log: ack.is_some(),
                    ack: ack.clone(),
                    data,
                })
            })
            .collect();
        if let Some(id) = ack.filter(|_| t == CHAT_TYPE && !out.is_empty()) {
            self.waiting.insert(id, (out.len(), false));
        }
        out
    }

    /// 伺服器對一份聊天的回覆；全部回覆後回報。
    fn answered(&mut self, id: String, accepted: bool) -> Vec<ClientEvent> {
        let Some((left, any)) = self.waiting.get_mut(&id) else {
            return Vec::new();
        };
        *left -= 1;
        *any |= accepted;
        if *left > 0 {
            return Vec::new();
        }
        let ok = *any;
        self.waiting.remove(&id);
        vec![ClientEvent::ChatSent { id, ok }]
    }

    /// 清除符合條件（寄件成員、物件 uid）的物件。
    fn forget(&mut self, which: impl Fn(&str, &str) -> bool) -> Vec<ClientEvent> {
        let gone: Vec<String> = self
            .seen
            .iter()
            .filter(|(uid, m)| which(m, uid))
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
            ServerMsg::Member { mut member } => {
                open_name(self.key.as_ref(), &mut member);
                // 自己的資料改變（例如接手成為開場者）；陣營改變另有通知。
                if member.id == self.me.id {
                    self.me = member;
                    return vec![self.status(false)];
                }
                self.members.insert(member.id.clone(), member);
                self.changed.get_or_insert_with(Instant::now);
                Vec::new()
            }
            ServerMsg::Gone { id } => {
                self.members.remove(&id);
                self.changed.get_or_insert_with(Instant::now);
                self.forget(|m, _| m == id)
            }
            ServerMsg::Faction { faction, epoch } => {
                self.me.faction = faction;
                self.epoch = epoch;
                self.members.clear();
                self.waiting.clear();
                self.changed.get_or_insert_with(Instant::now);
                let mut out = self.forget(|_, _| true);
                out.push(self.status(true));
                out
            }
            ServerMsg::State { state } => {
                self.state = state;
                let mut out = Vec::new();
                if state == RoomState::Standby {
                    out = self.forget(|_, uid| member_of(uid).is_some());
                }
                out.push(self.status(false));
                out
            }
            ServerMsg::Msg {
                from,
                to,
                key,
                data,
                ..
            } => {
                let data = match &self.key {
                    Some(k) => match k.open(&self.id, &from, &to, key.as_deref(), &data) {
                        Ok(d) => d,
                        Err(_) => return Vec::new(),
                    },
                    None => data,
                };
                self.relayed(&from, &to, key.as_deref(), &data)
            }
            ServerMsg::Ack { id } => self.answered(id, true),
            // 換陣營或送太快時由上層稍後重送；其他原因重送也不會成功。
            ServerMsg::Error {
                code,
                ack: Some(id),
            } if code != codes::RATE_LIMITED && code != codes::STALE_FACTION => {
                self.answered(id, false)
            }
            ServerMsg::Request { request } => vec![ClientEvent::JoinRequest(request)],
            ServerMsg::RequestGone { id } => vec![ClientEvent::JoinRequestGone(id)],
            ServerMsg::Hello { .. } | ServerMsg::Error { .. } | ServerMsg::Bye { .. } => Vec::new(),
        }
    }

    fn relayed(&mut self, from: &str, to: &To, key: Option<&str>, data: &str) -> Vec<ClientEvent> {
        let Some(sender) = self.members.get(from) else {
            return Vec::new();
        };
        let name = sender.name.clone();
        let trusted = sender.host || sender.role == Role::Organizer;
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
                        if *id == self.me.id {
                            if let Some(g) = group_target(&e) {
                                m.target = g;
                            }
                        } else {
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
                ClientEvent::ChatSignal { mut signal, .. } => {
                    // `key` 由伺服器用來保留與取代，內外必須一致。
                    if signal.sender_uid != sender_uid || signal.key.as_deref() != key {
                        continue;
                    }
                    match to {
                        To::Member { id } if *id != self.me.id => continue,
                        To::Member { .. } => {}
                        _ => signal.target = ChatTarget::All,
                    }
                    out.push(ClientEvent::ChatSignal { signal, trusted });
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
    after: Arc<AtomicU64>,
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
        let after = t.after.load(Ordering::Relaxed);
        let mut conn =
            connect(&t.url, &t.credential, after, CONNECT_TIMEOUT, POLL).map_err(lost)?;
        let until = Instant::now() + CONNECT_TIMEOUT;
        loop {
            match conn.poll().map_err(lost)? {
                Some(ServerMsg::Hello {
                    room_id,
                    room_name,
                    state,
                    factions,
                    mut me,
                    epoch,
                    sealed,
                    ..
                }) => {
                    let name = match &t.key {
                        Some(k) if sealed => k.open_name(&room_name).ok(),
                        None if !sealed => Some(room_name),
                        _ => None,
                    }
                    .ok_or(Lost {
                        code: "ROOM_KEY_INVALID".into(),
                        detail: String::new(),
                        fatal: true,
                    })?;
                    open_name(t.key.as_ref(), &mut me);
                    let view = RoomView {
                        id: room_id,
                        key: t.key.clone(),
                        name,
                        state,
                        factions,
                        me,
                        epoch,
                        members: HashMap::new(),
                        seen: HashMap::new(),
                        waiting: HashMap::new(),
                        changed: Some(Instant::now()),
                    };
                    let ready = vec![view.status(true)];
                    return Ok(Self {
                        conn,
                        view,
                        ready,
                        after: t.after.clone(),
                    });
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
        for m in self.view.outgoing(e) {
            self.conn.send(&m).map_err(lost)?;
        }
        Ok(())
    }

    fn poll(&mut self) -> Result<Vec<ClientEvent>, Lost> {
        if !self.ready.is_empty() {
            return Ok(std::mem::take(&mut self.ready));
        }
        let mut out = match self.conn.poll().map_err(lost)? {
            Some(ServerMsg::Bye { code }) => return Err(bye(code)),
            Some(m) => {
                if let ServerMsg::Msg { seq: Some(seq), .. } = &m {
                    self.after.fetch_max(*seq, Ordering::Relaxed);
                }
                self.view.incoming(m)
            }
            None => Vec::new(),
        };
        out.extend(self.view.take_members());
        Ok(out)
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
            host: false,
        }
    }

    fn view(me: MemberInfo) -> RoomView {
        let f = |id: &str, name: &str| Faction {
            id: id.into(),
            name: name.into(),
        };
        RoomView {
            id: "room".into(),
            key: None,
            name: "早場".into(),
            state: RoomState::Active,
            factions: vec![f("red", "紅隊"), f("blue", "藍隊")],
            me,
            epoch: 1,
            members: HashMap::new(),
            seen: HashMap::new(),
            waiting: HashMap::new(),
            changed: None,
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
            ext: None,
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
            battery: None,
            timestamp_ms: now(),
            stale_ms: now() + 120_000,
        };
        position_to_cot_with(&p, None, Default::default()).unwrap()
    }

    fn sent(v: &mut RoomView, e: CotEvent) -> Option<(To, Option<String>, u32)> {
        v.outgoing(e).pop().map(|m| {
            let ClientMsg::Send { to, key, ttl_s, .. } = m;
            (to, key, ttl_s)
        })
    }

    fn receive(v: &mut RoomView, from: &str, to: To, e: &CotEvent) -> Vec<ClientEvent> {
        v.incoming(ServerMsg::Msg {
            from: from.into(),
            to,
            key: None,
            seq: None,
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
        let mut v = view(info("me", Role::Player, Some("red")));
        let me = v.uid();
        let (to, key, ttl) = sent(&mut v, marker("M1", &me)).unwrap();
        assert_eq!((to, key.as_deref()), (TEAM, Some("M1")));
        assert!((500..=600).contains(&ttl));
        // 以前的標記、其他陣營時的標記與聊天都不送。
        assert_eq!(sent(&mut v, marker("M2", "NEXTAK-0001")), None);
        assert_eq!(sent(&mut v, marker("M3", "NXR-me-1")), None);
        assert_eq!(sent(&mut v, chat("NXR-me-1", ChatTarget::All)), None);
        assert_eq!(sent(&mut v, position("NEXTAK-0001")), None);
        assert_eq!(
            sent(&mut v, position(&me)).unwrap().1.as_deref(),
            Some("pos")
        );
        let del = delete_cot(&me, "M1", "a-f-G", now());
        assert_eq!(sent(&mut v, del), Some((TEAM, Some("M1".into()), 0)));
    }

    #[test]
    fn chat_addresses() {
        let mut v = view(info("me", Role::Player, Some("red")));
        let dm = |uid: &str| ChatTarget::Direct {
            uid: uid.into(),
            callsign: "x".into(),
        };
        let me = v.uid();
        assert_eq!(sent(&mut v, chat(&me, ChatTarget::All)).unwrap().0, TEAM);
        let to = sent(&mut v, chat(&me, dm("NXR-peer-0"))).unwrap().0;
        assert_eq!(to, To::Member { id: "peer".into() });
        assert_eq!(sent(&mut v, chat(&me, dm("ANDROID-1"))), None);
        // 主辦方對全場說話，自己的位置不讓玩家看到。
        let mut v = view(info("org", Role::Organizer, None));
        let me = v.uid();
        assert_eq!(
            sent(&mut v, chat(&me, ChatTarget::All)).unwrap().0,
            To::Room
        );
        assert_eq!(sent(&mut v, position(&me)).unwrap().0, To::Organizers);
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
        let key = SessionKey::generate();
        let t = RoomTicket::new(
            "https://room.example.com".into(),
            "secret".into(),
            Some(key),
        );
        assert!(!format!("{t:?}").contains("secret"));
    }

    fn members(v: &mut RoomView, ids: &[&str]) {
        for id in ids {
            let member = info(id, Role::Player, Some("red"));
            v.incoming(ServerMsg::Member { member });
        }
    }

    #[test]
    fn standby_shares_no_position() {
        let mut v = view(info("me", Role::Player, Some("red")));
        members(&mut v, &["a"]);
        receive(&mut v, "a", TEAM, &position("NXR-a-0"));
        receive(&mut v, "a", TEAM, &marker("M1", "NXR-a-0"));
        let out = v.incoming(ServerMsg::State {
            state: RoomState::Standby,
        });
        // 隊友位置移除，標記保留。
        assert_eq!(out.len(), 2);
        assert_eq!(out[0], ClientEvent::UnitRemoved("NXR-a-0".into()));
        let me = v.uid();
        assert!(v.outgoing(position(&me)).is_empty());
        assert_eq!(v.outgoing(chat(&me, ChatTarget::All)).len(), 1);
    }

    #[test]
    fn group_chat_goes_only_to_present_members() {
        let mut v = view(info("me", Role::Player, Some("red")));
        members(&mut v, &["a", "b", "c"]);
        let group = |uids: &[&str]| ChatTarget::Group {
            id: "g".into(),
            name: "一隊".into(),
            members: uids.iter().map(|u| u.to_string()).collect(),
        };
        let me = v.uid();
        let out = v.outgoing(chat(&me, group(&[&me, "NXR-a-0", "NXR-b-0", "NXR-gone-0"])));
        let to: Vec<_> = out
            .iter()
            .map(|ClientMsg::Send { to, log, .. }| (to.clone(), *log))
            .collect();
        let member = |id: &str| (To::Member { id: id.into() }, true);
        assert_eq!(to, [member("a"), member("b")]);
        // 兩份都有結果才回報；一份失敗仍算送出。
        assert!(v.incoming(ServerMsg::Ack { id: "m1".into() }).is_empty());
        let failed = ServerMsg::Error {
            code: codes::NOT_ALLOWED.into(),
            ack: Some("m1".into()),
        };
        let sent = ClientEvent::ChatSent {
            id: "m1".into(),
            ok: true,
        };
        assert_eq!(v.incoming(failed), [sent]);
        // 收到群組訊息時對象是群組，不是私訊。
        let target = group(&["NXR-a-0", "NXR-me-0", "NXR-b-0"]);
        let e = chat("NXR-a-0", target.clone());
        let got = receive(&mut v, "a", To::Member { id: "me".into() }, &e);
        assert!(matches!(&got[..], [ClientEvent::Chat(m)] if m.target == target));
    }

    #[test]
    fn sealed_sessions_hide_content_and_bind_sender() {
        let key = SessionKey::generate();
        let sealed_view = |me: &str| {
            let mut v = view(info(me, Role::Player, Some("red")));
            v.key = Some(key.clone());
            for id in ["a", "b", "c"].into_iter().filter(|id| *id != me) {
                let member = MemberInfo {
                    name: key.seal_name(id),
                    ..info(id, Role::Player, Some("red"))
                };
                v.incoming(ServerMsg::Member { member });
            }
            v
        };
        let (mut a, mut b) = (sealed_view("a"), sealed_view("b"));
        let uid = a.uid();
        let sent = a.outgoing(chat(&uid, ChatTarget::All)).pop();
        let Some(ClientMsg::Send { to, data, .. }) = sent else {
            panic!("沒有送出")
        };
        let red = To::Faction {
            id: Some("red".into()),
        };
        assert_eq!(to, red);
        assert!(!data.contains("GeoChat"));
        let relay = |from: &str, to: &To| ServerMsg::Msg {
            from: from.into(),
            to: to.clone(),
            key: None,
            seq: None,
            data: data.clone(),
        };
        // 伺服器改寄件者或收件範圍都解不開。
        assert!(b.incoming(relay("c", &red)).is_empty());
        assert!(b.incoming(relay("a", &To::Room)).is_empty());
        let got = b.incoming(relay("a", &red));
        assert!(matches!(&got[..], [ClientEvent::Chat(m)] if m.sender_callsign == "a"));
    }

    #[test]
    fn signals_carry_trust_from_server_roles() {
        let mut v = view(info("me", Role::Player, Some("red")));
        members(&mut v, &["a"]);
        let host = MemberInfo {
            host: true,
            ..info("h", Role::Player, Some("red"))
        };
        v.incoming(ServerMsg::Member { member: host });
        let pin = |uid: &str| {
            crate::chat::signal_to_cot(&nextak_model::ChatSignal {
                id: "s".into(),
                sender_uid: uid.into(),
                target: ChatTarget::All,
                key: Some("chat.pin".into()),
                json: "{}".into(),
                timestamp_ms: now(),
            })
            .unwrap()
        };
        let mut trust = |from: &str, uid: &str, key: Option<&str>| {
            let got = v.incoming(ServerMsg::Msg {
                from: from.into(),
                to: TEAM,
                key: key.map(Into::into),
                seq: None,
                data: pin(uid).to_xml(),
            });
            match &got[..] {
                [ClientEvent::ChatSignal { trusted, .. }] => Some(*trusted),
                [] => None,
                other => panic!("{other:?}"),
            }
        };
        let key = Some("chat.pin");
        assert_eq!(trust("h", "NXR-h-0", key), Some(true));
        assert_eq!(trust("a", "NXR-a-0", key), Some(false));
        assert_eq!(trust("a", "NXR-h-0", key), None);
        assert_eq!(trust("a", "NXR-a-0", None), None);
        let me = v.uid();
        let sent = sent(&mut v, pin(&me)).unwrap();
        assert_eq!(sent, (TEAM, Some("chat.pin".into()), MAX_TTL_S));
    }
}
