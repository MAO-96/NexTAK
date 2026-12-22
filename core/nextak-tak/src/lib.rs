//! NexTAK TAK 相容閘道。
//!
//! 本 crate 是 NexTAK 中唯一知道 CoT（Cursor on Target）格式的模組（AGENTS.md §7、ADR-008）。
//! 其他模組只使用 [`nextak_model`] 的自有模型，透過 [`mapping`]、[`chat`] 互轉。
//!
//! CoT XML 編解碼、GeoChat、連線資料包解析與 TAK Server 串流連線（[`client`]）
//! 皆為 NexTAK 自有程式碼，可用於所有平台（含 iOS）。

pub mod chat;
pub mod client;
pub mod cot;
pub mod datapackage;
pub mod emergency;
pub mod error;
pub mod exercise;
pub mod framer;
mod link;
pub mod mapping;
pub mod marker;
pub mod package;
pub mod room;
pub mod route;
pub mod shape;

pub use cot::{CotEvent, CotPoint};
pub use error::CotError;
