//! 玩家介面：以入場資格升級為 WebSocket，之後收送 [`nextak_room::wire`]。
//! 自助場次與附件的端點在 [`crate::sessions`]。

use std::sync::Arc;
use std::time::Duration;

use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::extract::State;
use axum::http::{header, HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::routing::get;
use axum::{Json, Router};
use futures_util::{SinkExt, StreamExt};
use nextak_room::wire::{codes, ClientMsg, ServerMsg, AFTER_HEADER, MAX_FRAME_BYTES};
use tokio::time::{interval, timeout, MissedTickBehavior};

use crate::hub::{Hub, Session};
use crate::Error;

const PING_EVERY: Duration = Duration::from_secs(20);
/// 這段時間沒收到任何資料（含 pong）就中斷。
const IDLE: Duration = Duration::from_secs(60);
/// 單則寫入時限，避免停住的連線占用資源。
const WRITE: Duration = Duration::from_secs(15);

/// `trust_proxy`：在反向代理後面時，以代理加上的 `X-Forwarded-For` 辨識來源。
pub fn router(hub: Arc<Hub>, trust_proxy: bool) -> Router {
    Router::new()
        .route("/v1/connect", get(connect))
        .route("/healthz", get(|| async { "ok" }))
        .with_state(hub.clone())
        .merge(crate::sessions::router(hub, trust_proxy))
}

/// 取出 `Authorization: Bearer` 的內容。
pub(crate) fn bearer(headers: &HeaderMap) -> Option<&str> {
    headers
        .get(header::AUTHORIZATION)?
        .to_str()
        .ok()?
        .strip_prefix("Bearer ")
}

pub(crate) fn refuse(e: &Error) -> Response {
    let status = match e.code() {
        codes::UNAUTHORIZED => StatusCode::UNAUTHORIZED,
        codes::BAD_REQUEST | codes::FACTION_UNKNOWN => StatusCode::BAD_REQUEST,
        codes::ROOM_NOT_FOUND
        | codes::MEMBER_NOT_FOUND
        | codes::CODE_INVALID
        | codes::BLOB_NOT_FOUND
        | codes::REQUEST_NOT_FOUND => StatusCode::NOT_FOUND,
        codes::NOT_ALLOWED | codes::REMOVED | codes::SESSIONS_OFF => StatusCode::FORBIDDEN,
        codes::TOO_LARGE => StatusCode::PAYLOAD_TOO_LARGE,
        codes::RATE_LIMITED => StatusCode::TOO_MANY_REQUESTS,
        codes::SERVER_BUSY => StatusCode::SERVICE_UNAVAILABLE,
        codes::ROOM_FULL => StatusCode::CONFLICT,
        codes::ROOM_ENDED => StatusCode::GONE,
        _ => {
            eprintln!("內部錯誤：{e}");
            StatusCode::INTERNAL_SERVER_ERROR
        }
    };
    (status, Json(serde_json::json!({ "code": e.code() }))).into_response()
}

async fn connect(
    State(hub): State<Arc<Hub>>,
    headers: HeaderMap,
    up: WebSocketUpgrade,
) -> Response {
    let Some(credential) = bearer(&headers) else {
        return refuse(&Error::Refused(codes::UNAUTHORIZED));
    };
    // 先驗證再升級，手機才能從 HTTP 狀態碼分辨「資格失效」與「網路問題」。
    let after = headers
        .get(AFTER_HEADER)
        .and_then(|v| v.to_str().ok()?.parse().ok())
        .unwrap_or(0);
    let session = match hub.connect(credential, after) {
        Ok(s) => Guard { hub, session: s },
        Err(e) => return refuse(&e),
    };
    up.max_message_size(MAX_FRAME_BYTES)
        .max_frame_size(MAX_FRAME_BYTES)
        .on_upgrade(move |ws| run(ws, session))
}

/// 不論升級失敗、逾時或正常結束，都會標記離線。
struct Guard {
    hub: Arc<Hub>,
    session: Session,
}

impl Drop for Guard {
    fn drop(&mut self) {
        self.hub.disconnect(&self.session);
    }
}

async fn run(ws: WebSocket, guard: Guard) {
    let (mut tx, mut rx) = ws.split();
    let outbox = guard.session.outbox.clone();

    let write = async {
        let mut ping = interval(PING_EVERY);
        ping.set_missed_tick_behavior(MissedTickBehavior::Delay);
        loop {
            let msg = tokio::select! {
                m = outbox.next() => match m {
                    Some(json) => Message::text(json),
                    None => break,
                },
                _ = ping.tick() => Message::Ping(Default::default()),
            };
            if !matches!(timeout(WRITE, tx.send(msg)).await, Ok(Ok(()))) {
                return;
            }
        }
        let _ = timeout(WRITE, tx.close()).await;
    };

    let read = async {
        while let Ok(Some(Ok(msg))) = timeout(IDLE, rx.next()).await {
            let mut ack = None;
            let result = match msg {
                Message::Text(t) => match serde_json::from_str::<ClientMsg>(&t) {
                    Ok(m) => {
                        let ClientMsg::Send { ack: id, .. } = &m;
                        ack = id.clone();
                        guard.hub.handle(&guard.session, m)
                    }
                    Err(_) => Err(Error::Refused(codes::BAD_REQUEST)),
                },
                Message::Binary(_) => Err(Error::Refused(codes::BAD_REQUEST)),
                Message::Close(_) => break,
                _ => Ok(()),
            };
            if let Err(e) = result {
                outbox.push(&ServerMsg::Error {
                    code: e.code().into(),
                    ack,
                });
            }
        }
    };

    tokio::select! {
        _ = write => {}
        _ = read => {}
    }
}
