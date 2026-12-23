//! 線上格式。每個 WebSocket 文字訊框是一個 JSON 物件，以 `op` 區分種類。
//!
//! `data` 對伺服器而言是不透明字串：伺服器只依寄件者與 `to` 分送，不解析內容。

use serde::{Deserialize, Serialize};

/// 協定版本。放在 [`ServerMsg::Hello`]；不相容的修改才增加。
pub const PROTOCOL_VERSION: u32 = 1;
/// 單則訊息（整個 JSON 訊框）的上限。
pub const MAX_FRAME_BYTES: usize = 64 * 1024;
/// `key` 的長度上限。
pub const MAX_KEY_BYTES: usize = 200;
/// 保留內容的最長秒數（24 小時）。
pub const MAX_TTL_S: u32 = 24 * 60 * 60;

/// `ack` 代號的長度上限。
pub const MAX_ACK_BYTES: usize = 100;
/// 重連時帶上最後收到的 `seq`，伺服器只補送之後的紀錄。
pub const AFTER_HEADER: &str = "x-nextak-after";

/// 房間狀態。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RoomState {
    /// 待命：可進入、可通訊，尚未開始。
    Standby,
    /// 進行中。
    Active,
    /// 已結束：所有連線中斷，不能再進入。
    Ended,
}

impl RoomState {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Standby => "standby",
            Self::Active => "active",
            Self::Ended => "ended",
        }
    }

    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "standby" => Some(Self::Standby),
            "active" => Some(Self::Active),
            "ended" => Some(Self::Ended),
            _ => None,
        }
    }
}

/// 成員角色。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Role {
    /// 只看得到自己陣營與主辦方。
    Player,
    /// 主辦方：看得到全部陣營，不計入人數上限。
    Organizer,
}

impl Role {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Player => "player",
            Self::Organizer => "organizer",
        }
    }

    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "player" => Some(Self::Player),
            "organizer" => Some(Self::Organizer),
            _ => None,
        }
    }
}

/// 陣營。`id` 在房間內唯一。
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Faction {
    pub id: String,
    pub name: String,
}

/// 房間內其他人看得到的成員資料。
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MemberInfo {
    pub id: String,
    pub name: String,
    pub role: Role,
    /// 沒有值表示待分配。
    pub faction: Option<String>,
    pub online: bool,
    /// 自助場次的開場者：可切換狀態、移除成員、換邀請。看得到的內容和其他玩家相同。
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub host: bool,
}

/// 收件範圍。主辦方一律另外收到一份。
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "scope", rename_all = "snake_case")]
pub enum To {
    /// 陣營。玩家省略 `id` 即自己的陣營；待分配的玩家只會送到主辦方。
    Faction {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        id: Option<String>,
    },
    /// 單一成員。
    Member { id: String },
    /// 只給主辦方。
    Organizers,
    /// 全房間，只有主辦方可用。
    Room,
}

/// 申請加入公開的自助場次。
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct JoinRequest {
    pub id: String,
    /// 申請者自稱的呼號（明文，因為申請者還沒有場次金鑰）。
    pub name: String,
    /// 申請者的 X25519 公鑰（base64url）。開場者以此把場次金鑰包給對方。
    pub public_key: String,
}

/// 用戶端 → 伺服器。
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "op", rename_all = "snake_case")]
pub enum ClientMsg {
    Send {
        /// 最近一次 [`ServerMsg::Hello`] 或 [`ServerMsg::Faction`] 給的值。
        /// 不符時伺服器丟棄，避免換邊瞬間把舊陣營的內容送進新陣營。
        epoch: u64,
        to: To,
        /// 同一寄件者、同一 `key` 的內容以新蓋舊（例如位置、某個標記）。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        key: Option<String>,
        /// 伺服器在記憶體保留 `key` 內容的秒數，供晚到或重連的人取得。
        /// 0 表示不保留，並清除同 `key` 先前保留的內容。
        #[serde(default)]
        ttl_s: u32,
        /// 記入房間的訊息紀錄：斷線或晚到的收件者連上後補收。不可與 `key` 併用。
        #[serde(default, skip_serializing_if = "std::ops::Not::not")]
        log: bool,
        /// 要求伺服器收下後以相同代號回 [`ServerMsg::Ack`]。以相同代號重送不會重複轉送。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        ack: Option<String>,
        data: String,
    },
}

/// 伺服器 → 用戶端。
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "op", rename_all = "snake_case")]
pub enum ServerMsg {
    /// 連線後的第一則訊息；之後接著看得到的成員與保留內容。
    Hello {
        protocol: u32,
        room_id: String,
        room_name: String,
        state: RoomState,
        factions: Vec<Faction>,
        me: MemberInfo,
        epoch: u64,
        /// 端對端加密：名稱與 `data` 都是密文（[`crate::seal`]）。
        #[serde(default, skip_serializing_if = "std::ops::Not::not")]
        sealed: bool,
    },
    /// 看得到的成員新增或變更。
    Member { member: MemberInfo },
    /// 成員離開或不再看得到；用戶端須移除其位置與內容。
    Gone { id: String },
    /// 自己的陣營改變。用戶端須清除先前收到的所有成員與內容，之後會收到新的一份。
    Faction { faction: Option<String>, epoch: u64 },
    /// 房間狀態改變。
    State { state: RoomState },
    /// 轉送的內容。`from` 由伺服器填寫，不可偽造。
    Msg {
        from: String,
        to: To,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        key: Option<String>,
        /// 訊息紀錄的序號，只增不減；重連時以 [`AFTER_HEADER`] 告知收到哪裡。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        seq: Option<u64>,
        data: String,
    },
    /// 伺服器已收下帶有 `ack` 代號的內容。
    Ack { id: String },
    /// 有人申請加入公開的自助場次；只送給開場者。
    Request { request: JoinRequest },
    /// 申請已處理或取消。
    RequestGone { id: String },
    /// 送出的內容未被接受，連線仍保留。`ack` 為該則內容自己帶的代號。
    Error {
        code: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        ack: Option<String>,
    },
    /// 伺服器即將關閉連線。
    Bye { code: String },
}

/// 穩定代碼，App 依此顯示介面文字。
pub mod codes {
    pub const UNAUTHORIZED: &str = "UNAUTHORIZED";
    pub const BAD_REQUEST: &str = "BAD_REQUEST";
    pub const INTERNAL: &str = "INTERNAL";
    pub const ROOM_NOT_FOUND: &str = "ROOM_NOT_FOUND";
    pub const ROOM_FULL: &str = "ROOM_FULL";
    pub const ROOM_ENDED: &str = "ROOM_ENDED";
    pub const MEMBER_NOT_FOUND: &str = "MEMBER_NOT_FOUND";
    pub const FACTION_UNKNOWN: &str = "FACTION_UNKNOWN";
    /// 送出的 `epoch` 已過期（剛換陣營）。
    pub const STALE_FACTION: &str = "STALE_FACTION";
    /// 收件範圍不允許或看不到收件者。
    pub const NOT_ALLOWED: &str = "NOT_ALLOWED";
    /// 邀請已更換或不存在。
    pub const CODE_INVALID: &str = "CODE_INVALID";
    /// 伺服器不開放玩家自行開場。
    pub const SESSIONS_OFF: &str = "SESSIONS_OFF";
    /// 場次數或儲存空間已滿。
    pub const SERVER_BUSY: &str = "SERVER_BUSY";
    pub const TOO_LARGE: &str = "TOO_LARGE";
    pub const BLOB_NOT_FOUND: &str = "BLOB_NOT_FOUND";
    /// 申請不存在、已處理或場次沒有公開。
    pub const REQUEST_NOT_FOUND: &str = "REQUEST_NOT_FOUND";
    pub const RATE_LIMITED: &str = "RATE_LIMITED";
    pub const RETAIN_LIMIT: &str = "RETAIN_LIMIT";
    /// 同一資格在別處連線，舊連線關閉。
    pub const REPLACED: &str = "REPLACED";
    /// 被移出房間。
    pub const REMOVED: &str = "REMOVED";
    /// 接收太慢，伺服器中斷連線；重連即可取得最新內容。
    pub const TOO_SLOW: &str = "TOO_SLOW";
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn json_shape_is_stable() {
        let m = ClientMsg::Send {
            epoch: 3,
            to: To::Faction { id: None },
            key: Some("pos".into()),
            ttl_s: 60,
            log: false,
            ack: None,
            data: "<event/>".into(),
        };
        let json = r#"{"op":"send","epoch":3,"to":{"scope":"faction"},"key":"pos","ttl_s":60,"data":"<event/>"}"#;
        assert_eq!(serde_json::to_string(&m).unwrap(), json);
        assert_eq!(serde_json::from_str::<ClientMsg>(json).unwrap(), m);

        let s = ServerMsg::Faction {
            faction: None,
            epoch: 1,
        };
        let json = r#"{"op":"faction","faction":null,"epoch":1}"#;
        assert_eq!(serde_json::to_string(&s).unwrap(), json);
        assert_eq!(serde_json::from_str::<ServerMsg>(json).unwrap(), s);
    }

    #[test]
    fn optional_fields_have_defaults() {
        let m: ClientMsg = serde_json::from_str(
            r#"{"op":"send","epoch":1,"to":{"scope":"member","id":"m"},"data":"x"}"#,
        )
        .unwrap();
        let ClientMsg::Send {
            key,
            ttl_s,
            log,
            ack,
            ..
        } = m;
        assert_eq!((key, ttl_s, log, ack), (None, 0, false, None));
    }
}
