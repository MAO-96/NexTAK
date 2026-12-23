//! 玩家自助開的場次（docs/ROOM-SERVER.md §8）。
//!
//! 場次就是只有一個陣營的房間：名稱、呼號與內容都是密文，伺服器只知道人數與時間。
//! 開場者是一般玩家，另外能切換狀態、移除成員、換邀請與結束場次。

use super::*;
use crate::store::SessionRow;
use nextak_room::wire::JoinRequest;

/// 自助場次唯一的陣營。
const TEAM: &str = "all";
/// 密文名稱（base64url）的長度上限：64 個字最多 256 位元組，加上 nonce 與標籤。
const MAX_SEALED_NAME: usize = 400;
const MAX_LISTING_CHARS: usize = 40;
const MAX_REQUESTS: usize = 20;
const MAX_SEALED_ANSWER: usize = 1_000;
/// 加入申請保留多久。
pub const REQUEST_TTL: Duration = Duration::from_secs(15 * 60);
const LISTING_CODE_TTL: Duration = Duration::from_secs(120);

/// 開場。名稱與呼號由用戶端加密。
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct NewSession {
    pub name: String,
    pub callsign: String,
    /// 這支手機的隨機秘密；同一支手機重新加入時沿用同一名成員。
    pub device: String,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct JoinSession {
    pub invite: String,
    pub callsign: String,
    pub device: String,
}

/// 開場結果。`credential` 與 `invite` 只在此時回傳。
#[derive(Debug, Clone, Serialize)]
pub struct Opened {
    pub room: String,
    pub credential: String,
    pub invite: String,
}

/// 開場者可修改的項目；省略的欄位不變。
#[derive(Debug, Clone, Default, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SessionPatch {
    pub name: Option<String>,
    pub state: Option<RoomState>,
    /// 只接受 `false`：不再公開。公開要經過大廳服務（[`Hub::publish`]）。
    pub listed: Option<bool>,
}

/// 申請者用來查詢結果的權杖，只回傳一次。
#[derive(Debug, Clone, Serialize)]
pub struct RequestTicket {
    pub token: String,
}

/// 附件的存放位置。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BlobPlace {
    pub id: String,
    pub dir: PathBuf,
}

impl BlobPlace {
    pub fn path(&self) -> PathBuf {
        self.dir.join(&self.id)
    }
}

/// 等待處理的加入申請。只在記憶體。
pub(super) struct Pending {
    name: String,
    public_key: String,
    token: [u8; 32],
    created: Instant,
    /// 開場者以申請者公鑰包好的邀請。
    answer: Option<String>,
}

impl Pending {
    fn expired(&self) -> bool {
        self.created.elapsed() > REQUEST_TTL
    }
}

fn refused<T>(code: &'static str) -> Result<T, Error> {
    Err(Error::Refused(code))
}

fn base64url(s: &str) -> bool {
    s.bytes()
        .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}

fn sealed_name(s: String) -> Result<String, Error> {
    if s.is_empty() || s.len() > MAX_SEALED_NAME || !base64url(&s) {
        return refused(codes::BAD_REQUEST);
    }
    Ok(s)
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// 裝置秘密 → 成員的 `ref`。伺服器不保存原文。
fn device_ref(device: &str) -> Result<String, Error> {
    if !(20..=200).contains(&device.len()) {
        return refused(codes::BAD_REQUEST);
    }
    Ok(format!("dev:{}", hex(&token::hash(device))))
}

impl Room {
    /// 把等待中的申請送給剛連上的開場者。
    pub(super) fn send_requests(&self, id: &str) {
        let Some(m) = self.members.get(id).filter(|m| m.row.host) else {
            return;
        };
        for (id, p) in &self.requests {
            if p.answer.is_none() && !p.expired() {
                m.push(&ServerMsg::Request {
                    request: JoinRequest {
                        id: id.clone(),
                        name: p.name.clone(),
                        public_key: p.public_key.clone(),
                    },
                });
            }
        }
    }

    fn to_host(&self, msg: &ServerMsg) {
        for m in self.members.values().filter(|m| m.row.host) {
            m.push(msg);
        }
    }

    fn listing(&self) -> Option<&String> {
        self.row.session.as_ref().and_then(|s| s.listing.as_ref())
    }
}

impl Inner {
    /// 資格對應的自助場次成員。
    fn session_member(&mut self, credential: &str) -> Result<(&mut Room, String), Error> {
        let (room, member) = self
            .credentials
            .get(&token::hash(credential))
            .cloned()
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        let room = self.room(&room)?;
        if room.row.session.is_none() {
            return refused(codes::NOT_ALLOWED);
        }
        Ok((room, member))
    }

    /// 只有開場者可用的操作；場次結束後不可再操作。
    fn hosted(&mut self, credential: &str) -> Result<(&mut Room, String), Error> {
        let (room, member) = self.session_member(credential)?;
        if room.row.state == RoomState::Ended {
            return refused(codes::ROOM_ENDED);
        }
        if !room.members.get(&member).is_some_and(|m| m.row.host) {
            return refused(codes::NOT_ALLOWED);
        }
        Ok((room, member))
    }

    fn invited(&mut self, invite: &str) -> Result<&mut Room, Error> {
        let hash = token::hash(invite);
        // 邀請碼有 256 位元，逐一比對只是查找，不需要另外建索引。
        self.rooms
            .values_mut()
            .find(|r| {
                r.row
                    .session
                    .as_ref()
                    .is_some_and(|s| token::same(&s.invite_hash, &hash))
            })
            .ok_or(Error::Refused(codes::CODE_INVALID))
    }

    /// 移除成員並通知其他人；開場者離開時交給最早加入的人。
    fn depart(&mut self, room_id: &str, member: &str, code: &str) -> Result<(), Error> {
        let room = self
            .rooms
            .get_mut(room_id)
            .ok_or(Error::Refused(codes::ROOM_NOT_FOUND))?;
        let Some(leaving) = room.members.get(member) else {
            return refused(codes::MEMBER_NOT_FOUND);
        };
        let heir = leaving.row.host.then(|| {
            room.members
                .values()
                .filter(|m| m.row.id != member)
                .min_by_key(|m| m.row.joined_at)
                .map(|m| MemberRow {
                    host: true,
                    ..m.row.clone()
                })
        });
        if let Some(Some(h)) = &heir {
            self.store.save_members(std::slice::from_ref(h))?;
        }
        self.store.delete_member(member)?;
        if let Some(m) = room.members.remove(member) {
            self.credentials.remove(&m.row.credential_hash);
            if let Some(c) = &m.conn {
                c.outbox.close(code);
            }
            for v in room.members.values() {
                v.push(&ServerMsg::Gone { id: member.into() });
            }
        }
        if let Some(Some(h)) = heir {
            room.set_member(h);
        }
        Ok(())
    }
}

impl Room {
    /// 換上新的成員資料，通知所有人（包括本人）。
    fn set_member(&mut self, row: MemberRow) {
        let id = row.id.clone();
        if let Some(m) = self.members.get_mut(&id) {
            m.row = row;
        }
        if let Some(m) = self.members.get(&id) {
            m.push(&ServerMsg::Member { member: m.info() });
        }
        self.announce(&id);
        self.send_requests(&id);
    }
}

impl Hub {
    /// 玩家自行開場。
    pub fn open_session(&self, new: NewSession) -> Result<Opened, Error> {
        let name = sealed_name(new.name)?;
        let callsign = sealed_name(new.callsign)?;
        let external_ref = device_ref(&new.device)?;
        let credential = token::new_credential();
        let invite = token::new_credential();
        let mut g = self.lock();
        let g = &mut *g;
        if g.limits.max_sessions == 0 {
            return refused(codes::SESSIONS_OFF);
        }
        let open = g.rooms.values().filter(|r| r.row.session.is_some());
        if open.count() >= g.limits.max_sessions {
            return refused(codes::SERVER_BUSY);
        }
        let row = RoomRow {
            id: token::new_id(),
            name,
            capacity: g.limits.session_capacity.clamp(1, MAX_CAPACITY),
            state: RoomState::Standby,
            factions: vec![Faction {
                id: TEAM.into(),
                name: TEAM.into(),
            }],
            ended_at: None,
            session: Some(SessionRow {
                invite_hash: token::hash(&invite),
                listing: None,
                banned: Vec::new(),
                used_at: unix_now(),
            }),
        };
        let host = MemberRow {
            id: token::new_id(),
            room_id: row.id.clone(),
            name: callsign,
            role: Role::Player,
            faction: Some(TEAM.into()),
            external_ref: Some(external_ref),
            credential_hash: token::hash(&credential),
            host: true,
            joined_at: unix_micros(),
        };
        g.store.save_room(&row)?;
        g.store.save_members(std::slice::from_ref(&host))?;
        let id = row.id.clone();
        g.credentials
            .insert(host.credential_hash, (id.clone(), host.id.clone()));
        let mut room = Room::new(row);
        room.members.insert(host.id.clone(), Member::new(host, 0));
        g.rooms.insert(id.clone(), room);
        Ok(Opened {
            room: id,
            credential,
            invite,
        })
    }

    /// 以邀請加入。同一支手機重送時換發資格，不會重複占名額。
    pub fn join_session(&self, join: JoinSession) -> Result<Admission, Error> {
        let name = sealed_name(join.callsign)?;
        let external_ref = device_ref(&join.device)?;
        let mut g = self.lock();
        let room = g.invited(&join.invite)?;
        if room.row.state == RoomState::Ended {
            return refused(codes::ROOM_ENDED);
        }
        let session = room.row.session.as_ref();
        if session.is_some_and(|s| s.banned.contains(&external_ref)) {
            return refused(codes::REMOVED);
        }
        let id = room.row.id.clone();
        let new = NewMember {
            name: name.clone(),
            role: Role::Player,
            faction: Some(TEAM.into()),
            external_ref: Some(external_ref),
        };
        let mut admitted = g.admit(&id, new)?;
        // 重新加入時可能改了呼號。
        if admitted.member.name != name {
            let room = g.room(&id)?;
            if let Some(m) = room.members.get(&admitted.member.id) {
                let mut row = m.row.clone();
                row.name = name.clone();
                g.store.save_members(std::slice::from_ref(&row))?;
                g.room(&id)?.set_member(row);
                admitted.member.name = name;
            }
        }
        Ok(admitted)
    }

    /// 開場者修改場次。
    pub fn patch_session(&self, credential: &str, p: SessionPatch) -> Result<RoomView, Error> {
        let name = p.name.map(sealed_name).transpose()?;
        if p.listed == Some(true) {
            return refused(codes::BAD_REQUEST);
        }
        let mut g = self.lock();
        let (room, _) = g.hosted(credential)?;
        let mut row = room.row.clone();
        if let Some(n) = name {
            row.name = n;
        }
        if let Some(s) = p.state {
            row.state = s;
            if s == RoomState::Ended {
                row.ended_at = Some(unix_now());
            }
        }
        if p.listed == Some(false) || row.state == RoomState::Ended {
            if let Some(s) = &mut row.session {
                s.listing = None;
            }
        }
        g.store.save_room(&row)?;
        let room = g.room(&row.id)?;
        let changed = row.state != room.row.state;
        room.row = row;
        if room.listing().is_none() {
            room.requests.clear();
        }
        if changed {
            room.enter_state(room.row.state);
        }
        Ok(room.view())
    }

    fn change_invite(g: &mut Inner, room_id: &str, ban: Option<String>) -> Result<String, Error> {
        let invite = token::new_credential();
        let room = g.room(room_id)?;
        let mut row = room.row.clone();
        if let Some(s) = &mut row.session {
            s.invite_hash = token::hash(&invite);
            s.banned.extend(ban);
        }
        g.store.save_room(&row)?;
        g.room(room_id)?.row = row;
        Ok(invite)
    }

    /// 換新邀請，舊的立即失效；已加入的人不受影響。
    pub fn rotate_invite(&self, credential: &str) -> Result<String, Error> {
        let mut g = self.lock();
        let id = g.hosted(credential)?.0.row.id.clone();
        Self::change_invite(&mut g, &id, None)
    }

    /// 移除成員，該手機不能再加入，並換新邀請。
    pub fn kick(&self, credential: &str, member: &str) -> Result<String, Error> {
        let mut g = self.lock();
        let (room, me) = g.hosted(credential)?;
        if member == me {
            return refused(codes::BAD_REQUEST);
        }
        let ban = room
            .members
            .get(member)
            .ok_or(Error::Refused(codes::MEMBER_NOT_FOUND))?
            .row
            .external_ref
            .clone();
        let id = room.row.id.clone();
        let invite = Self::change_invite(&mut g, &id, ban)?;
        g.depart(&id, member, codes::REMOVED)?;
        Ok(invite)
    }

    /// 把開場者身分交給另一名成員。
    pub fn hand_over(&self, credential: &str, member: &str) -> Result<(), Error> {
        let mut g = self.lock();
        let (room, me) = g.hosted(credential)?;
        if member == me {
            return Ok(());
        }
        let id = room.row.id.clone();
        let row = |m: &str, host| {
            room.members
                .get(m)
                .map(|m| MemberRow {
                    host,
                    ..m.row.clone()
                })
                .ok_or(Error::Refused(codes::MEMBER_NOT_FOUND))
        };
        let rows = [row(&me, false)?, row(member, true)?];
        g.store.save_members(&rows)?;
        let room = g.room(&id)?;
        for r in rows {
            room.set_member(r);
        }
        Ok(())
    }

    /// 離開場次並讓出名額。最後一人離開時刪除場次。
    pub fn leave_session(&self, credential: &str) -> Result<(), Error> {
        let mut g = self.lock();
        let (room, me) = g.session_member(credential)?;
        let id = room.row.id.clone();
        if room.members.len() == 1 {
            return g.drop_room(&id);
        }
        g.depart(&id, &me, codes::REMOVED)
    }

    // ---- 公開到大廳 ----

    /// 開場者取得一次性代碼，交給大廳服務證明自己是開場者。
    pub fn listing_code(&self, credential: &str) -> Result<String, Error> {
        let code = token::new_credential();
        let mut g = self.lock();
        let (room, _) = g.hosted(credential)?;
        room.listing_code = Some((token::hash(&code), Instant::now() + LISTING_CODE_TTL));
        Ok(code)
    }

    /// 大廳服務（管理介面）以代碼把場次公開。`title` 是明文，由開場者另外填寫。
    pub fn publish(&self, code: &str, title: &str) -> Result<RoomView, Error> {
        let title = clean_name(title)?;
        if title.chars().count() > MAX_LISTING_CHARS {
            return refused(codes::BAD_REQUEST);
        }
        let hash = token::hash(code);
        let mut g = self.lock();
        let g = &mut *g;
        let room = g
            .rooms
            .values_mut()
            .find(|r| {
                r.listing_code
                    .is_some_and(|(h, until)| token::same(&h, &hash) && until > Instant::now())
            })
            .ok_or(Error::Refused(codes::CODE_INVALID))?;
        room.listing_code = None;
        if room.row.state == RoomState::Ended {
            return refused(codes::ROOM_ENDED);
        }
        let mut row = room.row.clone();
        if let Some(s) = &mut row.session {
            s.listing = Some(title);
        }
        g.store.save_room(&row)?;
        room.row = row;
        Ok(room.view())
    }

    /// 大廳服務下架一個自助場次。
    pub fn unpublish(&self, room_id: &str) -> Result<(), Error> {
        let mut g = self.lock();
        let mut row = g.room(room_id)?.row.clone();
        if let Some(s) = &mut row.session {
            s.listing = None;
        }
        g.store.save_room(&row)?;
        let room = g.room(room_id)?;
        room.row = row;
        room.requests.clear();
        Ok(())
    }

    /// 申請加入公開的場次。
    pub fn request_join(
        &self,
        room_id: &str,
        name: &str,
        public_key: &str,
    ) -> Result<RequestTicket, Error> {
        let name = clean_name(name)?;
        if public_key.len() != 43 || !base64url(public_key) {
            return refused(codes::BAD_REQUEST);
        }
        let mut g = self.lock();
        let room = g
            .rooms
            .get_mut(room_id)
            .filter(|r| r.listing().is_some())
            .ok_or(Error::Refused(codes::REQUEST_NOT_FOUND))?;
        if room.view().players >= room.row.capacity {
            return refused(codes::ROOM_FULL);
        }
        room.requests.retain(|_, p| !p.expired());
        if room.requests.len() >= MAX_REQUESTS {
            return refused(codes::SERVER_BUSY);
        }
        let ticket = token::new_credential();
        let id = token::new_id();
        room.requests.insert(
            id.clone(),
            Pending {
                name: name.clone(),
                public_key: public_key.into(),
                token: token::hash(&ticket),
                created: Instant::now(),
                answer: None,
            },
        );
        room.to_host(&ServerMsg::Request {
            request: JoinRequest {
                id,
                name,
                public_key: public_key.into(),
            },
        });
        Ok(RequestTicket { token: ticket })
    }

    /// 開場者同意（附上包好的邀請）或拒絕（`None`）。
    pub fn answer_request(
        &self,
        credential: &str,
        request: &str,
        sealed: Option<String>,
    ) -> Result<(), Error> {
        if let Some(s) = &sealed {
            if s.is_empty() || s.len() > MAX_SEALED_ANSWER || !base64url(s) {
                return refused(codes::BAD_REQUEST);
            }
        }
        let mut g = self.lock();
        let (room, _) = g.hosted(credential)?;
        match sealed {
            Some(s) => match room.requests.get_mut(request) {
                Some(p) if !p.expired() => p.answer = Some(s),
                _ => return refused(codes::REQUEST_NOT_FOUND),
            },
            None => {
                room.requests.remove(request);
            }
        }
        room.to_host(&ServerMsg::RequestGone { id: request.into() });
        Ok(())
    }

    /// 申請者查詢結果：`Some` 為包好的邀請（取走後即刪除），`None` 為還在等待。
    pub fn poll_request(&self, room_id: &str, ticket: &str) -> Result<Option<String>, Error> {
        let hash = token::hash(ticket);
        let mut g = self.lock();
        let gone = Error::Refused(codes::REQUEST_NOT_FOUND);
        let Ok(room) = g.room(room_id) else {
            return Err(gone);
        };
        let Some((id, p)) = room
            .requests
            .iter()
            .find(|(_, p)| token::same(&p.token, &hash) && !p.expired())
        else {
            return Err(gone);
        };
        if p.answer.is_none() {
            return Ok(None);
        }
        let id = id.clone();
        Ok(room.requests.remove(&id).and_then(|p| p.answer))
    }

    // ---- 附件 ----

    /// 資格是否有效。接收附件內容前先檢查，避免替沒有資格的人緩衝資料。
    pub fn known(&self, credential: &str) -> bool {
        self.lock()
            .credentials
            .contains_key(&token::hash(credential))
    }

    /// 單一附件的上限；沒有開放附件時為 0。
    pub fn blob_limit(&self) -> usize {
        let g = self.lock();
        match g.limits.blob_dir {
            Some(_) => g.limits.blob_bytes as usize,
            None => 0,
        }
    }

    /// 啟動時清掉沒有對應房間的附件資料夾（例如刪除途中斷電）。
    pub fn sweep_blobs(&self) -> std::io::Result<()> {
        let g = self.lock();
        let Some(dir) = &g.limits.blob_dir else {
            return Ok(());
        };
        std::fs::create_dir_all(dir)?;
        for e in std::fs::read_dir(dir)? {
            let e = e?;
            let orphan = e
                .file_name()
                .to_str()
                .is_some_and(|n| n.len() == 22 && base64url(n) && !g.rooms.contains_key(n));
            if orphan && e.file_type()?.is_dir() {
                std::fs::remove_dir_all(e.path())?;
            }
        }
        Ok(())
    }

    /// 檢查權限與額度並登記附件，由呼叫端寫入檔案；寫入失敗時呼叫 [`Hub::forget_blob`]。
    pub fn reserve_blob(&self, credential: &str, size: u64) -> Result<BlobPlace, Error> {
        let mut g = self.lock();
        let g = &mut *g;
        let (room_id, member_id) = g
            .credentials
            .get(&token::hash(credential))
            .cloned()
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        let Some(dir) = g.limits.blob_dir.clone() else {
            return refused(codes::SERVER_BUSY);
        };
        if size == 0 || size > g.limits.blob_bytes {
            return refused(codes::TOO_LARGE);
        }
        let room = g
            .rooms
            .get_mut(&room_id)
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        if room.row.state == RoomState::Ended {
            return refused(codes::ROOM_ENDED);
        }
        let used = |room: Option<&str>| -> u64 {
            g.blobs
                .values()
                .filter(|b| room.is_none_or(|r| b.room_id == r))
                .map(|b| b.size)
                .sum()
        };
        if used(Some(&room_id)) + size > g.limits.room_blob_bytes
            || used(None) + size > g.limits.total_blob_bytes
        {
            return refused(codes::SERVER_BUSY);
        }
        let m = room
            .members
            .get_mut(&member_id)
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        if !m.take_token() {
            return refused(codes::RATE_LIMITED);
        }
        let row = BlobRow {
            id: token::new_id(),
            room_id: room_id.clone(),
            uploader: member_id,
            faction: m.row.faction.clone(),
            size,
        };
        g.store.add_blob(&row)?;
        let id = row.id.clone();
        g.blobs.insert(id.clone(), row);
        Ok(BlobPlace {
            id,
            dir: dir.join(room_id),
        })
    }

    pub fn forget_blob(&self, id: &str) {
        let mut g = self.lock();
        g.blobs.remove(id);
        if let Err(e) = g.store.delete_blob(id) {
            eprintln!("取消附件登記失敗：{e}");
        }
    }

    /// 附件的位置。只有同一房間、看得到該陣營內容的人能下載；結束後到刪除前仍可下載。
    pub fn blob(&self, credential: &str, id: &str) -> Result<BlobPlace, Error> {
        let mut g = self.lock();
        let (room_id, member) = g
            .credentials
            .get(&token::hash(credential))
            .cloned()
            .ok_or(Error::Refused(codes::UNAUTHORIZED))?;
        let missing = Error::Refused(codes::BLOB_NOT_FOUND);
        let Some(b) = g.blobs.get(id).filter(|b| b.room_id == room_id).cloned() else {
            return Err(missing);
        };
        let dir = g.limits.blob_dir.clone().ok_or(missing)?;
        let room = g.room(&room_id)?;
        let by_organizer = room
            .members
            .get(&b.uploader)
            .is_some_and(|m| m.row.role == Role::Organizer);
        let allowed = room.members.get(&member).is_some_and(|m| {
            m.row.role == Role::Organizer
                || by_organizer
                || b.uploader == member
                || (b.faction.is_some() && b.faction == m.row.faction)
        });
        if !allowed {
            return refused(codes::BLOB_NOT_FOUND);
        }
        Ok(BlobPlace {
            id: b.id,
            dir: dir.join(room_id),
        })
    }

    /// 結束閒置的自助場次：超過 `idle` 沒有人連線就刪除，回傳刪除數。
    pub fn purge_idle(&self, idle: Duration) -> Result<usize, Error> {
        let limit = unix_now().saturating_sub(idle.as_secs() as i64);
        let mut g = self.lock();
        let old: Vec<String> = g
            .rooms
            .values()
            .filter(|r| {
                r.row.ended_at.is_none()
                    && r.row.session.as_ref().is_some_and(|s| s.used_at <= limit)
                    && r.members.values().all(|m| m.conn.is_none())
            })
            .map(|r| r.row.id.clone())
            .collect();
        for id in &old {
            g.drop_room(id)?;
        }
        Ok(old.len())
    }
}
