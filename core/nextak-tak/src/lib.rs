//! NexTAK TAK 相容閘道。
//!
//! 本 crate 是 NexTAK 中唯一知道 CoT（Cursor on Target）格式的模組（AGENTS.md §7、ADR-008）。
//! 其他模組只使用 [`nextak_model`] 的自有模型，透過 [`mapping`] 互轉。
//!
//! CoT XML 編解碼為 NexTAK 自有程式碼，可用於所有平台（含 iOS）。

pub mod cot;
pub mod error;
pub mod mapping;

pub use cot::{CotEvent, CotPoint};
pub use error::CotError;
