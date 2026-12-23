//! 阻塞式房間連線。重連與佇列由上層負責。

use std::io::{ErrorKind, Read, Write};
use std::net::{TcpStream, ToSocketAddrs};
use std::sync::Arc;
use std::time::{Duration, Instant};

use rustls::pki_types::ServerName;
use rustls::{ClientConfig, ClientConnection, RootCertStore, StreamOwned};
use tungstenite::client::IntoClientRequest;
use tungstenite::http::header::AUTHORIZATION;
use tungstenite::http::{HeaderValue, StatusCode};
use tungstenite::protocol::WebSocketConfig;
use tungstenite::{HandshakeError, Message, WebSocket};

use crate::wire::{codes, ClientMsg, ServerMsg, AFTER_HEADER};

/// 用戶端可接受的單則上限；比伺服器上限寬，容納外層欄位。
const MAX_INCOMING_BYTES: usize = 256 * 1024;
/// 伺服器每 20 秒 ping 一次；超過這段時間完全沒有資料就視為斷線。
const IDLE_TIMEOUT: Duration = Duration::from_secs(70);

/// 連線錯誤。`code()` 為穩定代碼。
#[derive(Debug, thiserror::Error)]
pub enum RoomError {
    #[error("伺服器網址無效或未加密")]
    BadUrl,
    #[error("無法解析主機名稱：{0}")]
    Resolve(String),
    #[error("連線失敗：{0}")]
    Connect(String),
    #[error("連線逾時")]
    Timeout,
    #[error("TLS 交握失敗：{0}")]
    Tls(String),
    #[error("入場資格無效")]
    Unauthorized,
    #[error("房間已結束")]
    Ended,
    #[error("伺服器回應異常：{0}")]
    Protocol(String),
    #[error("連線中斷：{0}")]
    Io(String),
    #[error("連線已關閉")]
    Closed,
}

impl RoomError {
    pub fn code(&self) -> &'static str {
        match self {
            Self::BadUrl => "ROOM_BAD_URL",
            Self::Resolve(_) => "NET_RESOLVE",
            Self::Connect(_) => "NET_CONNECT",
            Self::Timeout => "NET_TIMEOUT",
            Self::Tls(_) => "TLS_HANDSHAKE",
            Self::Unauthorized => codes::UNAUTHORIZED,
            Self::Ended => codes::ROOM_ENDED,
            Self::Protocol(_) => "ROOM_PROTOCOL",
            Self::Io(_) => "NET_IO",
            Self::Closed => "NET_CLOSED",
        }
    }

    /// 重連也不會成功，應停止重試並告知使用者。
    pub fn is_final(&self) -> bool {
        matches!(self, Self::BadUrl | Self::Unauthorized | Self::Ended)
    }
}

trait Stream: Read + Write + Send {}
impl<T: Read + Write + Send> Stream for T {}

/// 與房間的一條連線。
pub struct RoomConnection {
    ws: WebSocket<Box<dyn Stream>>,
    last_rx: Instant,
}

/// 是否為本機位址。只有本機可以不加密。
fn is_loopback(host: &str) -> bool {
    matches!(host, "localhost" | "127.0.0.1" | "::1" | "[::1]")
}

/// 連線到 `base_url`（`https://host[:port]`；本機測試可用 `http://`）。
///
/// `after` 是先前收到的最後一筆紀錄序號（沒有為 0），伺服器只補送之後的。
/// `read_timeout` 是 [`RoomConnection::poll`] 每次最長等待時間。
pub fn connect(
    base_url: &str,
    credential: &str,
    after: u64,
    connect_timeout: Duration,
    read_timeout: Duration,
) -> Result<RoomConnection, RoomError> {
    let base = base_url.trim().trim_end_matches('/');
    let (tls, rest) = if let Some(r) = base.strip_prefix("https://") {
        (true, r)
    } else if let Some(r) = base.strip_prefix("http://") {
        (false, r)
    } else {
        return Err(RoomError::BadUrl);
    };
    let scheme = if tls { "wss" } else { "ws" };
    let mut request = format!("{scheme}://{rest}/v1/connect")
        .into_client_request()
        .map_err(|_| RoomError::BadUrl)?;
    let host = request.uri().host().ok_or(RoomError::BadUrl)?.to_string();
    if !tls && !is_loopback(&host) {
        return Err(RoomError::BadUrl);
    }
    let port = request
        .uri()
        .port_u16()
        .unwrap_or(if tls { 443 } else { 80 });
    let mut auth = HeaderValue::from_str(&format!("Bearer {credential}"))
        .map_err(|_| RoomError::Unauthorized)?;
    auth.set_sensitive(true);
    request.headers_mut().insert(AUTHORIZATION, auth);
    request.headers_mut().insert(AFTER_HEADER, after.into());

    let bare = host.trim_start_matches('[').trim_end_matches(']');
    let tcp = dial(bare, port, connect_timeout)?;
    // 交握期間用較長的逾時，完成後改為 read_timeout。
    tcp.set_read_timeout(Some(connect_timeout)).map_err(io)?;
    tcp.set_write_timeout(Some(connect_timeout)).map_err(io)?;
    tcp.set_nodelay(true).map_err(io)?;
    let control = tcp.try_clone().map_err(io)?;

    let stream: Box<dyn Stream> = if tls {
        Box::new(start_tls(bare, tcp)?)
    } else {
        Box::new(tcp)
    };
    let config = WebSocketConfig::default()
        .max_message_size(Some(MAX_INCOMING_BYTES))
        .max_frame_size(Some(MAX_INCOMING_BYTES));
    let (ws, _) = tungstenite::client::client_with_config(request, stream, Some(config)).map_err(
        |e| match e {
            HandshakeError::Interrupted(_) => RoomError::Timeout,
            HandshakeError::Failure(tungstenite::Error::Http(r)) => match r.status() {
                StatusCode::UNAUTHORIZED => RoomError::Unauthorized,
                StatusCode::GONE => RoomError::Ended,
                s => RoomError::Protocol(s.to_string()),
            },
            HandshakeError::Failure(e) => map_ws(e),
        },
    )?;
    control.set_read_timeout(Some(read_timeout)).map_err(io)?;
    Ok(RoomConnection {
        ws,
        last_rx: Instant::now(),
    })
}

fn dial(host: &str, port: u16, timeout: Duration) -> Result<TcpStream, RoomError> {
    let addrs = (host, port)
        .to_socket_addrs()
        .map_err(|e| RoomError::Resolve(e.to_string()))?;
    let mut last = RoomError::Resolve("沒有可用位址".into());
    for a in addrs {
        match TcpStream::connect_timeout(&a, timeout) {
            Ok(s) => return Ok(s),
            Err(e) if e.kind() == ErrorKind::TimedOut => last = RoomError::Timeout,
            Err(e) => last = RoomError::Connect(e.to_string()),
        }
    }
    Err(last)
}

fn start_tls(
    host: &str,
    mut tcp: TcpStream,
) -> Result<StreamOwned<ClientConnection, TcpStream>, RoomError> {
    let tls_err = |e: rustls::Error| RoomError::Tls(e.to_string());
    let roots = RootCertStore {
        roots: webpki_roots::TLS_SERVER_ROOTS.to_vec(),
    };
    // ring 供應器在 Android、iOS、Windows 都不需 cmake／NASM（與 nextak-net 相同）。
    #[allow(deprecated)]
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let config = ClientConfig::builder_with_provider(provider)
        .with_safe_default_protocol_versions()
        .map_err(tls_err)?
        .with_root_certificates(roots)
        .with_no_client_auth();
    let name = ServerName::try_from(host.to_string()).map_err(|_| RoomError::BadUrl)?;
    let mut conn = ClientConnection::new(Arc::new(config), name).map_err(tls_err)?;
    while conn.is_handshaking() {
        conn.complete_io(&mut tcp).map_err(|e| match e.kind() {
            ErrorKind::WouldBlock | ErrorKind::TimedOut => RoomError::Timeout,
            _ => RoomError::Tls(e.to_string()),
        })?;
    }
    Ok(StreamOwned::new(conn, tcp))
}

fn io(e: std::io::Error) -> RoomError {
    RoomError::Io(e.to_string())
}

fn map_ws(e: tungstenite::Error) -> RoomError {
    match e {
        tungstenite::Error::ConnectionClosed | tungstenite::Error::AlreadyClosed => {
            RoomError::Closed
        }
        tungstenite::Error::Io(e) => io(e),
        e => RoomError::Protocol(e.to_string()),
    }
}

impl RoomConnection {
    /// 送出一則訊息。
    pub fn send(&mut self, msg: &ClientMsg) -> Result<(), RoomError> {
        let json = serde_json::to_string(msg).map_err(|e| RoomError::Protocol(e.to_string()))?;
        self.ws.send(Message::text(json)).map_err(map_ws)
    }

    /// 等待下一則訊息；逾時沒有資料回傳 `Ok(None)`。看不懂的種類略過（向前相容）。
    pub fn poll(&mut self) -> Result<Option<ServerMsg>, RoomError> {
        match self.ws.read() {
            Ok(m) => {
                self.last_rx = Instant::now();
                match m {
                    Message::Text(t) => Ok(serde_json::from_str(t.as_str()).ok()),
                    Message::Close(_) => Err(RoomError::Closed),
                    // read() 已排入 pong，需要 flush 才會送出。
                    _ => self.ws.flush().map_err(map_ws).map(|_| None),
                }
            }
            Err(tungstenite::Error::Io(e))
                if matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut) =>
            {
                if self.last_rx.elapsed() > IDLE_TIMEOUT {
                    return Err(RoomError::Timeout);
                }
                Ok(None)
            }
            Err(e) => Err(map_ws(e)),
        }
    }

    /// 主動關閉；失敗時忽略，伺服器會自行逾時。
    pub fn close(mut self) {
        let _ = self.ws.close(None);
        let _ = self.ws.flush();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const T: Duration = Duration::from_secs(1);

    #[test]
    fn plaintext_is_refused_except_loopback() {
        for url in ["http://example.com", "ftp://x", "example.com", ""] {
            let e = connect(url, "c", 0, T, T).err().unwrap();
            assert_eq!(e.code(), "ROOM_BAD_URL", "{url}");
            assert!(e.is_final());
        }
    }

    #[test]
    fn connect_refused() {
        let port = std::net::TcpListener::bind("127.0.0.1:0")
            .unwrap()
            .local_addr()
            .unwrap()
            .port();
        let e = connect(&format!("http://127.0.0.1:{port}"), "c", 0, T, T)
            .err()
            .unwrap();
        assert_eq!(e.code(), "NET_CONNECT");
        assert!(!e.is_final());
    }
}
