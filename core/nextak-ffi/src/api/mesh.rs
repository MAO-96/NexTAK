//! Meshtastic 電台 API（ROADMAP 0.6，ADR-013）。
//!
//! 核心不做 BLE：App 連上電台後呼叫 [`mesh_open`] 取得握手封包寫入電台，之後把每個讀到的
//! FromRadio 交給 [`mesh_handle`]；要送的資料由 `mesh_*_packets` 產生 ToRadio 封包，由 App 依序寫入。
//! 同一時間只連一台電台。錯誤訊息開頭是穩定錯誤碼（`MESH_*`），App 據此顯示 ARB 文字（ADR-017）。
//! iOS 建置不含 Meshtastic 協定（PLATFORM-GAPS IOS-08），所有函式回傳 `MESH_UNSUPPORTED_PLATFORM`。

use crate::api::core::{MapMarkerDto, PositionDto};
use crate::api::emergency::EmergencyAlertDto;
use crate::api::exercise::ExerciseEventDto;
use crate::api::route::SharedRouteDto;
use crate::api::shape::MapShapeDto;
use crate::api::tak::ChatDto;
use crate::mesh_impl as imp;

/// 自己的身分。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshSelfDto {
    pub uid: String,
    pub callsign: String,
    pub battery: Option<u32>,
    pub app_version: String,
    /// 自己的隊伍色與職務（TAK 名稱，例如 `Cyan`、`Team Member`）。
    pub team: String,
    pub role: String,
}

/// 電台狀態。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshRadioDto {
    pub node_num: u32,
    pub long_name: String,
    pub short_name: String,
    pub firmware: String,
    /// LoRa 區域代碼；`UNSET` 表示尚未設定，電台不會發射。
    pub region: String,
    pub modem_preset: String,
    pub primary_channel: String,
    /// 主頻道金鑰等同公開。
    pub public_key: bool,
    pub tak_version: u8,
    /// 電台角色代碼（例如 `CLIENT`、`TAK`）；未知時為空字串。
    pub device_role: String,
    pub ready: bool,
}

/// Mesh 節點。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshNodeDto {
    pub num: u32,
    pub id: String,
    pub long_name: String,
    pub short_name: String,
    pub last_heard: u32,
    pub snr: f32,
    pub hops_away: Option<u32>,
    pub battery: Option<u32>,
    pub lat: Option<f64>,
    pub lon: Option<f64>,
    pub tak_role: bool,
}

/// 頻道網址裡的一個頻道。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshChannelDto {
    pub name: String,
    pub public_key: bool,
}

/// 解析後的頻道網址（給確認畫面顯示）。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshChannelUrlDto {
    pub channels: Vec<MeshChannelDto>,
    /// 網址的 LoRa 區域；沒有 LoRa 設定時為 None。
    pub region: Option<String>,
    pub modem_preset: Option<String>,
    /// 網址要求加入為次要頻道。
    pub add: bool,
}

/// 事件種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MeshEventKind {
    /// 電台資訊變更（呼叫 [`mesh_radio`]）。
    RadioChanged,
    /// 握手完成。
    Ready,
    /// 電台重新開機（App 重新送 [`mesh_restart`] 的握手封包）。
    Rebooted,
    /// `node`。
    Node,
    /// `position`、`is_contact`、`cot_type`。
    Unit,
    /// `message`、`native_text`。
    Chat,
    /// `uid`（原訊息 id）、`cot_type`（`b-t-f-d`／`b-t-f-r`）、`receipt_from`：私訊回條。
    ChatReceipt,
    /// 無法解讀的 TAK 封包。
    Undecodable,
    /// `route`：隊友分享的路線。
    Route,
    /// `uid`：單位或路線被刪除。
    Removed,
    /// `exercise`：演練事件（簽章由 App 檢查）。
    Exercise,
    /// `emergency`：緊急警報或取消。
    Emergency,
    /// `shape`：隊友畫的圖形。
    Shape,
}

/// 事件。依 `kind` 只填對應欄位。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshEventDto {
    pub kind: MeshEventKind,
    pub node: Option<MeshNodeDto>,
    pub position: Option<PositionDto>,
    pub is_contact: bool,
    pub cot_type: Option<String>,
    /// 使用者的隊伍色與職務（TAK 名稱）；標記為 None。
    pub team: Option<String>,
    pub role: Option<String>,
    /// 標記的備註。
    pub remarks: Option<String>,
    pub message: Option<ChatDto>,
    /// 聊天來自一般 Meshtastic 文字（埠 1），不是 TAK GeoChat。
    pub native_text: bool,
    pub route: Option<SharedRouteDto>,
    pub uid: Option<String>,
    pub exercise: Option<ExerciseEventDto>,
    pub emergency: Option<EmergencyAlertDto>,
    pub shape: Option<MapShapeDto>,
    /// 回條發送者的呼號（`ChatReceipt`）；封包沒帶時為 None。
    pub receipt_from: Option<String>,
}

/// 這個平台的建置是否包含 Meshtastic 功能。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_supported() -> bool {
    imp::SUPPORTED
}

/// 建立新的電台連線狀態，回傳握手封包。`seed` 為亂數。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_open(me: MeshSelfDto, seed: u32) -> anyhow::Result<Vec<u8>> {
    imp::open(me, seed)
}

/// 重新握手（電台重開機或重新連線後），保留已知節點。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_restart() -> anyhow::Result<Vec<u8>> {
    imp::restart()
}

/// 結束連線狀態，回傳告知電台斷線的封包（沒有連線時為 None）。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_close() -> Option<Vec<u8>> {
    imp::close()
}

/// 更新自己的身分（呼號、電量）。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_set_self(me: MeshSelfDto) {
    imp::set_self(me)
}

/// 處理電台送來的一個 FromRadio。
pub fn mesh_handle(bytes: Vec<u8>, now_ms: i64) -> Vec<MeshEventDto> {
    imp::handle(bytes, now_ms)
}

/// 電台狀態；沒有連線時為 None。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_radio() -> Option<MeshRadioDto> {
    imp::radio()
}

/// 已知節點（不含自己的電台），最近聽到的在前。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_nodes() -> Vec<MeshNodeDto> {
    imp::nodes()
}

/// 心跳封包。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_heartbeat() -> Option<Vec<u8>> {
    imp::heartbeat()
}

/// 自己的位置 → 要寫入電台的封包。
pub fn mesh_position_packets(position: PositionDto) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::position_packets(position)
}

/// 聊天 → 要寫入電台的封包。
pub fn mesh_chat_packets(
    message: ChatDto,
    lat: Option<f64>,
    lon: Option<f64>,
) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::chat_packets(message, lat.zip(lon))
}

/// 對收到的私訊回送達（`read` 為 false）或已讀回條 → 要寫入電台的封包（只有 TAK V2；V1 回傳空清單）。
pub fn mesh_receipt_packets(original: ChatDto, read: bool) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::receipt_packets(original, read)
}

/// 分享路線 → 要寫入電台的封包（只有 TAK V2 網路能送；V1 回傳空清單）。
pub fn mesh_route_packets(route: SharedRouteDto) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::route_packets(route)
}

/// 緊急警報或取消 → 要寫入電台的封包（只有 TAK V2 網路能送；V1 回傳空清單）。
pub fn mesh_emergency_packets(alert: EmergencyAlertDto) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::emergency_packets(alert)
}

/// 演練事件 → 要寫入電台的封包（只有 TAK V2 網路能送；V1 回傳空清單）。
pub fn mesh_exercise_packets(event: ExerciseEventDto) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::exercise_packets(event)
}

/// 自己放的標記 → 要寫入電台的封包（只有 TAK V2 網路能送；V1 回傳空清單）。
pub fn mesh_marker_packets(marker: MapMarkerDto) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::marker_packets(marker)
}

/// 自己畫的圖形 → 要寫入電台的封包（只有 TAK V2 網路能送；V1 回傳空清單）。
pub fn mesh_shape_packets(shape: MapShapeDto) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::shape_packets(shape)
}

/// 移除自己放的標記或圖形 → 要寫入電台的封包（只有 TAK V2）。
pub fn mesh_delete_marker_packets(uid: String, cot_type: String) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::delete_packets(uid, cot_type)
}

/// 撤除路線 → 要寫入電台的封包（只有 TAK V2）。
pub fn mesh_delete_route_packets(uid: String) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::delete_route_packets(uid)
}

/// 解析 Meshtastic 頻道網址或 QR 內容。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_parse_channel_url(url: String) -> anyhow::Result<MeshChannelUrlDto> {
    imp::parse_channel_url(url)
}

/// 依頻道網址設定電台；`add` 為 true 時加入為次要頻道，否則取代。
pub fn mesh_join_packets(url: String, add: bool) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::join_packets(url, add)
}

/// 設定 LoRa 區域。
pub fn mesh_region_packets(region: String) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::region_packets(region)
}

/// 設定電台角色（`CLIENT`、`CLIENT_MUTE`、`TAK`、`TAK_TRACKER`…）；
/// TAK 類角色會一併寫入電台的隊伍色與職務。電台寫入後會重開機。
pub fn mesh_role_packets(role: String) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::role_packets(role)
}

/// 把電台名稱設成呼號。
pub fn mesh_owner_packets(long_name: String, short_name: String) -> anyhow::Result<Vec<Vec<u8>>> {
    imp::owner_packets(long_name, short_name)
}

/// 目前頻道的分享網址；握手完成前為 None。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_channel_url() -> Option<String> {
    imp::channel_url()
}

/// 可選的 LoRa 區域代碼。
#[flutter_rust_bridge::frb(sync)]
pub fn mesh_regions() -> Vec<String> {
    imp::regions()
}

#[cfg(all(test, not(target_os = "ios")))]
mod tests {
    use super::*;

    #[test]
    fn open_parse_and_errors() {
        assert!(mesh_supported());
        assert!(mesh_regions().contains(&"TW".to_string()));
        let me = MeshSelfDto {
            uid: "NEXTAK-1".into(),
            callsign: "A".into(),
            battery: None,
            app_version: "t".into(),
            team: "Red".into(),
            role: "Medic".into(),
        };
        assert!(!mesh_open(me, 7).unwrap().is_empty());
        let r = mesh_radio().unwrap();
        assert!(!r.ready);
        // 握手完成前不能送資料，錯誤碼在訊息開頭。
        let e = mesh_region_packets("TW".into()).unwrap_err();
        assert!(e.to_string().starts_with("MESH_NOT_READY"));
        assert!(mesh_handle(vec![0xff, 0xff], 0).is_empty());
        let u = mesh_parse_channel_url("https://meshtastic.org/e/#CgMSAQESCAgBOAFAA0gB".into())
            .unwrap();
        assert_eq!(u.region.as_deref(), Some("US"));
        assert!(u.channels[0].public_key);
        let e = mesh_parse_channel_url("nope/x".into()).unwrap_err();
        assert!(e.to_string().starts_with("MESH_CHANNEL_URL_INVALID"));
        assert!(mesh_close().is_some());
        assert!(mesh_close().is_none());
    }
}
