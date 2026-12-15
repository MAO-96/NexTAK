//! NexTAK 路線規劃與導航（ADR-023）。
//!
//! - [`import`]：把 OpenStreetMap PBF 檔裁切成使用者選的區域，建成離線道路圖。
//! - [`graph`]：道路圖的記憶體結構、檔案格式與「最近道路」查詢。
//! - [`router`]：在道路圖上以 A* 算出開車或步行路線。
//! - [`maneuver`]：路線與轉彎指示的資料模型，以及由路徑產生轉彎指示。
//! - [`osrm`]：解析線上路線服務（OSRM 相容 HTTP API）的回應。HTTP 由 App 執行，本 crate 不做網路 I/O。
//! - [`nav`]：導航中依 GPS 定位計算進度、偏離路線、剩餘距離與時間、抵達。
//! - [`simplify`]：把路線簡化成少量點，供分享給隊友（TAK Server 與 Mesh 頻寬有限）。
//! - [`regions`]：從 PBF 下載站的區域索引挑出涵蓋指定範圍的最小區域。
//!
//! 錯誤以 [`RouteError::code`] 的穩定錯誤碼回報（ADR-017），本 crate 不產生介面文字。

pub mod error;
pub mod geo;
pub mod graph;
pub mod import;
pub mod maneuver;
pub mod nav;
pub mod osrm;
pub mod profile;
pub mod regions;
pub mod router;
pub mod simplify;

pub use error::RouteError;
pub use graph::{Bounds, Graph};
pub use maneuver::{Maneuver, ManeuverKind, Modifier, Route, RouteSource};
pub use nav::{NavProgress, NavTracker};
pub use nextak_model::TravelMode;
