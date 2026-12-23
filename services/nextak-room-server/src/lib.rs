//! NexTAK 房間伺服器（docs/ROOM-SERVER.md）。
//!
//! 兩個介面分開監聽：
//! - 玩家介面（[`player`]）：手機以入場資格連線，收送內容。
//! - 管理介面（[`control`]）：建立房間、發入場資格、分陣營；只給受信任的上層服務。
//!
//! 權限與陣營隔離全部在 [`hub`] 判斷，不依賴 App 隱藏資料。伺服器不解析轉送內容，
//! 內容只留在記憶體；寫入磁碟的只有用戶端已加密的附件，隨房間刪除。

pub mod control;
pub mod hub;
mod limit;
pub mod outbox;
pub mod player;
mod sessions;
pub mod store;
pub mod token;

/// 可對外回報的錯誤。
#[derive(Debug, thiserror::Error, PartialEq, Eq)]
pub enum Error {
    #[error("{0}")]
    Refused(&'static str),
    #[error("儲存失敗：{0}")]
    Store(String),
}

impl Error {
    pub fn code(&self) -> &'static str {
        match self {
            Self::Refused(c) => c,
            Self::Store(_) => nextak_room::wire::codes::INTERNAL,
        }
    }
}

impl From<rusqlite::Error> for Error {
    fn from(e: rusqlite::Error) -> Self {
        Self::Store(e.to_string())
    }
}
