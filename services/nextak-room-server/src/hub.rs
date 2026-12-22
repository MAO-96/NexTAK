//! 房間、入場資格與分送規則。所有權限判斷集中在這裡。
//!
//! 看得到的範圍：
//! - 主辦方看得到所有成員與所有內容。
//! - 玩家看得到自己、同陣營的人與主辦方；待分配的玩家只看得到自己與主辦方。
//!
//! 每個操作都在同一把鎖內完成，所以「換陣營」與「轉送」不會交錯：操作回傳之後，
//! 該玩家不會再收到舊陣營的內容。

use std::collections::{HashMap, HashSet};
use std::sync::{Arc, Mutex, MutexGuard};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use nextak_room::wire::{
    codes, ClientMsg, Faction, MemberInfo, Role, RoomState, ServerMsg, To, MAX_KEY_BYTES,
    MAX_TTL_S, PROTOCOL_VERSION,
};
use serde::{Deserialize, Serialize};

use crate::outbox::Outbox;
use crate::store::{MemberRow, RoomRow, Store};
use crate::{token, Error};

const MAX_NAME_CHARS: usize = 64;
const MAX_FACTIONS: usize = 8;
const MAX_CAPACITY: u32 = 2_000;
/// 每名成員可保留的內容。
const MAX_RETAINED_KEYS: usize = 256;
const MAX_RETAINED_BYTES: usize = 1024 * 1024;
/// 送出速率：可瞬間送出的則數與每秒補充的則數。
const RATE_BURST: f64 = 200.0;
const RATE_PER_S: f64 = 20.0;

/// 建立房間的參數。
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct NewRoom {
    pub name: String,
    /// 玩家人數上限（不含主辦方）。
    pub capacity: u32,
    pub factions: Vec<Faction>,
}

/// 修改房間；省略的欄位不變。
#[derive(Debug, Clone, Default, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RoomPatch {
    pub name: Option<String>,
    pub capacity: Option<u32>,
    pub state: Option<RoomState>,
}

/// 新增成員的參數。
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct NewMember {
    pub name: String,
    pub role: Role,
    #[serde(default)]
    pub faction: Option<String>,
    /// 上層服務的代號。同一房間以相同代號重送時回傳同一名成員，不會重複計入人數。
    #[serde(default, rename = "ref")]
    pub external_ref: Option<String>,
}

/// 一名成員的陣營分配。`faction` 為 `null` 表示待分配。
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Assignment {
    pub member: String,
    pub faction: Option<String>,
}

/// 新成員與入場資格。資格只在此時回傳，伺服器不保存原文。
#[derive(Debug, Clone, Serialize)]
pub struct Admission {
    pub member: MemberInfo,
    pub credential: String,
}

/// 房間現況。
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct RoomView {
    pub id: String,
    pub name: String,
    pub state: RoomState,
    pub capacity: u32,
    pub factions: Vec<Faction>,
    /// 已入場的玩家數（含暫時斷線）。
    pub players: u32,
    /// 目前連線中的玩家數。
    pub players_online: u32,
}

struct Retained {
    to: To,
    data: String,
    expires: Instant,
}

struct Conn {
    id: u64,
    outbox: Arc<Outbox>,
}

struct Member {
    row: MemberRow,
    epoch: u64,
    conn: Option<Conn>,
    retained: HashMap<String, Retained>,
    tokens: f64,
    refilled: Instant,
}

impl Member {
    fn new(row: MemberRow) -> Self {
        Self {
            row,
            epoch: 1,
            conn: None,
            retained: HashMap::new(),
            tokens: RATE_BURST,
            refilled: Instant::now(),
        }
    }

    fn info(&self) -> MemberInfo {
        MemberInfo {
            id: self.row.id.clone(),
            name: self.row.name.clone(),
            role: self.row.role,
            faction: self.row.faction.clone(),
            online: self.conn.is_some(),
        }
    }

    fn push(&self, msg: &ServerMsg) {
        if let Some(c) = &self.conn {
            c.outbox.push(msg);
        }
    }

    fn take_token(&mut self) -> bool {
        let now = Instant::now();
        let gained = now.duration_since(self.refilled).as_secs_f64() * RATE_PER_S;
        self.tokens = (self.tokens + gained).min(RATE_BURST);
        self.refilled = now;
        if self.tokens < 1.0 {
            return false;
        }
        self.tokens -= 1.0;
        true
    }
}

/// `viewer` 是否看得到 `subject` 這名成員。
fn sees(viewer: &MemberRow, subject: &MemberRow) -> bool {
    viewer.id == subject.id
        || viewer.role == Role::Organizer
        || subject.role == Role::Organizer
        || (viewer.faction.is_some() && viewer.faction == subject.faction)
}

/// `viewer` 是否應收到 `sender` 送往 `to` 的內容。`to` 已由 [`resolve`] 檢查過。
fn receives(viewer: &MemberRow, sender: &MemberRow, to: &To) -> bool {
    if viewer.id == sender.id {
        return false;
    }
    if viewer.role == Role::Organizer {
        return true;
    }
    match to {
        To::Faction { id } => id.is_some() && *id == viewer.faction,
        To::Member { id } => *id == viewer.id && sees(viewer, sender),
        To::Organizers => false,
        To::Room => true,
    }
}

struct Room {
    row: RoomRow,
    members: HashMap<String, Member>,
}

impl Room {
    fn view(&self) -> RoomView {
        let players = || self.members.values().filter(|m| m.row.role == Role::Player);
        RoomView {
            id: self.row.id.clone(),
            name: self.row.name.clone(),
            state: self.row.state,
            capacity: self.row.capacity,
            factions: self.row.factions.clone(),
            players: players().count() as u32,
            players_online: players().filter(|m| m.conn.is_some()).count() as u32,
        }
    }

    fn check_faction(&self, f: &Option<String>) -> Result<(), Error> {
        match f {
            Some(f) if !self.row.factions.iter().any(|x| x.id == *f) => {
                Err(Error::Refused(codes::FACTION_UNKNOWN))
            }
            _ => Ok(()),
        }
    }

    /// 通知看得到 `id` 的其他人：成員有變更。
    fn announce(&self, id: &str) {
        let Some(m) = self.members.get(id) else {
            return;
        };
        let msg = ServerMsg::Member { member: m.info() };
        for v in self.members.values() {
            if v.row.id != id && sees(&v.row, &m.row) {
                v.push(&msg);
            }
        }
    }

    /// 送出 `id` 看得到的成員與仍有效的保留內容。
    fn send_snapshot(&self, id: &str) {
        let Some(me) = self.members.get(id) else {
            return;
        };
        let now = Instant::now();
        for m in self.members.values() {
            if m.row.id != id && sees(&me.row, &m.row) {
                me.push(&ServerMsg::Member { member: m.info() });
            }
        }
        for m in self.members.values() {
            for (key, r) in &m.retained {
                if r.expires > now && receives(&me.row, &m.row, &r.to) {
                    me.push(&ServerMsg::Msg {
                        from: m.row.id.clone(),
                        to: r.to.clone(),
                        key: Some(key.clone()),
                        data: r.data.clone(),
                    });
                }
            }
        }
    }

    /// 檢查收件範圍並補上省略的陣營。
    fn resolve(&self, sender: &MemberRow, to: To) -> Result<To, Error> {
        let denied = Err(Error::Refused(codes::NOT_ALLOWED));
        let organizer = sender.role == Role::Organizer;
        match to {
            To::Faction { id: None } => Ok(To::Faction {
                id: sender.faction.clone(),
            }),
            To::Faction { id } => {
                if !organizer && id != sender.faction {
                    return denied;
                }
                self.check_faction(&id)?;
                Ok(To::Faction { id })
            }
            To::Member { id } => match self.members.get(&id) {
                Some(m) if sees(sender, &m.row) => Ok(To::Member { id }),
                _ => denied,
            },
            To::Organizers => Ok(To::Organizers),
            To::Room if organizer => Ok(To::Room),
            To::Room => denied,
        }
    }

    fn close_all(&mut self, code: &str) {
        for m in self.members.values_mut() {
            if let Some(c) = m.conn.take() {
                c.outbox.close(code);
            }
            m.retained.clear();
        }
    }
}

struct Inner {
    store: Store,
    rooms: HashMap<String, Room>,
    /// 資格雜湊 → （房間、成員）。
    credentials: HashMap<[u8; 32], (String, String)>,
    next_conn: u64,
}

impl Inner {
    fn room(&mut self, id: &str) -> Result<&mut Room, Error> {
        self.rooms
            .get_mut(id)
            .ok_or(Error::Refused(codes::ROOM_NOT_FOUND))
    }

    fn drop_room(&mut self, id: &str) -> Result<(), Error> {
        self.room(id)?;
        self.store.delete_room(id)?;
        if let Some(mut r) = self.rooms.remove(id) {
            r.close_all(codes::ROOM_ENDED);
        }
        self.credentials.retain(|_, (room, _)| room != id);
        Ok(())
    }
}

/// 一條已通過驗證的連線。
#[derive(Clone)]
pub struct Session {
    room: String,
    member: String,
    conn: u64,
    pub outbox: Arc<Outbox>,
}

pub struct Hub {
    inner: Mutex<Inner>,
}

fn clean_name(s: &str) -> Result<String, Error> {
    let s = s.trim();
    if s.is_empty() || s.chars().count() > MAX_NAME_CHARS || s.chars().any(char::is_control) {
        return Err(Error::Refused(codes::BAD_REQUEST));
    }
    Ok(s.to_string())
}

fn check_capacity(n: u32) -> Result<u32, Error> {
    if (1..=MAX_CAPACITY).contains(&n) {
        Ok(n)
    } else {
        Err(Error::Refused(codes::BAD_REQUEST))
    }
}

fn unix_now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs() as i64)
}

impl Hub {
    pub fn new(store: Store) -> Result<Self, Error> {
        let (room_rows, member_rows) = store.load()?;
        let mut rooms: HashMap<String, Room> = room_rows
            .into_iter()
            .map(|row| {
                let members = HashMap::new();
                (row.id.clone(), Room { row, members })
            })
            .collect();
        let mut credentials = HashMap::new();
        for m in member_rows {
            if let Some(r) = rooms.get_mut(&m.room_id) {
                credentials.insert(m.credential_hash, (m.room_id.clone(), m.id.clone()));
                r.members.insert(m.id.clone(), Member::new(m));
            }
        }
        Ok(Self {
            inner: Mutex::new(Inner {
                store,
                rooms,
                credentials,
                next_conn: 1,
            }),
        })
    }

    fn lock(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap()
    }

    // ---- 管理介面 ----

    pub fn create_room(&self, new: NewRoom) -> Result<RoomView, Error> {
        let bad = Err(Error::Refused(codes::BAD_REQUEST));
        if new.factions.is_empty() || new.factions.len() > MAX_FACTIONS {
            return bad;
        }
        let mut seen = HashSet::new();
        let mut factions = Vec::new();
        for f in &new.factions {
            let f = Faction {
                id: clean_name(&f.id)?,
                name: clean_name(&f.name)?,
            };
            if !seen.insert(f.id.clone()) {
                return bad;
            }
            factions.push(f);
        }
        let row = RoomRow {
            id: token::new_id(),
            name: clean_name(&new.name)?,
            capacity: check_capacity(new.capacity)?,
            state: RoomState::Standby,
            factions,
            ended_at: None,
        };
        let mut g = self.lock();
        g.store.save_room(&row)?;
        let room = Room {
            row,
            members: HashMap::new(),
        };
        let view = room.view();
        g.rooms.insert(view.id.clone(), room);
        Ok(view)
    }

    pub fn rooms(&self) -> Vec<RoomView> {
        let mut v: Vec<_> = self.lock().rooms.values().map(Room::view).collect();
        v.sort_by(|a, b| a.name.cmp(&b.name).then_with(|| a.id.cmp(&b.id)));
        v
    }

    pub fn room(&self, id: &str) -> Result<RoomView, Error> {
        Ok(self.lock().room(id)?.view())
    }

    /// 修改房間。結束後不能再改狀態；結束時立即中斷所有連線並清除保留內容。
    pub fn update_room(&self, id: &str, patch: RoomPatch) -> Result<RoomView, Error> {
        let mut g = self.lock();
        let g = &mut *g;
        let room = g
            .rooms
            .get_mut(id)
            .ok_or(Error::Refused(codes::ROOM_NOT_FOUND))?;
        let mut row = room.row.clone();
        if let Some(n) = &patch.name {
            row.name = clean_name(n)?;
        }
        if let Some(c) = patch.capacity {
            row.capacity = check_capacity(c)?;
        }
        if let Some(s) = patch.state {
            if row.state == RoomState::Ended && s != RoomState::Ended {
                return Err(Error::Refused(codes::ROOM_ENDED));
            }
            if s == RoomState::Ended && row.ended_at.is_none() {
                row.ended_at = Some(unix_now());
            }
            row.state = s;
        }
        g.store.save_room(&row)?;
        let changed = row.state != room.row.state;
        room.row = row;
        if changed {
            if room.row.state == RoomState::Ended {
                room.close_all(codes::ROOM_ENDED);
            } else {
                let msg = ServerMsg::State {
                    state: room.row.state,
                };
                for m in room.members.values() {
                    m.push(&msg);
                }
            }
        }
        Ok(room.view())
    }

    pub fn delete_room(&self, id: &str) -> Result<(), Error> {
        self.lock().drop_room(id)
    }

    /// 刪除結束超過 `keep` 的房間與成員資料，回傳刪除數。
    pub fn purge_ended(&self, keep: Duration) -> Result<usize, Error> {
        let limit = unix_now().saturating_sub(keep.as_secs() as i64);
        let mut g = self.lock();
        let old: Vec<String> = g
            .rooms
            .values()
            .filter(|r| r.row.ended_at.is_some_and(|t| t <= limit))
            .map(|r| r.row.id.clone())
            .collect();
        for id in &old {
            g.drop_room(id)?;
        }
        Ok(old.len())
    }

    pub fn members(&self, room: &str) -> Result<Vec<MemberInfo>, Error> {
        let mut g = self.lock();
        let mut v: Vec<_> = g.room(room)?.members.values().map(Member::info).collect();
        v.sort_by(|a, b| a.name.cmp(&b.name).then_with(|| a.id.cmp(&b.id)));
        Ok(v)
    }

    /// 新增成員並發給入場資格。
    ///
    /// `ref` 已存在時換發同一名成員的資格，舊資格立即失效、舊連線中斷；人數、名稱與陣營不變。
    pub fn admit(&self, room_id: &str, new: NewMember) -> Result<Admission, Error> {
        let name = clean_name(&new.name)?;
        let external_ref = new.external_ref.as_deref().map(clean_name).transpose()?;
        let credential = token::new_credential();
        let hash = token::hash(&credential);
        let mut g = self.lock();
        let g = &mut *g;
        let room = g
            .rooms
            .get_mut(room_id)
            .ok_or(Error::Refused(codes::ROOM_NOT_FOUND))?;
        if room.row.state == RoomState::Ended {
            return Err(Error::Refused(codes::ROOM_ENDED));
        }

        let existing = external_ref.as_ref().and_then(|r| {
            room.members
                .values_mut()
                .find(|m| m.row.external_ref.as_ref() == Some(r))
        });
        if let Some(m) = existing {
            if m.row.role != new.role {
                return Err(Error::Refused(codes::BAD_REQUEST));
            }
            let mut row = m.row.clone();
            row.credential_hash = hash;
            g.store.save_members(std::slice::from_ref(&row))?;
            g.credentials.remove(&m.row.credential_hash);
            g.credentials
                .insert(hash, (room_id.to_string(), row.id.clone()));
            m.row = row;
            let id = m.row.id.clone();
            if let Some(c) = m.conn.take() {
                c.outbox.close(codes::REPLACED);
            }
            let member = m.info();
            room.announce(&id);
            return Ok(Admission { member, credential });
        }

        room.check_faction(&new.faction)?;
        if new.role == Role::Player && room.view().players >= room.row.capacity {
            return Err(Error::Refused(codes::ROOM_FULL));
        }
        let row = MemberRow {
            id: token::new_id(),
            room_id: room_id.to_string(),
            name,
            role: new.role,
            faction: new.faction,
            external_ref,
            credential_hash: hash,
        };
        g.store.save_members(std::slice::from_ref(&row))?;
        let m = Member::new(row);
        let member = m.info();
        g.credentials
            .insert(hash, (room_id.to_string(), member.id.clone()));
        room.members.insert(member.id.clone(), m);
        room.announce(&member.id);
        Ok(Admission { member, credential })
    }

    /// 移除成員：資格立即失效、連線中斷，其他人收到離開通知。
    pub fn remove_member(&self, room_id: &str, member: &str) -> Result<(), Error> {
        let mut g = self.lock();
        let g = &mut *g;
        let room = g
            .rooms
            .get_mut(room_id)
            .ok_or(Error::Refused(codes::ROOM_NOT_FOUND))?;
        if !room.members.contains_key(member) {
            return Err(Error::Refused(codes::MEMBER_NOT_FOUND));
        }
        g.store.delete_member(member)?;
        if let Some(m) = room.members.remove(member) {
            g.credentials.remove(&m.row.credential_hash);
            if let Some(c) = &m.conn {
                c.outbox.close(codes::REMOVED);
            }
            let gone = ServerMsg::Gone { id: member.into() };
            for v in room.members.values() {
                if sees(&v.row, &m.row) {
                    v.push(&gone);
                }
            }
        }
        Ok(())
    }

    /// 一次分配多名成員的陣營；任何一筆無效就全部不變。
    pub fn assign(&self, room_id: &str, list: &[Assignment]) -> Result<Vec<MemberInfo>, Error> {
        let mut g = self.lock();
        let g = &mut *g;
        let room = g
            .rooms
            .get_mut(room_id)
            .ok_or(Error::Refused(codes::ROOM_NOT_FOUND))?;
        if room.row.state == RoomState::Ended {
            return Err(Error::Refused(codes::ROOM_ENDED));
        }
        let mut seen = HashSet::new();
        let mut rows = Vec::new();
        for a in list {
            room.check_faction(&a.faction)?;
            let m = room
                .members
                .get(&a.member)
                .ok_or(Error::Refused(codes::MEMBER_NOT_FOUND))?;
            if !seen.insert(&a.member) {
                return Err(Error::Refused(codes::BAD_REQUEST));
            }
            if m.row.faction != a.faction {
                let mut row = m.row.clone();
                row.faction = a.faction.clone();
                rows.push(row);
            }
        }
        g.store.save_members(&rows)?;

        // 先記下變更前誰看得到誰，再一次套用，最後才通知，避免中間狀態外洩。
        let moved: Vec<String> = rows.iter().map(|r| r.id.clone()).collect();
        let mut lost: Vec<(String, String)> = Vec::new();
        for id in &moved {
            let subject = &room.members[id].row;
            for v in room.members.values() {
                if v.row.id != *id && sees(&v.row, subject) {
                    lost.push((v.row.id.clone(), id.clone()));
                }
            }
        }
        for row in rows {
            if let Some(m) = room.members.get_mut(&row.id) {
                m.row = row;
                m.epoch += 1;
                // 舊陣營的標記不可跟著帶進新陣營；App 會依需要重送。
                m.retained.clear();
                if let Some(c) = &m.conn {
                    c.outbox.clear();
                }
            }
        }
        for (viewer, subject) in &lost {
            // 自己也換陣營的人會收到完整的新內容，不需逐一通知。
            if !moved.contains(viewer) {
                // 主辦方一直看得到，但仍須清掉舊內容；接著的 announce 會重新加入。
                room.members[viewer].push(&ServerMsg::Gone {
                    id: subject.clone(),
                });
            }
        }
        for id in &moved {
            let m = &room.members[id];
            m.push(&ServerMsg::Faction {
                faction: m.row.faction.clone(),
                epoch: m.epoch,
            });
        }
        for id in &moved {
            room.send_snapshot(id);
        }
        for id in &moved {
            let m = &room.members[id];
            let msg = ServerMsg::Member { member: m.info() };
            for v in room.members.values() {
                if !moved.contains(&v.row.id) && sees(&v.row, &m.row) {
                    v.push(&msg);
                }
            }
        }
        Ok(moved.iter().map(|id| room.members[id].info()).collect())
    }

    // ---- 玩家介面 ----

    /// 以入場資格建立連線。同一資格只允許一條連線，新的取代舊的。
    pub fn connect(&self, credential: &str) -> Result<Session, Error> {
        let hash = token::hash(credential);
        let mut g = self.lock();
        let g = &mut *g;
        let (room_id, member_id) = g
            .credentials
            .get(&hash)
            .cloned()
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        let room = g
            .rooms
            .get_mut(&room_id)
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        if room.row.state == RoomState::Ended {
            return Err(Error::Refused(codes::ROOM_ENDED));
        }
        let m = room
            .members
            .get_mut(&member_id)
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        let conn = g.next_conn;
        g.next_conn += 1;
        let outbox = Arc::new(Outbox::default());
        let old = m.conn.replace(Conn {
            id: conn,
            outbox: outbox.clone(),
        });
        m.push(&ServerMsg::Hello {
            protocol: PROTOCOL_VERSION,
            room_id: room.row.id.clone(),
            room_name: room.row.name.clone(),
            state: room.row.state,
            factions: room.row.factions.clone(),
            me: m.info(),
            epoch: m.epoch,
        });
        match old {
            Some(c) => c.outbox.close(codes::REPLACED),
            None => room.announce(&member_id),
        }
        room.send_snapshot(&member_id);
        Ok(Session {
            room: room_id,
            member: member_id,
            conn,
            outbox,
        })
    }

    /// 連線結束。成員仍在房間內，保留內容到期前重連的人仍收得到。
    pub fn disconnect(&self, s: &Session) {
        let mut g = self.lock();
        let Ok(room) = g.room(&s.room) else { return };
        let Some(m) = room.members.get_mut(&s.member) else {
            return;
        };
        if m.conn.as_ref().is_some_and(|c| c.id == s.conn) {
            m.conn = None;
            room.announce(&s.member);
        }
    }

    /// 處理玩家送來的訊息。錯誤代碼由呼叫端回給該玩家。
    pub fn handle(&self, s: &Session, msg: ClientMsg) -> Result<(), Error> {
        let ClientMsg::Send {
            epoch,
            to,
            key,
            ttl_s,
            data,
        } = msg;
        let mut g = self.lock();
        let room = g.room(&s.room)?;
        let m = room
            .members
            .get_mut(&s.member)
            .filter(|m| m.conn.as_ref().is_some_and(|c| c.id == s.conn))
            .ok_or(Error::Refused(codes::REPLACED))?;
        if !m.take_token() {
            return Err(Error::Refused(codes::RATE_LIMITED));
        }
        if epoch != m.epoch {
            return Err(Error::Refused(codes::STALE_FACTION));
        }
        if ttl_s > MAX_TTL_S
            || key
                .as_ref()
                .is_some_and(|k| k.is_empty() || k.len() > MAX_KEY_BYTES)
            || (key.is_none() && ttl_s > 0)
        {
            return Err(Error::Refused(codes::BAD_REQUEST));
        }
        let sender = m.row.clone();
        let to = room.resolve(&sender, to)?;

        let mut result = Ok(());
        if let (Some(k), Some(m)) = (&key, room.members.get_mut(&s.member)) {
            let now = Instant::now();
            m.retained.remove(k);
            m.retained.retain(|_, r| r.expires > now);
            if ttl_s > 0 {
                let bytes: usize = m.retained.values().map(|r| r.data.len()).sum();
                if m.retained.len() >= MAX_RETAINED_KEYS || bytes + data.len() > MAX_RETAINED_BYTES
                {
                    // 仍即時轉送，只是晚到的人拿不到。
                    result = Err(Error::Refused(codes::RETAIN_LIMIT));
                } else {
                    m.retained.insert(
                        k.clone(),
                        Retained {
                            to: to.clone(),
                            data: data.clone(),
                            expires: now + Duration::from_secs(ttl_s.into()),
                        },
                    );
                }
            }
        }
        let out = ServerMsg::Msg {
            from: sender.id.clone(),
            to: to.clone(),
            key,
            data,
        };
        for v in room.members.values() {
            if receives(&v.row, &sender, &to) {
                v.push(&out);
            }
        }
        result
    }
}

#[cfg(test)]
#[path = "hub_tests.rs"]
mod tests;
