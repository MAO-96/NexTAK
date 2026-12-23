//! TAK Server 串流連線工作階段（XML 模式）。
//!
//! 在背景執行緒維持一條連線：送出自己的位置與聊天，收到的 CoT 轉成 NexTAK 模型後以
//! [`ClientEvent`] 回報。斷線自動重連（指數退避，最長 60 秒）；斷線期間只保留最新一筆
//! 位置，聊天排隊（最多 [`MAX_QUEUED_CHATS`] 則）待重連後送出。

use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender, TryRecvError};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

use chrono::Utc;
use nextak_model::emergency::EmergencyAlert;
use nextak_model::exercise::{ExerciseEvent, EXERCISE_COT_TYPE};
use nextak_model::shape::MapShape;
use nextak_model::{
    ChatMessage, ChatReceipt, ChatSignal, MapMarker, PositionReport, ReceiptKind, SharedRoute,
    TeamGroup, UnitKind,
};
use nextak_net::Endpoint;

use crate::chat::{
    chat_to_cot, cot_to_chat, cot_to_receipt, cot_to_signal, receipt_to_cot, signal_to_cot,
    SIGNAL_TYPE,
};
use crate::cot::{detail_attr, detail_text, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::emergency::{cot_emergency, emergency_to_cot};
use crate::exercise::{cot_exercise, exercise_to_cot};
use crate::link::{EventLink, Lost, ServerLink};
use crate::mapping::{cot_group, cot_to_position, position_to_cot_with, track_between, Track};
use crate::marker::marker_to_cot;
use crate::room::{RoomLink, RoomMember, RoomStatus, RoomTicket};
use crate::route::{cot_to_route, delete_cot, route_to_cot, ROUTE_TYPE};
use crate::shape::{cot_to_shape, is_shape_type, shape_to_cot};

/// 斷線期間最多排隊的聊天數。
pub const MAX_QUEUED_CHATS: usize = 100;

/// 斷線期間最多保留的演練事件數。
pub const MAX_QUEUED_EXERCISE: usize = 20;
/// 閒置多久送一次 ping（`t-x-c-t`），讓中間的 NAT／防火牆不會切斷閒置連線。
const PING_INTERVAL: Duration = Duration::from_secs(30);
pub(crate) const CONNECT_TIMEOUT: Duration = Duration::from_secs(15);
pub(crate) const POLL: Duration = Duration::from_millis(200);
const MAX_BACKOFF: Duration = Duration::from_secs(60);

/// 連線對象。
#[derive(Debug, Clone)]
pub enum LinkTarget {
    /// TAK Server（CoT XML 串流）。
    Server(Endpoint),
    /// NexTAK 房間（docs/ROOM-SERVER.md）。自己的 uid 由房間決定，見 [`RoomStatus`]。
    Room(RoomTicket),
}

/// 連線設定。
#[derive(Debug, Clone)]
pub struct ClientConfig {
    pub target: LinkTarget,
    /// 自己的 uid（用來忽略伺服器回送的自身事件）。
    pub uid: String,
}

/// 地圖上的單位更新。
#[derive(Debug, Clone, PartialEq)]
pub struct UnitUpdate {
    pub report: PositionReport,
    pub kind: UnitKind,
    /// 原始 CoT 類型（例如 `a-f-G-U-C`），UI 用來決定顏色。
    pub cot_type: String,
    /// 使用者的隊伍色與職務（`<__group>`）；一般標記為 None。
    pub group: Option<TeamGroup>,
    /// 標記的備註（`<remarks>`）；沒有或空白為 None。
    pub remarks: Option<String>,
}

/// 工作階段事件。
#[derive(Debug, Clone, PartialEq)]
pub enum ClientEvent {
    Connecting,
    Connected,
    /// 斷線；`code` 為穩定錯誤碼。`retry_in_ms` 為 None 表示已停止、不再重連。
    Disconnected {
        code: String,
        detail: String,
        retry_in_ms: Option<u64>,
    },
    ServerVersion(String),
    Unit(UnitUpdate),
    /// 單位、標記或路線被刪除（uid）。
    UnitRemoved(String),
    Chat(ChatMessage),
    /// 對方對自己私訊的送達／已讀回條（ROADMAP 1.23）。
    ChatReceipt(ChatReceipt),
    /// 隊友分享的路線（新增或更新）。
    Route(SharedRoute),
    /// 演練事件（倒地與救援，ADR-025）；簽章由上層檢查。
    Exercise(ExerciseEvent),
    /// 緊急警報或取消（ADR-027）。
    Emergency(EmergencyAlert),
    /// 隊友畫的圖形（新增或更新，ROADMAP 1.14）。
    Shape(MapShape),
    /// 進入房間，或房間狀態、自己的陣營改變。
    Room(RoomStatus),
    /// 看得到的房間成員（完整清單，不含自己）。
    RoomMembers(Vec<RoomMember>),
    /// 房間伺服器已處理自己送出的聊天；`ok` 為 false 表示對象已不在房間。
    ChatSent {
        id: String,
        ok: bool,
    },
    /// 表情、置頂等聊天附屬動作。`trusted` 表示來自開場者或主辦方。
    ChatSignal {
        signal: ChatSignal,
        trusted: bool,
    },
    /// 有人申請加入公開的場次（只有開場者收到）。
    JoinRequest(nextak_room::wire::JoinRequest),
    /// 申請已處理。
    JoinRequestGone(String),
}

enum Command {
    Position(PositionReport, TeamGroup),
    Chat(ChatMessage, Option<(f64, f64)>),
    Receipt(ChatMessage, ReceiptKind, Option<(f64, f64)>),
    Signal(ChatSignal),
    Route(SharedRoute),
    Marker(MapMarker),
    Shape(MapShape),
    /// 刪除（target uid, target CoT type）。
    Delete(String, String),
    Exercise(ExerciseEvent),
    Emergency(EmergencyAlert),
    Stop,
}

/// 背景連線的控制代碼。丟棄時會停止連線。
pub struct TakClient {
    tx: Sender<Command>,
    handle: Option<JoinHandle<()>>,
}

impl TakClient {
    /// 啟動背景連線。`on_event` 在背景執行緒呼叫。
    pub fn start<F>(config: ClientConfig, on_event: F) -> Self
    where
        F: FnMut(ClientEvent) + Send + 'static,
    {
        let (tx, rx) = mpsc::channel();
        let handle = std::thread::Builder::new()
            .name("nextak-tak-client".into())
            .spawn(move || Session::new(config, rx, on_event).run())
            .expect("無法建立執行緒");
        Self {
            tx,
            handle: Some(handle),
        }
    }

    /// 送出（或在斷線時暫存）自己的位置，附上自己的隊伍色與職務。
    pub fn send_position(&self, p: PositionReport, group: TeamGroup) {
        let _ = self.tx.send(Command::Position(p, group));
    }

    /// 送出聊天。`position` 為自己目前位置（放在 CoT point）。
    pub fn send_chat(&self, msg: ChatMessage, position: Option<(f64, f64)>) {
        let _ = self.tx.send(Command::Chat(msg, position));
    }

    /// 送出聊天附屬動作（只用於房間）。斷線期間排隊。
    pub fn send_signal(&self, s: ChatSignal) {
        let _ = self.tx.send(Command::Signal(s));
    }

    /// 對收到的私訊 `original` 回送達／已讀回條。斷線期間與聊天一起排隊。
    pub fn send_receipt(
        &self,
        original: ChatMessage,
        kind: ReceiptKind,
        position: Option<(f64, f64)>,
    ) {
        let _ = self.tx.send(Command::Receipt(original, kind, position));
    }

    /// 分享（或更新）路線。斷線期間只保留每條路線的最新一版。
    pub fn send_route(&self, r: SharedRoute) {
        let _ = self.tx.send(Command::Route(r));
    }

    /// 分享（或更新）自己放的標記。斷線期間只保留每個標記的最新一版。
    pub fn send_marker(&self, m: MapMarker) {
        let _ = self.tx.send(Command::Marker(m));
    }

    /// 分享（或更新）自己畫的圖形。斷線期間只保留每個圖形的最新一版。
    pub fn send_shape(&self, s: MapShape) {
        let _ = self.tx.send(Command::Shape(s));
    }

    /// 要求所有用戶端移除自己放的標記或圖形（`cot_type` 為該物件的類型）。
    pub fn delete_marker(&self, uid: String, cot_type: String) {
        let _ = self.tx.send(Command::Delete(uid, cot_type));
    }

    /// 送出演練事件。斷線期間最多保留 [`MAX_QUEUED_EXERCISE`] 則。
    pub fn send_exercise(&self, e: ExerciseEvent) {
        let _ = self.tx.send(Command::Exercise(e));
    }

    /// 發出或取消緊急警報。斷線期間只保留每個警報 uid 的最新一則。
    pub fn send_emergency(&self, a: EmergencyAlert) {
        let _ = self.tx.send(Command::Emergency(a));
    }

    /// 要求所有用戶端移除路線（例如抵達後撤除）。
    pub fn delete_route(&self, uid: String) {
        let _ = self.tx.send(Command::Delete(uid, ROUTE_TYPE.into()));
    }

    /// 停止並等待背景執行緒結束。
    pub fn stop(mut self) {
        self.shutdown();
    }

    fn shutdown(&mut self) {
        let _ = self.tx.send(Command::Stop);
        if let Some(h) = self.handle.take() {
            let _ = h.join();
        }
    }
}

impl Drop for TakClient {
    fn drop(&mut self) {
        self.shutdown();
    }
}

/// 待送出的回條：原訊息、種類、自己的位置。
type PendingReceipt = (ChatMessage, ReceiptKind, Option<(f64, f64)>);

struct Session<F> {
    config: ClientConfig,
    rx: Receiver<Command>,
    on_event: F,
    last_position: Option<(PositionReport, TeamGroup)>,
    /// 上一筆送出的位置與推算的移動方向。
    last_sent: Option<(PositionReport, Option<Track>)>,
    pending_chats: Vec<(ChatMessage, Option<(f64, f64)>)>,
    /// 待送出的回條（同一則訊息只留最新的種類）。
    pending_receipts: Vec<PendingReceipt>,
    pending_signals: Vec<ChatSignal>,
    /// 待送出的路線（每個 uid 只留最新一版）。
    pending_routes: Vec<SharedRoute>,
    pending_markers: Vec<MapMarker>,
    pending_shapes: Vec<MapShape>,
    pending_deletes: Vec<(String, String)>,
    pending_exercise: Vec<ExerciseEvent>,
    pending_emergency: Vec<EmergencyAlert>,
    stopped: bool,
}

enum Outcome {
    Stopped,
    Lost(Lost),
}

impl<F: FnMut(ClientEvent)> Session<F> {
    fn new(config: ClientConfig, rx: Receiver<Command>, on_event: F) -> Self {
        Self {
            config,
            rx,
            on_event,
            last_position: None,
            last_sent: None,
            pending_chats: Vec::new(),
            pending_receipts: Vec::new(),
            pending_signals: Vec::new(),
            pending_routes: Vec::new(),
            pending_markers: Vec::new(),
            pending_shapes: Vec::new(),
            pending_deletes: Vec::new(),
            pending_exercise: Vec::new(),
            pending_emergency: Vec::new(),
            stopped: false,
        }
    }

    fn emit(&mut self, e: ClientEvent) {
        (self.on_event)(e);
    }

    fn open(&self) -> Result<Box<dyn EventLink>, Lost> {
        Ok(match &self.config.target {
            LinkTarget::Server(e) => Box::new(ServerLink::open(e, &self.config.uid)?),
            LinkTarget::Room(t) => Box::new(RoomLink::open(t)?),
        })
    }

    fn run(mut self) {
        let mut backoff = Duration::from_secs(2);
        let mut last = Lost::retry("STOPPED", String::new());
        loop {
            self.emit(ClientEvent::Connecting);
            let (lost, connected) = match self.open() {
                Ok(link) => {
                    self.emit(ClientEvent::Connected);
                    match self.serve(link) {
                        Outcome::Stopped => break,
                        Outcome::Lost(l) => (l, true),
                    }
                }
                Err(l) => (l, false),
            };
            if self.stopped {
                break;
            }
            if lost.fatal {
                last = lost;
                break;
            }
            if connected {
                backoff = Duration::from_secs(2);
            }
            self.emit(ClientEvent::Disconnected {
                code: lost.code,
                detail: lost.detail,
                retry_in_ms: Some(backoff.as_millis() as u64),
            });
            if !self.wait(backoff) {
                break;
            }
            backoff = (backoff * 2).min(MAX_BACKOFF);
        }
        self.emit(ClientEvent::Disconnected {
            code: last.code,
            detail: last.detail,
            retry_in_ms: None,
        });
    }

    /// 斷線等待期間仍收命令（暫存位置與聊天）。回傳 false 表示收到停止。
    fn wait(&mut self, d: Duration) -> bool {
        let until = Instant::now() + d;
        loop {
            let left = until.saturating_duration_since(Instant::now());
            if left.is_zero() {
                return true;
            }
            match self.rx.recv_timeout(left) {
                Ok(cmd) => {
                    if !self.queue(cmd) {
                        return false;
                    }
                }
                Err(RecvTimeoutError::Timeout) => return true,
                Err(RecvTimeoutError::Disconnected) => {
                    self.stopped = true;
                    return false;
                }
            }
        }
    }

    /// 把命令放進暫存。回傳 false 表示停止。
    fn queue(&mut self, cmd: Command) -> bool {
        match cmd {
            Command::Position(p, g) => self.last_position = Some((p, g)),
            Command::Chat(m, pos) => {
                // 上層會重送沒有回覆的訊息，同一則只排一次。
                self.pending_chats
                    .retain(|(x, _)| x.message_id != m.message_id);
                if self.pending_chats.len() >= MAX_QUEUED_CHATS {
                    self.pending_chats.remove(0);
                }
                self.pending_chats.push((m, pos));
            }
            Command::Receipt(m, kind, pos) => {
                // 已讀包含送達：已排了已讀時不再排送達。
                if kind == ReceiptKind::Delivered
                    && self
                        .pending_receipts
                        .iter()
                        .any(|(x, k, _)| x.message_id == m.message_id && *k == ReceiptKind::Read)
                {
                    return true;
                }
                self.pending_receipts
                    .retain(|(x, _, _)| x.message_id != m.message_id);
                if self.pending_receipts.len() >= MAX_QUEUED_CHATS {
                    self.pending_receipts.remove(0);
                }
                self.pending_receipts.push((m, kind, pos));
            }
            Command::Signal(s) => {
                if s.key.is_some() {
                    self.pending_signals.retain(|x| x.key != s.key);
                }
                if self.pending_signals.len() >= MAX_QUEUED_CHATS {
                    self.pending_signals.remove(0);
                }
                self.pending_signals.push(s);
            }
            Command::Route(r) => {
                self.pending_routes.retain(|x| x.uid != r.uid);
                self.pending_deletes.retain(|(u, _)| *u != r.uid);
                self.pending_routes.push(r);
            }
            Command::Marker(m) => {
                self.pending_markers.retain(|x| x.uid != m.uid);
                self.pending_deletes.retain(|(u, _)| *u != m.uid);
                self.pending_markers.push(m);
            }
            Command::Shape(x) => {
                self.pending_shapes.retain(|y| y.uid != x.uid);
                self.pending_deletes.retain(|(u, _)| *u != x.uid);
                self.pending_shapes.push(x);
            }
            Command::Delete(uid, ty) => {
                self.pending_routes.retain(|x| x.uid != uid);
                self.pending_markers.retain(|x| x.uid != uid);
                self.pending_shapes.retain(|x| x.uid != uid);
                if !self.pending_deletes.iter().any(|(u, _)| *u == uid) {
                    self.pending_deletes.push((uid, ty));
                }
            }
            Command::Exercise(e) => {
                if self.pending_exercise.len() >= MAX_QUEUED_EXERCISE {
                    self.pending_exercise.remove(0);
                }
                self.pending_exercise.push(e);
            }
            Command::Emergency(a) => {
                self.pending_emergency.retain(|x| x.uid != a.uid);
                self.pending_emergency.push(a);
            }
            Command::Stop => {
                self.stopped = true;
                return false;
            }
        }
        true
    }

    fn serve(&mut self, mut link: Box<dyn EventLink>) -> Outcome {
        let mut last_write = Instant::now();
        loop {
            // 1. 處理命令。
            loop {
                match self.rx.try_recv() {
                    Ok(cmd) => {
                        if !self.queue(cmd) {
                            return Outcome::Stopped;
                        }
                    }
                    Err(TryRecvError::Empty) => break,
                    Err(TryRecvError::Disconnected) => {
                        self.stopped = true;
                        return Outcome::Stopped;
                    }
                }
            }
            let mut out: Vec<CotEvent> = Vec::new();
            if let Some((p, group)) = self.last_position.take() {
                // 無效座標（例如尚未定位）直接略過。
                // 方向與速度由上一筆送出的位置推算，ATAK 依此轉動箭頭。
                let track = self
                    .last_sent
                    .as_ref()
                    .and_then(|(prev, t)| track_between(prev, &p, t.map_or(0.0, |t| t.course_deg)));
                if let Ok(e) = position_to_cot_with(&p, track, group) {
                    out.push(e);
                    let keep = track.or_else(|| self.last_sent.as_ref().and_then(|s| s.1));
                    self.last_sent = Some((p, keep));
                }
            }
            for (m, pos) in self.pending_chats.drain(..) {
                if let Ok(e) = chat_to_cot(&m, pos) {
                    out.push(e);
                }
            }
            for s in self.pending_signals.drain(..) {
                if let Ok(e) = signal_to_cot(&s) {
                    out.push(e);
                }
            }
            let now_ms = Utc::now().timestamp_millis();
            for (m, kind, pos) in self.pending_receipts.drain(..) {
                if let Ok(e) = receipt_to_cot(&m, kind, &self.config.uid, pos, now_ms) {
                    out.push(e);
                }
            }
            for r in self.pending_routes.drain(..) {
                if let Ok(e) = route_to_cot(&r) {
                    out.push(e);
                }
            }
            for m in self.pending_markers.drain(..) {
                if let Ok(e) = marker_to_cot(&m) {
                    out.push(e);
                }
            }
            for x in self.pending_shapes.drain(..) {
                if let Ok(e) = shape_to_cot(&x) {
                    out.push(e);
                }
            }
            for (uid, ty) in self.pending_deletes.drain(..) {
                out.push(delete_cot(&self.config.uid, &uid, &ty, now_ms));
            }
            for a in self.pending_emergency.drain(..) {
                if let Ok(c) = emergency_to_cot(&a) {
                    out.push(c);
                }
            }
            for e in self.pending_exercise.drain(..) {
                let uid = format!(
                    "{}.ex.{}.{}.{}",
                    self.config.uid,
                    e.at_s,
                    e.action.code(),
                    e.target_uid
                );
                if let Ok(c) = exercise_to_cot(&uid, &e) {
                    out.push(c);
                }
            }
            if link.needs_ping() && out.is_empty() && last_write.elapsed() >= PING_INTERVAL {
                out.push(ping(&self.config.uid));
            }
            for e in out {
                if let Err(l) = link.send(e) {
                    return Outcome::Lost(l);
                }
                last_write = Instant::now();
            }

            // 2. 讀取。
            match link.poll() {
                Ok(events) => {
                    for e in events {
                        self.emit(e);
                    }
                }
                Err(l) => return Outcome::Lost(l),
            }
        }
    }
}

/// 把收到的 CoT 轉成工作階段事件（純函式，方便測試）。
pub fn interpret(e: &CotEvent, own_uid: &str) -> Vec<ClientEvent> {
    let t = e.cot_type.as_str();
    if t == "t-x-takp-v" {
        return detail_attr(&e.detail_xml, b"TakServerVersionInfo", b"serverVersion")
            .map(|v| vec![ClientEvent::ServerVersion(v)])
            .unwrap_or_default();
    }
    if t == crate::chat::CHAT_TYPE {
        return cot_to_chat(e)
            .filter(|m| m.sender_uid != own_uid)
            .map(|m| vec![ClientEvent::Chat(m)])
            .unwrap_or_default();
    }
    if t == "b-t-f-d" || t == "b-t-f-r" {
        // 不依 link uid 過濾自己：對方的回條可能沿用原訊息的 link（即自己的 uid）。
        // 自己送出的回條就算被轉回來，App 也只接受「自己送出的私訊」的回條，不會誤記。
        return cot_to_receipt(e)
            .map(|r| vec![ClientEvent::ChatReceipt(r)])
            .unwrap_or_default();
    }
    if t == SIGNAL_TYPE {
        return cot_to_signal(e)
            .filter(|s| s.sender_uid != own_uid)
            .map(|signal| {
                vec![ClientEvent::ChatSignal {
                    signal,
                    trusted: false,
                }]
            })
            .unwrap_or_default();
    }
    if t == "t-x-d-d" {
        return detail_attr(&e.detail_xml, b"link", b"uid")
            .map(|u| vec![ClientEvent::UnitRemoved(u)])
            .unwrap_or_default();
    }
    if t.starts_with("b-a-") {
        return cot_emergency(e)
            .filter(|a| a.author_uid != own_uid)
            .map(|a| vec![ClientEvent::Emergency(a)])
            .unwrap_or_default();
    }
    if t == EXERCISE_COT_TYPE {
        return cot_exercise(e)
            .filter(|x| x.actor_uid != own_uid)
            .map(|x| vec![ClientEvent::Exercise(x)])
            .unwrap_or_default();
    }
    if is_shape_type(t) {
        return cot_to_shape(e)
            .filter(|x| x.creator_uid != own_uid)
            .map(|x| vec![ClientEvent::Shape(x)])
            .unwrap_or_default();
    }
    if t == ROUTE_TYPE {
        return cot_to_route(e)
            .filter(|r| r.owner_uid != own_uid)
            .map(|r| vec![ClientEvent::Route(r)])
            .unwrap_or_default();
    }
    // `a-` 為人員與單位標記，`b-m-p-` 為點標記（spot、航點等）。
    if (t.starts_with("a-") || t.starts_with("b-m-p-")) && e.uid != own_uid {
        let kind = if detail_attr(&e.detail_xml, b"contact", b"endpoint").is_some() {
            UnitKind::Contact
        } else {
            UnitKind::Marker
        };
        return vec![ClientEvent::Unit(UnitUpdate {
            report: cot_to_position(e),
            kind,
            cot_type: e.cot_type.clone(),
            group: cot_group(e),
            remarks: detail_text(&e.detail_xml, b"remarks").filter(|r| !r.trim().is_empty()),
        })];
    }
    Vec::new()
}

/// 連線保持用的 ping 事件。
fn ping(uid: &str) -> CotEvent {
    let now = Utc::now();
    CotEvent {
        version: "2.0".into(),
        uid: format!("{uid}-ping"),
        cot_type: "t-x-c-t".into(),
        how: "h-g-i-g-o".into(),
        time: now,
        start: now,
        stale: now + chrono::Duration::seconds(20),
        point: CotPoint {
            lat: 0.0,
            lon: 0.0,
            hae: UNKNOWN_ERROR,
            ce: UNKNOWN_ERROR,
            le: UNKNOWN_ERROR,
        },
        detail_xml: String::new(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use nextak_model::ChatTarget;
    use std::io::{Read, Write};
    use std::net::TcpListener;
    use std::sync::{Arc, Mutex};

    const ATAK_PLI: &str = r#"<event version="2.0" uid="ANDROID-1" type="a-f-G-U-C" how="m-g" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="25.0" lon="121.5" hae="0" ce="5" le="9999999"/><detail><contact callsign="BRAVO" endpoint="*:-1:stcp"/></detail></event>"#;
    const MARKER: &str = r#"<event version="2.0" uid="M-1" type="a-n-G" how="h-g-i-g-o" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="25.01" lon="121.5" hae="0" ce="5" le="9999999"/><detail><contact callsign="MARK"/></detail></event>"#;
    const SPOT: &str = r#"<event version="2.0" uid="S-1" type="b-m-p-s-m" how="h-g-i-g-o" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="25.02" lon="121.5" hae="0" ce="5" le="9999999"/><detail><contact callsign="SPOT 1"/><remarks>bridge out</remarks></detail></event>"#;
    const DELETE: &str = r#"<event version="2.0" uid="M-1-DEL" type="t-x-d-d" how="h-g-i-g-o" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="0" lon="0" hae="0" ce="0" le="0"/><detail><link uid="M-1" relation="none" type="none"/><__forcedelete/></detail></event>"#;
    const VERSION: &str = r#"<event version="2.0" uid="takp" type="t-x-takp-v" how="m-g" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="0" lon="0" hae="0" ce="0" le="0"/><detail><TakControl><TakProtocolSupport version="1"/><TakServerVersionInfo serverVersion="5.7-TEST" apiVersion="3"/></TakControl></detail></event>"#;

    fn parse(xml: &str) -> CotEvent {
        CotEvent::from_xml(xml).unwrap()
    }

    #[test]
    fn interprets_emergency() {
        use nextak_model::emergency::EmergencyKind;
        let a = EmergencyAlert {
            uid: "OTHER-9-1-1".into(),
            author_uid: "OTHER".into(),
            callsign: "BRAVO".into(),
            kind: EmergencyKind::Alert911,
            cancelled: false,
            lat: 25.0,
            lon: 121.0,
            timestamp_ms: 1_765_900_000_000,
            stale_ms: 1_765_900_060_000,
        };
        let cot = emergency_to_cot(&a).unwrap();
        assert_eq!(interpret(&cot, "ME"), vec![ClientEvent::Emergency(a)]);
        assert!(interpret(&cot, "OTHER").is_empty());
    }

    #[test]
    fn interprets_chat_receipts() {
        let original = ChatMessage {
            message_id: "MSG-1".into(),
            sender_uid: "ME".into(),
            sender_callsign: "ALPHA".into(),
            target: ChatTarget::Direct {
                uid: "PEER".into(),
                callsign: "BRAVO".into(),
            },
            text: "hi".into(),
            timestamp_ms: 0,
            ext: None,
        };
        let cot =
            crate::chat::receipt_to_cot(&original, ReceiptKind::Read, "PEER", None, 0).unwrap();
        assert_eq!(
            interpret(&cot, "ME"),
            vec![ClientEvent::ChatReceipt(ChatReceipt {
                message_id: "MSG-1".into(),
                kind: ReceiptKind::Read,
                from: Some("PEER".into()),
            })]
        );
    }

    #[test]
    fn interprets_exercise_events() {
        use nextak_model::exercise::{CasualtyState, ExerciseAction};
        let ev = ExerciseEvent {
            exercise_id: "a1b2c3d4".into(),
            action: ExerciseAction::Status,
            target_uid: "OTHER".into(),
            actor_uid: "OTHER".into(),
            state: Some(CasualtyState::Downed),
            token: None,
            at_s: 1_765_900_000,
            signature: None,
            name: None,
            points: None,
            deadline_s: None,
        };
        let cot = exercise_to_cot("x", &ev).unwrap();
        assert_eq!(
            interpret(&cot, "ME"),
            vec![ClientEvent::Exercise(ev.clone())]
        );
        assert!(interpret(&cot, "OTHER").is_empty(), "自己送的不重複處理");
    }

    #[test]
    fn interprets_server_traffic() {
        match &interpret(&parse(ATAK_PLI), "ME")[..] {
            [ClientEvent::Unit(u)] => {
                assert_eq!(u.kind, UnitKind::Contact);
                assert_eq!(u.report.callsign, "BRAVO");
            }
            other => panic!("{other:?}"),
        }
        match &interpret(&parse(MARKER), "ME")[..] {
            [ClientEvent::Unit(u)] => {
                assert_eq!(u.kind, UnitKind::Marker);
                assert_eq!(u.remarks, None);
            }
            other => panic!("{other:?}"),
        }
        // ATAK 的點標記（spot map）也顯示，帶備註。
        match &interpret(&parse(SPOT), "ME")[..] {
            [ClientEvent::Unit(u)] => {
                assert_eq!(u.cot_type, "b-m-p-s-m");
                assert_eq!(u.remarks.as_deref(), Some("bridge out"));
            }
            other => panic!("{other:?}"),
        }
        assert_eq!(
            interpret(&parse(DELETE), "ME"),
            vec![ClientEvent::UnitRemoved("M-1".into())]
        );
        assert_eq!(
            interpret(&parse(VERSION), "ME"),
            vec![ClientEvent::ServerVersion("5.7-TEST".into())]
        );
        // 自己的位置被伺服器回送時忽略。
        assert!(interpret(&parse(ATAK_PLI), "ANDROID-1").is_empty());
    }

    fn shared_route(owner: &str, now: i64) -> SharedRoute {
        SharedRoute {
            uid: format!("{owner}.nav.1"),
            name: "ALPHA NAV".into(),
            owner_uid: owner.into(),
            owner_callsign: "ALPHA".into(),
            mode: nextak_model::TravelMode::Walk,
            points: vec![(24.0, 120.0), (24.001, 120.001)],
            eta_ms: Some(now + 60_000),
            remaining_m: Some(150.0),
            timestamp_ms: now,
            stale_ms: now + 600_000,
        }
    }

    #[test]
    fn interprets_shapes_and_ignores_own() {
        use nextak_model::shape::{ShapeKind, DEFAULT_STROKE_ARGB};
        let s = MapShape {
            uid: "S-1".into(),
            name: "OBJ".into(),
            kind: ShapeKind::Circle,
            points: vec![(24.0, 120.0)],
            radius_m: 100.0,
            stroke_argb: DEFAULT_STROKE_ARGB,
            stroke_weight: 3.0,
            fill_argb: None,
            remarks: String::new(),
            creator_uid: "ANDROID-2".into(),
            creator_callsign: "ALPHA".into(),
            timestamp_ms: 1_767_225_600_000,
            stale_ms: 1_767_225_700_000,
        };
        let e = shape_to_cot(&s).unwrap();
        match interpret(&e, "NEXTAK-ME").as_slice() {
            [ClientEvent::Shape(x)] => assert_eq!(x.name, "OBJ"),
            other => panic!("{other:?}"),
        }
        assert!(interpret(&e, "ANDROID-2").is_empty());
    }

    #[test]
    fn interprets_routes_and_ignores_own() {
        let now = 1_767_225_600_000;
        let xml = route_to_cot(&shared_route("ANDROID-2", now))
            .unwrap()
            .to_xml();
        match &interpret(&parse(&xml), "ME")[..] {
            [ClientEvent::Route(r)] => assert_eq!(r.owner_callsign, "ALPHA"),
            other => panic!("{other:?}"),
        }
        // 伺服器回送自己分享的路線時忽略。
        assert!(interpret(&parse(&xml), "ANDROID-2").is_empty());
        // 刪除路線。
        let del = delete_cot("ANDROID-2", "ANDROID-2.nav.1", ROUTE_TYPE, now).to_xml();
        assert_eq!(
            interpret(&parse(&del), "ME"),
            vec![ClientEvent::UnitRemoved("ANDROID-2.nav.1".into())]
        );
    }

    fn me(now: i64) -> PositionReport {
        PositionReport {
            uid: "NEXTAK-TEST".into(),
            callsign: "ALPHA".into(),
            lat: 24.0,
            lon: 120.0,
            hae_m: None,
            accuracy_m: Some(5.0),
            battery: None,
            timestamp_ms: now,
            stale_ms: now + 60_000,
        }
    }

    fn wait_for<T>(mut f: impl FnMut() -> Option<T>) -> T {
        for _ in 0..100 {
            if let Some(v) = f() {
                return v;
            }
            std::thread::sleep(Duration::from_millis(50));
        }
        panic!("等待逾時");
    }

    /// 以本機明文 TCP 假伺服器驗證完整收發與重連。
    #[test]
    fn end_to_end_over_plain_tcp_with_reconnect() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let port = listener.local_addr().unwrap().port();
        let events = Arc::new(Mutex::new(Vec::<ClientEvent>::new()));
        let ev2 = events.clone();
        let client = TakClient::start(
            ClientConfig {
                target: LinkTarget::Server(Endpoint {
                    host: "127.0.0.1".into(),
                    port,
                    tls: None,
                }),
                uid: "NEXTAK-TEST".into(),
            },
            move |e| ev2.lock().unwrap().push(e),
        );

        // 第一條連線：伺服器送出 ATAK 位置與聊天，讀取 NexTAK 送來的位置與聊天。
        let (mut sock, _) = listener.accept().unwrap();
        sock.set_read_timeout(Some(Duration::from_millis(100)))
            .unwrap();
        let chat_in = ChatMessage {
            message_id: "m1".into(),
            sender_uid: "ANDROID-1".into(),
            sender_callsign: "BRAVO".into(),
            target: ChatTarget::All,
            text: "hello 中文".into(),
            timestamp_ms: 1_767_225_600_000,
            ext: None,
        };
        let chat_xml = chat_to_cot(&chat_in, None).unwrap().to_xml();
        // 分兩段送，測試切分。
        let both = format!("{VERSION}{ATAK_PLI}{chat_xml}");
        let (a, b) = both.as_bytes().split_at(both.len() / 2);
        sock.write_all(a).unwrap();
        sock.flush().unwrap();
        std::thread::sleep(Duration::from_millis(50));
        sock.write_all(b).unwrap();

        let now = Utc::now().timestamp_millis();
        client.send_position(me(now), TeamGroup::default());
        client.send_chat(
            ChatMessage {
                message_id: "m2".into(),
                sender_uid: "NEXTAK-TEST".into(),
                sender_callsign: "ALPHA".into(),
                target: ChatTarget::Direct {
                    uid: "ANDROID-1".into(),
                    callsign: "BRAVO".into(),
                },
                text: "私訊".into(),
                timestamp_ms: now,
                ext: None,
            },
            Some((24.0, 120.0)),
        );
        let mut received = Vec::new();
        let got = wait_for(|| {
            let mut buf = [0u8; 4096];
            if let Ok(n) = sock.read(&mut buf) {
                received.extend_from_slice(&buf[..n]);
            }
            let s = String::from_utf8_lossy(&received).into_owned();
            (s.contains("a-f-G-U-C") && s.contains("私訊")).then_some(s)
        });
        assert!(got.contains("callsign=\"ALPHA\""));
        assert!(got.contains("<marti><dest callsign=\"BRAVO\"/></marti>"));

        // 分享路線後撤除：送出 b-m-r，之後送 t-x-d-d。
        let mut read_until = |needle: &str| {
            let mut received = Vec::new();
            wait_for(|| {
                let mut buf = [0u8; 4096];
                if let Ok(n) = sock.read(&mut buf) {
                    received.extend_from_slice(&buf[..n]);
                }
                let s = String::from_utf8_lossy(&received).into_owned();
                s.contains(needle).then_some(s)
            })
        };
        client.send_route(shared_route("NEXTAK-TEST", now));
        assert!(read_until("b-m-r").contains("method=\"Walking\""));
        client.delete_route("NEXTAK-TEST.nav.1".into());
        assert!(read_until("t-x-d-d").contains("<link uid=\"NEXTAK-TEST.nav.1\""));

        // 放標記、刪除標記。
        client.send_marker(nextak_model::MapMarker {
            uid: "NEXTAK-MARKER-1".into(),
            name: "OP1".into(),
            affiliation: nextak_model::MarkerAffiliation::Hostile,
            lat: 24.0,
            lon: 120.0,
            remarks: String::new(),
            creator_uid: "NEXTAK-TEST".into(),
            creator_callsign: "ALPHA".into(),
            timestamp_ms: now,
            stale_ms: now + 60_000,
        });
        assert!(read_until("NEXTAK-MARKER-1").contains("type=\"a-h-G\""));
        client.delete_marker("NEXTAK-MARKER-1".into(), "a-h-G".into());
        assert!(read_until("t-x-d-d")
            .contains("<link uid=\"NEXTAK-MARKER-1\" relation=\"none\" type=\"a-h-G\"/>"));

        wait_for(|| {
            let ev = events.lock().unwrap();
            let has_chat = ev
                .iter()
                .any(|e| matches!(e, ClientEvent::Chat(m) if m.text == "hello 中文"));
            let has_unit = ev.iter().any(|e| matches!(e, ClientEvent::Unit(_)));
            let has_ver = ev.contains(&ClientEvent::ServerVersion("5.7-TEST".into()));
            (has_chat && has_unit && has_ver).then_some(())
        });

        // 伺服器斷線 → 客戶端回報斷線並在退避後重連。
        drop(sock);
        wait_for(|| {
            events
                .lock()
                .unwrap()
                .iter()
                .any(|e| {
                    matches!(
                        e,
                        ClientEvent::Disconnected {
                            retry_in_ms: Some(_),
                            ..
                        }
                    )
                })
                .then_some(())
        });
        // 斷線期間送出的聊天在重連後送達。
        client.send_chat(
            ChatMessage {
                message_id: "m3".into(),
                sender_uid: "NEXTAK-TEST".into(),
                sender_callsign: "ALPHA".into(),
                target: ChatTarget::All,
                text: "queued".into(),
                timestamp_ms: now,
                ext: None,
            },
            None,
        );
        let (mut sock2, _) = listener.accept().unwrap();
        sock2
            .set_read_timeout(Some(Duration::from_millis(100)))
            .unwrap();
        let mut received = Vec::new();
        wait_for(|| {
            let mut buf = [0u8; 4096];
            if let Ok(n) = sock2.read(&mut buf) {
                received.extend_from_slice(&buf[..n]);
            }
            String::from_utf8_lossy(&received)
                .contains("queued")
                .then_some(())
        });

        client.stop();
        let ev = events.lock().unwrap();
        assert!(matches!(
            ev.last(),
            Some(ClientEvent::Disconnected {
                retry_in_ms: None,
                ..
            })
        ));
    }
}
