//! TAK Server 連線 API：讀取連線資料包、檢查憑證、連線、收發位置與聊天。
//!
//! 同一時間只有一條 TAK Server 連線（Phase 0.4）。錯誤以 `anyhow` 回傳，訊息開頭是穩定錯誤碼
//! （`TAK_*`、`TLS_*`、`NET_*`），App 據此顯示 ARB 文字（ADR-017）。

use std::sync::Mutex;

use nextak_model::{ChatMessage, ChatSignal, ChatTarget, ReceiptKind, UnitKind};
use nextak_net::{Endpoint, TlsSettings, TransportError};
use nextak_room::seal::SessionKey;
use nextak_room::wire::JoinRequest;
use nextak_tak::client::{ClientConfig, ClientEvent, LinkTarget, TakClient};
use nextak_tak::package::{read_server_package, StreamProtocol};
use nextak_tak::room::{RoomMember, RoomStatus, RoomTicket};

use crate::api::core::{group_names, group_of, MapMarkerDto, PositionDto};
use crate::api::emergency::EmergencyAlertDto;
use crate::api::exercise::ExerciseEventDto;
use crate::api::route::SharedRouteDto;
use crate::api::shape::MapShapeDto;
use crate::frb_generated::StreamSink;

static CLIENT: Mutex<Option<TakClient>> = Mutex::new(None);

/// 連線資料包內容。憑證以位元組回傳，由 App 存到私有資料夾、密碼存到安全儲存區。
#[derive(Debug, Clone, PartialEq)]
pub struct TakPackageDto {
    pub description: Option<String>,
    pub host: Option<String>,
    pub port: Option<u16>,
    /// `ssl`、`tcp` 或 `quic`。
    pub protocol: Option<String>,
    pub ca: Option<Vec<u8>>,
    pub ca_password: Option<String>,
    pub client_cert: Option<Vec<u8>>,
    pub client_password: Option<String>,
    pub needs_enrollment: bool,
}

/// 連線設定。
#[derive(Debug, Clone, PartialEq)]
pub struct TakConnectDto {
    pub host: String,
    pub port: u16,
    /// false 為明文 TCP（只限測試網路）。
    pub tls: bool,
    pub client_p12: Vec<u8>,
    pub client_password: String,
    pub ca: Vec<u8>,
    pub ca_password: String,
    pub verify_hostname: bool,
    /// 自己的 uid。
    pub uid: String,
}

/// 聊天訊息。`to_uid` 與 `group_id` 都是 None 表示公開聊天室（All Chat Rooms）。
#[derive(Debug, Clone, PartialEq)]
pub struct ChatDto {
    pub message_id: String,
    pub sender_uid: String,
    pub sender_callsign: String,
    pub to_uid: Option<String>,
    pub to_callsign: Option<String>,
    pub text: String,
    pub timestamp_ms: i64,
    /// 群組訊息（只在房間）：群組代碼、名稱與包括自己在內的成員 uid。
    pub group_id: Option<String>,
    pub group_name: Option<String>,
    pub group_members: Option<Vec<String>>,
    /// 回覆與附件等延伸內容（JSON）。
    pub ext: Option<String>,
}

/// 對象的扁平表示：（uid、呼號、群組代碼、群組名稱、群組成員）。
type Flat = (
    Option<String>,
    Option<String>,
    Option<String>,
    Option<String>,
    Option<Vec<String>>,
);

fn flatten(t: ChatTarget) -> Flat {
    match t {
        ChatTarget::All => (None, None, None, None, None),
        ChatTarget::Direct { uid, callsign } => (Some(uid), Some(callsign), None, None, None),
        ChatTarget::Group { id, name, members } => {
            (None, None, Some(id), Some(name), Some(members))
        }
    }
}

fn target((uid, callsign, group, name, members): Flat) -> ChatTarget {
    match (group, uid) {
        (Some(id), _) => ChatTarget::Group {
            name: name.unwrap_or_else(|| id.clone()),
            id,
            members: members.unwrap_or_default(),
        },
        (None, Some(uid)) => ChatTarget::Direct {
            callsign: callsign.unwrap_or_else(|| uid.clone()),
            uid,
        },
        (None, None) => ChatTarget::All,
    }
}

impl From<ChatMessage> for ChatDto {
    fn from(m: ChatMessage) -> Self {
        let (to_uid, to_callsign, group_id, group_name, group_members) = flatten(m.target);
        Self {
            message_id: m.message_id,
            sender_uid: m.sender_uid,
            sender_callsign: m.sender_callsign,
            to_uid,
            to_callsign,
            text: m.text,
            timestamp_ms: m.timestamp_ms,
            group_id,
            group_name,
            group_members,
            ext: m.ext,
        }
    }
}

impl From<ChatDto> for ChatMessage {
    fn from(d: ChatDto) -> Self {
        let target = target((
            d.to_uid,
            d.to_callsign,
            d.group_id,
            d.group_name,
            d.group_members,
        ));
        Self {
            message_id: d.message_id,
            sender_uid: d.sender_uid,
            sender_callsign: d.sender_callsign,
            target,
            text: d.text,
            timestamp_ms: d.timestamp_ms,
            ext: d.ext,
        }
    }
}

/// 表情、置頂、發言限制等聊天附屬動作（只在房間）。對象欄位與 [`ChatDto`] 相同。
#[derive(Debug, Clone, PartialEq)]
pub struct ChatSignalDto {
    pub id: String,
    pub sender_uid: String,
    pub to_uid: Option<String>,
    pub group_id: Option<String>,
    pub group_members: Option<Vec<String>>,
    /// 有值表示「目前狀態」，以新蓋舊；沒有值表示一次性事件。
    pub key: Option<String>,
    pub json: String,
    pub timestamp_ms: i64,
}

impl From<ChatSignal> for ChatSignalDto {
    fn from(s: ChatSignal) -> Self {
        let (to_uid, _, group_id, _, group_members) = flatten(s.target);
        Self {
            id: s.id,
            sender_uid: s.sender_uid,
            to_uid,
            group_id,
            group_members,
            key: s.key,
            json: s.json,
            timestamp_ms: s.timestamp_ms,
        }
    }
}

impl From<ChatSignalDto> for ChatSignal {
    fn from(d: ChatSignalDto) -> Self {
        Self {
            id: d.id,
            sender_uid: d.sender_uid,
            target: target((d.to_uid, None, d.group_id, None, d.group_members)),
            key: d.key,
            json: d.json,
            timestamp_ms: d.timestamp_ms,
        }
    }
}

/// 房間裡的其他成員。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RoomMemberDto {
    /// 伺服器的成員代碼，移除與移交時使用。
    pub id: String,
    pub uid: String,
    pub name: String,
    pub organizer: bool,
    pub host: bool,
    pub online: bool,
}

impl From<RoomMember> for RoomMemberDto {
    fn from(m: RoomMember) -> Self {
        Self {
            id: m.id,
            uid: m.uid,
            name: m.name,
            organizer: m.organizer,
            host: m.host,
            online: m.online,
        }
    }
}

/// 加入公開場次的申請。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct JoinRequestDto {
    pub id: String,
    pub name: String,
    pub public_key: String,
}

impl From<JoinRequest> for JoinRequestDto {
    fn from(r: JoinRequest) -> Self {
        Self {
            id: r.id,
            name: r.name,
            public_key: r.public_key,
        }
    }
}

/// 目前房間與自己的狀態（docs/ROOM-SERVER.md）。
#[derive(Debug, Clone, PartialEq)]
pub struct RoomStatusDto {
    pub name: String,
    /// `standby` 或 `active`。
    pub state: String,
    pub organizer: bool,
    /// 自己的陣營名稱；待分配為 None。
    pub faction: Option<String>,
    /// 自己在房間裡的 uid（換陣營會改變）與呼號。
    pub uid: String,
    pub callsign: String,
    /// 必須清除先前收到的成員與物件；`uid` 也不同時一併清除聊天。
    pub reset: bool,
    /// 自助場次的開場者。
    pub host: bool,
    /// 自助場次（端對端加密）。
    pub session: bool,
}

impl From<RoomStatus> for RoomStatusDto {
    fn from(s: RoomStatus) -> Self {
        Self {
            name: s.name,
            state: s.state,
            organizer: s.organizer,
            faction: s.faction,
            uid: s.uid,
            callsign: s.callsign,
            reset: s.reset,
            host: s.host,
            session: s.session,
        }
    }
}

/// 連線事件種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TakEventKind {
    Connecting,
    Connected,
    /// `code`、`detail`、`retry_in_ms`（None 表示已停止，不再重連）。
    Disconnected,
    /// `version`。
    ServerVersion,
    /// `position`、`is_contact`、`cot_type`。
    Unit,
    /// `uid`。
    UnitRemoved,
    /// `message`。
    Chat,
    /// `uid`（原訊息 id）、`cot_type`（`b-t-f-d` 已送達／`b-t-f-r` 已讀）、`receipt_from`：私訊回條。
    ChatReceipt,
    /// `route`：隊友分享的路線（新增或更新）。
    Route,
    /// `exercise`：演練事件（簽章由 App 檢查）。
    Exercise,
    /// `emergency`：緊急警報或取消。
    Emergency,
    /// `shape`：隊友畫的圖形（新增或更新）。
    Shape,
    /// `room`：進入房間，或房間狀態、自己的陣營改變。
    Room,
    /// `members`：房間成員的完整清單（不含自己）。
    RoomMembers,
    /// `uid`（訊息 id）、`ok`：房間已收下自己送出的聊天，或對象已不在房間。
    ChatSent,
    /// `signal`、`ok`（是否來自開場者或主辦方）：表情、置頂等。
    ChatSignal,
    /// `request`：有人申請加入公開的場次。
    JoinRequest,
    /// `uid`（申請 id）：申請已處理。
    JoinRequestGone,
}

/// 連線事件。依 `kind` 只填對應欄位（flutter_rust_bridge 不需 freezed 的扁平結構）。
#[derive(Debug, Clone, PartialEq)]
pub struct TakEventDto {
    pub kind: TakEventKind,
    pub code: Option<String>,
    pub detail: Option<String>,
    pub retry_in_ms: Option<u64>,
    pub version: Option<String>,
    pub position: Option<PositionDto>,
    pub is_contact: bool,
    pub cot_type: Option<String>,
    /// 使用者的隊伍色與職務（TAK 名稱）；標記為 None。
    pub team: Option<String>,
    pub role: Option<String>,
    /// 標記的備註。
    pub remarks: Option<String>,
    pub uid: Option<String>,
    pub message: Option<ChatDto>,
    pub route: Option<SharedRouteDto>,
    pub exercise: Option<ExerciseEventDto>,
    pub emergency: Option<EmergencyAlertDto>,
    pub shape: Option<MapShapeDto>,
    /// 回條發送者的 uid 或呼號（`ChatReceipt`）；封包沒帶時為 None。
    pub receipt_from: Option<String>,
    pub room: Option<RoomStatusDto>,
    pub members: Option<Vec<RoomMemberDto>>,
    pub signal: Option<ChatSignalDto>,
    pub request: Option<JoinRequestDto>,
    pub ok: Option<bool>,
}

impl TakEventDto {
    fn of(kind: TakEventKind) -> Self {
        Self {
            kind,
            code: None,
            detail: None,
            retry_in_ms: None,
            version: None,
            position: None,
            is_contact: false,
            cot_type: None,
            team: None,
            role: None,
            remarks: None,
            uid: None,
            message: None,
            route: None,
            exercise: None,
            emergency: None,
            shape: None,
            receipt_from: None,
            room: None,
            members: None,
            signal: None,
            request: None,
            ok: None,
        }
    }
}

impl From<ClientEvent> for TakEventDto {
    fn from(e: ClientEvent) -> Self {
        use TakEventKind as K;
        match e {
            ClientEvent::Connecting => Self::of(K::Connecting),
            ClientEvent::Connected => Self::of(K::Connected),
            ClientEvent::Disconnected {
                code,
                detail,
                retry_in_ms,
            } => Self {
                code: Some(code),
                detail: Some(detail),
                retry_in_ms,
                ..Self::of(K::Disconnected)
            },
            ClientEvent::ServerVersion(version) => Self {
                version: Some(version),
                ..Self::of(K::ServerVersion)
            },
            ClientEvent::Unit(u) => {
                let (team, role) = group_names(u.group);
                Self {
                    position: Some(u.report.into()),
                    is_contact: u.kind == UnitKind::Contact,
                    cot_type: Some(u.cot_type),
                    team,
                    role,
                    remarks: u.remarks,
                    ..Self::of(K::Unit)
                }
            }
            ClientEvent::UnitRemoved(uid) => Self {
                uid: Some(uid),
                ..Self::of(K::UnitRemoved)
            },
            ClientEvent::Chat(m) => Self {
                message: Some(m.into()),
                ..Self::of(K::Chat)
            },
            ClientEvent::ChatReceipt(r) => Self {
                uid: Some(r.message_id),
                cot_type: Some(r.kind.cot_type().into()),
                receipt_from: r.from,
                ..Self::of(K::ChatReceipt)
            },
            ClientEvent::Route(r) => Self {
                route: Some(r.into()),
                ..Self::of(K::Route)
            },
            ClientEvent::Exercise(e) => Self {
                exercise: Some(e.into()),
                ..Self::of(K::Exercise)
            },
            ClientEvent::Emergency(a) => Self {
                emergency: Some(a.into()),
                ..Self::of(K::Emergency)
            },
            ClientEvent::Shape(x) => Self {
                shape: Some(x.into()),
                ..Self::of(K::Shape)
            },
            ClientEvent::Room(r) => Self {
                room: Some(r.into()),
                ..Self::of(K::Room)
            },
            ClientEvent::RoomMembers(l) => Self {
                members: Some(l.into_iter().map(Into::into).collect()),
                ..Self::of(K::RoomMembers)
            },
            ClientEvent::ChatSent { id, ok } => Self {
                uid: Some(id),
                ok: Some(ok),
                ..Self::of(K::ChatSent)
            },
            ClientEvent::ChatSignal { signal, trusted } => Self {
                signal: Some(signal.into()),
                ok: Some(trusted),
                ..Self::of(K::ChatSignal)
            },
            ClientEvent::JoinRequest(r) => Self {
                request: Some(r.into()),
                ..Self::of(K::JoinRequest)
            },
            ClientEvent::JoinRequestGone(id) => Self {
                uid: Some(id),
                ..Self::of(K::JoinRequestGone)
            },
        }
    }
}

fn terr(e: TransportError) -> anyhow::Error {
    anyhow::anyhow!("{}: {}", e.code(), e)
}

/// 讀取 TAK Server 連線資料包（ZIP）。
pub fn tak_read_package(path: String) -> anyhow::Result<TakPackageDto> {
    let file =
        std::fs::File::open(&path).map_err(|e| anyhow::anyhow!("TAK_PACKAGE_INVALID: {e}"))?;
    let p = read_server_package(std::io::BufReader::new(file))
        .map_err(|e| anyhow::anyhow!("{}: {}", e.code(), e))?;
    Ok(TakPackageDto {
        description: p.description,
        host: p.host,
        port: p.port,
        protocol: p.protocol.map(|p| {
            match p {
                StreamProtocol::Ssl => "ssl",
                StreamProtocol::Tcp => "tcp",
                StreamProtocol::Quic => "quic",
            }
            .to_string()
        }),
        ca: p.ca,
        ca_password: p.ca_password,
        client_cert: p.client_cert,
        client_password: p.client_password,
        needs_enrollment: p.needs_enrollment,
    })
}

/// 檢查用戶端 `.p12` 與密碼，回傳憑證主體（例如 `CN=user1`）。
pub fn tak_inspect_identity(p12: Vec<u8>, password: String) -> anyhow::Result<String> {
    nextak_net::inspect_identity(&p12, &password)
        .map(|i| i.subject)
        .map_err(terr)
}

/// 檢查伺服器 CA（truststore `.p12` 或 PEM），回傳憑證數量。
pub fn tak_inspect_ca(ca: Vec<u8>, password: String) -> anyhow::Result<u32> {
    nextak_net::inspect_ca(&ca, &password)
        .map(|n| n as u32)
        .map_err(terr)
}

/// 開始連線（已有連線時先中斷）。事件經 `sink` 回傳，直到 [`tak_disconnect`]。
pub fn tak_connect(config: TakConnectDto, sink: StreamSink<TakEventDto>) -> anyhow::Result<()> {
    if config.host.trim().is_empty() || config.port == 0 {
        anyhow::bail!("TAK_CONFIG_INVALID: 缺少伺服器位址或埠");
    }
    let tls = if config.tls {
        // 先檢查憑證，錯誤立即回報，不進入重連迴圈。
        nextak_net::inspect_identity(&config.client_p12, &config.client_password).map_err(terr)?;
        nextak_net::inspect_ca(&config.ca, &config.ca_password).map_err(terr)?;
        Some(TlsSettings {
            client_p12: config.client_p12,
            client_password: config.client_password,
            ca: config.ca,
            ca_password: config.ca_password,
            verify_hostname: config.verify_hostname,
        })
    } else {
        None
    };
    start(
        ClientConfig {
            target: LinkTarget::Server(Endpoint {
                host: config.host.trim().to_string(),
                port: config.port,
                tls,
            }),
            uid: config.uid,
        },
        sink,
    );
    Ok(())
}

/// 以入場資格連線 NexTAK 房間；`key` 為自助場次的金鑰，一般房間為 None。
/// 會取代目前的 TAK Server 連線。事件與收發 API 和 TAK Server 相同。
///
/// 停止重試時（資格失效、被移出、房間結束、在別處連線）最後一筆 `Disconnected` 的
/// `retry_in_ms` 為 None，`code` 說明原因。
pub fn room_connect(
    url: String,
    credential: String,
    key: Option<String>,
    sink: StreamSink<TakEventDto>,
) -> anyhow::Result<()> {
    let key = key
        .map(|k| SessionKey::parse(&k))
        .transpose()
        .map_err(|_| anyhow::anyhow!("ROOM_KEY_INVALID"))?;
    start(
        ClientConfig {
            target: LinkTarget::Room(RoomTicket::new(url, credential, key)),
            uid: String::new(),
        },
        sink,
    );
    Ok(())
}

fn start(config: ClientConfig, sink: StreamSink<TakEventDto>) {
    tak_disconnect();
    let client = TakClient::start(config, move |e| {
        let _ = sink.add(e.into());
    });
    *CLIENT.lock().unwrap_or_else(|e| e.into_inner()) = Some(client);
}

/// 中斷連線（沒有連線時不做事）。
pub fn tak_disconnect() {
    let old = CLIENT.lock().unwrap_or_else(|e| e.into_inner()).take();
    if let Some(c) = old {
        c.stop();
    }
}

/// 送出自己的位置，附上自己的隊伍色與職務（TAK 名稱）。沒有連線時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_position(position: PositionDto, team: String, role: String) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_position(position.into(), group_of(&team, &role));
            true
        }
        None => false,
    }
}

/// 發出或取消緊急警報（斷線時排隊，重連後送出）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_emergency(alert: EmergencyAlertDto) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_emergency(alert.into());
            true
        }
        None => false,
    }
}

/// 送出演練事件（斷線時排隊，重連後送出）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_exercise(event: ExerciseEventDto) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_exercise(event.into());
            true
        }
        None => false,
    }
}

/// 分享（或更新）自己放的標記（斷線時排隊，重連後送出）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_marker(marker: MapMarkerDto) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_marker(marker.into());
            true
        }
        None => false,
    }
}

/// 分享（或更新）自己畫的圖形（斷線時排隊，重連後送出）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_shape(shape: MapShapeDto) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_shape(shape.into());
            true
        }
        None => false,
    }
}

/// 要求所有用戶端移除自己放的標記或圖形。`cot_type` 為標記的 CoT 類型（例如 `a-h-G`）。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_delete_marker(uid: String, cot_type: String) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.delete_marker(uid, cot_type);
            true
        }
        None => false,
    }
}

/// 送出聊天（斷線時排隊，重連後送出）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_chat(message: ChatDto, lat: Option<f64>, lon: Option<f64>) -> bool {
    let pos = lat.zip(lon);
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_chat(message.into(), pos);
            true
        }
        None => false,
    }
}

/// 送出聊天附屬動作（只用於房間；斷線時排隊）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_signal(signal: ChatSignalDto) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_signal(signal.into());
            true
        }
        None => false,
    }
}

/// 對收到的私訊 `original` 回送達（`read` 為 false）或已讀回條。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_receipt(original: ChatDto, read: bool, lat: Option<f64>, lon: Option<f64>) -> bool {
    let kind = if read {
        ReceiptKind::Read
    } else {
        ReceiptKind::Delivered
    };
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_receipt(original.into(), kind, lat.zip(lon));
            true
        }
        None => false,
    }
}

/// 分享（或更新）路線給 TAK Server 上的所有人（斷線時暫存最新一版）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_send_route(route: SharedRouteDto) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.send_route(route.into());
            true
        }
        None => false,
    }
}

/// 要求所有用戶端移除路線（抵達後撤除）。沒有連線設定時回傳 false。
#[flutter_rust_bridge::frb(sync)]
pub fn tak_delete_route(uid: String) -> bool {
    match CLIENT.lock().unwrap_or_else(|e| e.into_inner()).as_ref() {
        Some(c) => {
            c.delete_route(uid);
            true
        }
        None => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn chat_dto_roundtrip() {
        let d = ChatDto {
            message_id: "m".into(),
            sender_uid: "a".into(),
            sender_callsign: "A".into(),
            to_uid: Some("b".into()),
            to_callsign: Some("B".into()),
            text: "t".into(),
            timestamp_ms: 1,
            group_id: None,
            group_name: None,
            group_members: None,
            ext: Some("{}".into()),
        };
        let group = ChatDto {
            to_uid: None,
            to_callsign: None,
            group_id: Some("g".into()),
            group_name: Some("G".into()),
            group_members: Some(vec!["a".into(), "b".into()]),
            ..d.clone()
        };
        for d in [d, group] {
            let m: ChatMessage = d.clone().into();
            assert_eq!(ChatDto::from(m), d);
        }
    }

    #[test]
    fn errors_carry_code_prefix() {
        let e = tak_read_package("/nonexistent/x.zip".into()).unwrap_err();
        assert!(e.to_string().starts_with("TAK_PACKAGE_INVALID"));
        let e = tak_inspect_identity(b"bad".to_vec(), "x".into()).unwrap_err();
        assert!(e.to_string().starts_with("TLS_CLIENT_CERT_UNREADABLE"));
        assert!(!tak_send_position(
            PositionDto {
                uid: "u".into(),
                callsign: "c".into(),
                lat: 0.0,
                lon: 0.0,
                hae_m: None,
                accuracy_m: None,
                battery: None,
                timestamp_ms: 0,
                stale_ms: 1,
            },
            "Cyan".into(),
            "Team Member".into()
        ));
    }
}
