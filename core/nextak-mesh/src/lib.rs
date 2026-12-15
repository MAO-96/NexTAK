//! NexTAK 的 Meshtastic 電台協定（ROADMAP 0.6，ADR-013）。
//!
//! - [`session`]：連線握手、節點與頻道、送收封包的狀態機（不做 I/O，BLE 由 App 處理）。
//! - [`channel_url`]：頻道分享網址與 QR 內容的解析與產生。
//! - [`tak`]、[`v2`]：TAK 封包 V1（埠 72）、V2（埠 78）與 NexTAK 模型的轉換。
//!
//! protobuf 型別由 `third_party/meshtastic-protobufs/` 產生（GPL-3.0，`NOTICE.md`）；
//! 含此 crate 的功能不進入 iOS 建置（PLATFORM-GAPS IOS-08）。

pub mod channel_url;
pub mod error;
pub mod session;
pub mod tak;
pub mod v2;

pub use error::MeshError;
pub use session::{JoinMode, MeshEvent, MeshNode, MeshSession, RadioInfo};
pub use tak::{SelfInfo, TakItem};

/// 由 Meshtastic `.proto` 產生的型別。
#[allow(clippy::all, deprecated, missing_docs)]
pub mod proto {
    include!(concat!(env!("OUT_DIR"), "/meshtastic.rs"));
}
