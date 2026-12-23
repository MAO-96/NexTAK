//! NexTAK 房間協定（docs/ROOM-SERVER.md）。
//!
//! - [`wire`]：用戶端與房間伺服器之間的 JSON 格式，兩端共用。
//! - `client`：阻塞式 WebSocket 連線（TLS）。只收送位元組與房間事件，不解析內容（AGENTS.md §7）。
//! - `seal`：自助場次的端對端加密。

pub mod wire;

#[cfg(feature = "client")]
pub mod seal;

#[cfg(feature = "client")]
pub mod client;
