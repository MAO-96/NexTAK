//! 房間與成員的持久化（SQLite）。轉送內容不寫入。

use std::path::Path;

use nextak_room::wire::{Faction, Role, RoomState};
use rusqlite::{params, Connection};
use serde::{Deserialize, Serialize};

use crate::Error;

const SCHEMA_VERSION: i64 = 2;

#[derive(Debug, Clone)]
pub struct RoomRow {
    pub id: String,
    pub name: String,
    pub capacity: u32,
    pub state: RoomState,
    pub factions: Vec<Faction>,
    /// 結束時間（Unix 秒）；未結束為 `None`。
    pub ended_at: Option<i64>,
    /// 玩家自助開的場次；管理介面建立的房間為 `None`。
    pub session: Option<SessionRow>,
}

/// 自助場次的額外資料，以 JSON 存在同一列。
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SessionRow {
    /// 目前邀請碼的雜湊。
    pub invite_hash: [u8; 32],
    /// 公開在大廳時的名稱（明文）；不公開為 `None`。
    #[serde(default)]
    pub listing: Option<String>,
    /// 被移除的裝置（雜湊後的代號），不能再以任何邀請加入。
    #[serde(default)]
    pub banned: Vec<String>,
    /// 最後一次有人連線或離線（Unix 秒），用來清除閒置場次。
    pub used_at: i64,
}

/// 附件的登記資料；內容是用戶端加密過的檔案。
#[derive(Debug, Clone)]
pub struct BlobRow {
    pub id: String,
    pub room_id: String,
    pub uploader: String,
    /// 上傳當時的陣營，決定誰能下載。
    pub faction: Option<String>,
    pub size: u64,
}

#[derive(Debug, Clone)]
pub struct MemberRow {
    pub id: String,
    pub room_id: String,
    pub name: String,
    pub role: Role,
    pub faction: Option<String>,
    /// 上層服務的對應代號，同一房間內唯一。
    pub external_ref: Option<String>,
    pub credential_hash: [u8; 32],
    pub host: bool,
    /// 加入時間（Unix 微秒）；開場者離開時由最早加入的人接手。
    pub joined_at: i64,
}

/// 啟動時讀回的房間、成員與附件。
pub type Saved = (Vec<RoomRow>, Vec<MemberRow>, Vec<BlobRow>);

pub struct Store {
    db: Connection,
}

impl Store {
    pub fn open(path: &Path) -> Result<Self, Error> {
        Self::init(Connection::open(path)?)
    }

    pub fn in_memory() -> Result<Self, Error> {
        Self::init(Connection::open_in_memory()?)
    }

    fn init(db: Connection) -> Result<Self, Error> {
        db.pragma_update(None, "journal_mode", "WAL")?;
        db.pragma_update(None, "foreign_keys", "ON")?;
        let version: i64 = db.query_row("PRAGMA user_version", [], |r| r.get(0))?;
        if version > SCHEMA_VERSION {
            return Err(Error::Store(format!("資料庫版本 {version} 比程式新")));
        }
        if version < 1 {
            db.execute_batch(
                "BEGIN;
                 CREATE TABLE room (
                   id TEXT PRIMARY KEY, name TEXT NOT NULL, capacity INTEGER NOT NULL,
                   state TEXT NOT NULL, factions TEXT NOT NULL, ended_at INTEGER);
                 CREATE TABLE member (
                   id TEXT PRIMARY KEY,
                   room_id TEXT NOT NULL REFERENCES room(id) ON DELETE CASCADE,
                   name TEXT NOT NULL, role TEXT NOT NULL, faction TEXT,
                   external_ref TEXT, credential_hash BLOB NOT NULL UNIQUE,
                   UNIQUE (room_id, external_ref));
                 PRAGMA user_version = 1;
                 COMMIT;",
            )?;
        }
        if version < 2 {
            db.execute_batch(
                "BEGIN;
                 ALTER TABLE room ADD COLUMN session TEXT;
                 ALTER TABLE member ADD COLUMN host INTEGER NOT NULL DEFAULT 0;
                 ALTER TABLE member ADD COLUMN joined_at INTEGER NOT NULL DEFAULT 0;
                 CREATE TABLE blob (
                   id TEXT PRIMARY KEY,
                   room_id TEXT NOT NULL REFERENCES room(id) ON DELETE CASCADE,
                   uploader TEXT NOT NULL, faction TEXT, size INTEGER NOT NULL);
                 PRAGMA user_version = 2;
                 COMMIT;",
            )?;
        }
        Ok(Self { db })
    }

    pub fn load(&self) -> Result<Saved, Error> {
        let corrupt = |what: &str| Error::Store(format!("資料庫內容無效：{what}"));
        let mut rooms = Vec::new();
        let mut q = self
            .db
            .prepare("SELECT id, name, capacity, state, factions, ended_at, session FROM room")?;
        let mut rows = q.query([])?;
        while let Some(r) = rows.next()? {
            rooms.push(RoomRow {
                id: r.get(0)?,
                name: r.get(1)?,
                capacity: r.get(2)?,
                state: RoomState::parse(&r.get::<_, String>(3)?).ok_or_else(|| corrupt("state"))?,
                factions: serde_json::from_str(&r.get::<_, String>(4)?)
                    .map_err(|_| corrupt("factions"))?,
                ended_at: r.get(5)?,
                session: r
                    .get::<_, Option<String>>(6)?
                    .map(|s| serde_json::from_str(&s).map_err(|_| corrupt("session")))
                    .transpose()?,
            });
        }
        let mut members = Vec::new();
        let mut q = self.db.prepare(
            "SELECT id, room_id, name, role, faction, external_ref, credential_hash, host, joined_at
             FROM member",
        )?;
        let mut rows = q.query([])?;
        while let Some(r) = rows.next()? {
            members.push(MemberRow {
                id: r.get(0)?,
                room_id: r.get(1)?,
                name: r.get(2)?,
                role: Role::parse(&r.get::<_, String>(3)?).ok_or_else(|| corrupt("role"))?,
                faction: r.get(4)?,
                external_ref: r.get(5)?,
                credential_hash: r.get(6)?,
                host: r.get(7)?,
                joined_at: r.get(8)?,
            });
        }
        let mut blobs = Vec::new();
        let mut q = self
            .db
            .prepare("SELECT id, room_id, uploader, faction, size FROM blob")?;
        let mut rows = q.query([])?;
        while let Some(r) = rows.next()? {
            blobs.push(BlobRow {
                id: r.get(0)?,
                room_id: r.get(1)?,
                uploader: r.get(2)?,
                faction: r.get(3)?,
                size: r.get::<_, i64>(4)?.max(0) as u64,
            });
        }
        Ok((rooms, members, blobs))
    }

    pub fn save_room(&self, r: &RoomRow) -> Result<(), Error> {
        let factions =
            serde_json::to_string(&r.factions).map_err(|e| Error::Store(e.to_string()))?;
        let session = r
            .session
            .as_ref()
            .map(serde_json::to_string)
            .transpose()
            .map_err(|e| Error::Store(e.to_string()))?;
        self.db.execute(
            "INSERT INTO room (id, name, capacity, state, factions, ended_at, session)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
             ON CONFLICT (id) DO UPDATE SET name = ?2, capacity = ?3, state = ?4,
               factions = ?5, ended_at = ?6, session = ?7",
            params![
                r.id,
                r.name,
                r.capacity,
                r.state.as_str(),
                factions,
                r.ended_at,
                session
            ],
        )?;
        Ok(())
    }

    pub fn delete_room(&self, id: &str) -> Result<(), Error> {
        self.db.execute("DELETE FROM room WHERE id = ?1", [id])?;
        Ok(())
    }

    /// 一次寫入多名成員，全部成功或全部不變。
    pub fn save_members(&mut self, members: &[MemberRow]) -> Result<(), Error> {
        let tx = self.db.transaction()?;
        for m in members {
            tx.execute(
                "INSERT INTO member (id, room_id, name, role, faction, external_ref, credential_hash,
                   host, joined_at)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
                 ON CONFLICT (id) DO UPDATE SET name = ?3, faction = ?5, credential_hash = ?7,
                   host = ?8",
                params![
                    m.id,
                    m.room_id,
                    m.name,
                    m.role.as_str(),
                    m.faction,
                    m.external_ref,
                    m.credential_hash,
                    m.host,
                    m.joined_at
                ],
            )?;
        }
        tx.commit()?;
        Ok(())
    }

    pub fn delete_member(&self, id: &str) -> Result<(), Error> {
        self.db.execute("DELETE FROM member WHERE id = ?1", [id])?;
        Ok(())
    }

    pub fn add_blob(&self, b: &BlobRow) -> Result<(), Error> {
        self.db.execute(
            "INSERT INTO blob (id, room_id, uploader, faction, size) VALUES (?1, ?2, ?3, ?4, ?5)",
            params![b.id, b.room_id, b.uploader, b.faction, b.size as i64],
        )?;
        Ok(())
    }

    pub fn delete_blob(&self, id: &str) -> Result<(), Error> {
        self.db.execute("DELETE FROM blob WHERE id = ?1", [id])?;
        Ok(())
    }
}
