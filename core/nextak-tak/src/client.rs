//! TAK Server 串流連線工作階段（XML 模式）。
//!
//! 在背景執行緒維持一條連線：送出自己的位置與聊天，收到的 CoT 轉成 NexTAK 模型後以
//! [`ClientEvent`] 回報。斷線自動重連（指數退避，最長 60 秒）；斷線期間只保留最新一筆
//! 位置，聊天排隊（最多 [`MAX_QUEUED_CHATS`] 則）待重連後送出。

use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender, TryRecvError};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

use chrono::Utc;
use nextak_model::{ChatMessage, PositionReport, UnitKind};
use nextak_net::{ByteStream, Endpoint};

use crate::chat::{chat_to_cot, cot_to_chat};
use crate::cot::{detail_attr, CotEvent, CotPoint, UNKNOWN_ERROR};
use crate::framer::EventFramer;
use crate::mapping::{cot_to_position, position_to_cot_with, track_between, Track};

/// 斷線期間最多排隊的聊天數。
pub const MAX_QUEUED_CHATS: usize = 100;
/// 閒置多久送一次 ping（`t-x-c-t`），讓中間的 NAT／防火牆不會切斷閒置連線。
const PING_INTERVAL: Duration = Duration::from_secs(30);
const CONNECT_TIMEOUT: Duration = Duration::from_secs(15);
const POLL: Duration = Duration::from_millis(200);
const MAX_BACKOFF: Duration = Duration::from_secs(60);

/// 連線設定。
#[derive(Debug, Clone)]
pub struct ClientConfig {
    pub endpoint: Endpoint,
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
    UnitRemoved(String),
    Chat(ChatMessage),
}

enum Command {
    Position(PositionReport),
    Chat(ChatMessage, Option<(f64, f64)>),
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

    /// 送出（或在斷線時暫存）自己的位置。
    pub fn send_position(&self, p: PositionReport) {
        let _ = self.tx.send(Command::Position(p));
    }

    /// 送出聊天。`position` 為自己目前位置（放在 CoT point）。
    pub fn send_chat(&self, msg: ChatMessage, position: Option<(f64, f64)>) {
        let _ = self.tx.send(Command::Chat(msg, position));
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

struct Session<F> {
    config: ClientConfig,
    rx: Receiver<Command>,
    on_event: F,
    last_position: Option<PositionReport>,
    /// 上一筆送出的位置與推算的移動方向。
    last_sent: Option<(PositionReport, Option<Track>)>,
    pending_chats: Vec<(ChatMessage, Option<(f64, f64)>)>,
    stopped: bool,
}

enum Outcome {
    Stopped,
    Lost(String, String),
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
            stopped: false,
        }
    }

    fn emit(&mut self, e: ClientEvent) {
        (self.on_event)(e);
    }

    fn run(mut self) {
        let mut backoff = Duration::from_secs(2);
        loop {
            self.emit(ClientEvent::Connecting);
            let (code, detail, connected) =
                match nextak_net::connect(&self.config.endpoint, CONNECT_TIMEOUT, POLL) {
                    Ok(stream) => {
                        self.emit(ClientEvent::Connected);
                        match self.serve(stream) {
                            Outcome::Stopped => break,
                            Outcome::Lost(code, detail) => (code, detail, true),
                        }
                    }
                    Err(e) => (e.code().to_string(), e.to_string(), false),
                };
            if self.stopped {
                break;
            }
            if connected {
                backoff = Duration::from_secs(2);
            }
            self.emit(ClientEvent::Disconnected {
                code,
                detail,
                retry_in_ms: Some(backoff.as_millis() as u64),
            });
            if !self.wait(backoff) {
                break;
            }
            backoff = (backoff * 2).min(MAX_BACKOFF);
        }
        self.emit(ClientEvent::Disconnected {
            code: "STOPPED".into(),
            detail: String::new(),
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
            Command::Position(p) => self.last_position = Some(p),
            Command::Chat(m, pos) => {
                if self.pending_chats.len() >= MAX_QUEUED_CHATS {
                    self.pending_chats.remove(0);
                }
                self.pending_chats.push((m, pos));
            }
            Command::Stop => {
                self.stopped = true;
                return false;
            }
        }
        true
    }

    fn serve(&mut self, mut stream: Box<dyn ByteStream>) -> Outcome {
        let mut framer = EventFramer::new();
        let mut chunk = [0u8; 16 * 1024];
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
            let mut out: Vec<String> = Vec::new();
            if let Some(p) = self.last_position.take() {
                // 無效座標（例如尚未定位）直接略過。
                // 方向與速度由上一筆送出的位置推算，ATAK 依此轉動箭頭。
                let track = self
                    .last_sent
                    .as_ref()
                    .and_then(|(prev, t)| track_between(prev, &p, t.map_or(0.0, |t| t.course_deg)));
                if let Ok(e) = position_to_cot_with(&p, track) {
                    out.push(e.to_xml());
                    let keep = track.or_else(|| self.last_sent.as_ref().and_then(|s| s.1));
                    self.last_sent = Some((p, keep));
                }
            }
            for (m, pos) in self.pending_chats.drain(..) {
                if let Ok(e) = chat_to_cot(&m, pos) {
                    out.push(e.to_xml());
                }
            }
            if out.is_empty() && last_write.elapsed() >= PING_INTERVAL {
                out.push(ping(&self.config.uid).to_xml());
            }
            for xml in out {
                if let Err(e) = stream
                    .write_all(xml.as_bytes())
                    .and_then(|_| stream.flush())
                {
                    return Outcome::Lost("NET_IO".into(), e.to_string());
                }
                last_write = Instant::now();
            }

            // 2. 讀取。
            match stream.read(&mut chunk) {
                Ok(0) => return Outcome::Lost("NET_CLOSED".into(), "伺服器關閉連線".into()),
                Ok(n) => {
                    for xml in framer.push(&chunk[..n]) {
                        self.handle(&xml);
                    }
                }
                Err(e)
                    if matches!(
                        e.kind(),
                        std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut
                    ) => {}
                Err(e) => return Outcome::Lost("NET_IO".into(), e.to_string()),
            }
        }
    }

    fn handle(&mut self, xml: &str) {
        let Ok(e) = CotEvent::from_xml(xml) else {
            return;
        };
        for ev in interpret(&e, &self.config.uid) {
            self.emit(ev);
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
    if t == "t-x-d-d" {
        return detail_attr(&e.detail_xml, b"link", b"uid")
            .map(|u| vec![ClientEvent::UnitRemoved(u)])
            .unwrap_or_default();
    }
    if t.starts_with("a-") && e.uid != own_uid {
        let kind = if detail_attr(&e.detail_xml, b"contact", b"endpoint").is_some() {
            UnitKind::Contact
        } else {
            UnitKind::Marker
        };
        return vec![ClientEvent::Unit(UnitUpdate {
            report: cot_to_position(e),
            kind,
            cot_type: e.cot_type.clone(),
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
    const DELETE: &str = r#"<event version="2.0" uid="M-1-DEL" type="t-x-d-d" how="h-g-i-g-o" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="0" lon="0" hae="0" ce="0" le="0"/><detail><link uid="M-1" relation="none" type="none"/><__forcedelete/></detail></event>"#;
    const VERSION: &str = r#"<event version="2.0" uid="takp" type="t-x-takp-v" how="m-g" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2099-01-01T00:00:00Z"><point lat="0" lon="0" hae="0" ce="0" le="0"/><detail><TakControl><TakProtocolSupport version="1"/><TakServerVersionInfo serverVersion="5.7-TEST" apiVersion="3"/></TakControl></detail></event>"#;

    fn parse(xml: &str) -> CotEvent {
        CotEvent::from_xml(xml).unwrap()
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
            [ClientEvent::Unit(u)] => assert_eq!(u.kind, UnitKind::Marker),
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

    fn me(now: i64) -> PositionReport {
        PositionReport {
            uid: "NEXTAK-TEST".into(),
            callsign: "ALPHA".into(),
            lat: 24.0,
            lon: 120.0,
            hae_m: None,
            accuracy_m: Some(5.0),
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
                endpoint: Endpoint {
                    host: "127.0.0.1".into(),
                    port,
                    tls: None,
                },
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
        client.send_position(me(now));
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
