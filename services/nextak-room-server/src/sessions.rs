//! 自助場次、附件與邀請頁的 HTTP 端點（docs/ROOM-SERVER.md §8、§9）。
//!
//! 全部放在 `/v1/play/` 底下，和其他服務共用網域時可用單一規則轉送。

use std::net::{IpAddr, Ipv4Addr, SocketAddr};
use std::sync::Arc;
use std::time::Duration;

use axum::body::{to_bytes, Body as RawBody};
use axum::extract::{ConnectInfo, DefaultBodyLimit, Path, Request, State};
use axum::http::{header, HeaderMap, StatusCode};
use axum::middleware::{self, Next};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::Router;
use nextak_room::wire::codes;
use serde::Deserialize;
use serde_json::json;

use crate::control::{body, done, reply, Body};
use crate::hub::{BlobPlace, Hub, JoinSession, NewSession, SessionPatch};
use crate::limit::Limiter;
use crate::player::{bearer, refuse};
use crate::Error;

const OPEN_WINDOW: Duration = Duration::from_secs(60 * 60);
const MAX_OPENS: u32 = 10;
const CALL_WINDOW: Duration = Duration::from_secs(60);
/// 同一場地的人可能共用一個對外位址，所以比單人需要的寬鬆。
const MAX_CALLS: u32 = 300;

pub fn router(hub: Arc<Hub>, trust_proxy: bool) -> Router {
    let limited = |max, window| {
        let limiter = Arc::new(Limiter::new(max, window));
        middleware::from_fn(move |req: Request, next: Next| {
            let ok = limiter.take(source(&req, trust_proxy));
            async move {
                if ok {
                    next.run(req).await
                } else {
                    refuse(&Error::Refused(codes::RATE_LIMITED))
                }
            }
        })
    };
    let open = Router::new()
        .route("/v1/play/sessions", post(open))
        .layer(limited(MAX_OPENS, OPEN_WINDOW));
    Router::new()
        .route("/v1/play/join", post(join))
        .route("/v1/play/requests/{room}", post(request).get(poll))
        .route("/v1/play/session", axum::routing::patch(update))
        .route("/v1/play/session/invite", post(rotate))
        .route("/v1/play/session/leave", post(leave))
        .route("/v1/play/session/host", post(hand_over))
        .route("/v1/play/session/listing", post(listing))
        .route("/v1/play/session/members/{member}", delete(kick))
        .route("/v1/play/session/requests/{request}", post(answer))
        .merge(open)
        .layer(DefaultBodyLimit::max(16 * 1024))
        .route("/v1/play/blobs", post(upload))
        .route("/v1/play/blobs/{id}", get(download))
        .layer(limited(MAX_CALLS, CALL_WINDOW))
        .route("/s", get(landing))
        .route("/s.js", get(landing_js))
        .with_state(hub)
}

fn source(req: &Request, trust_proxy: bool) -> IpAddr {
    if trust_proxy {
        // 最後一段由自己的代理加上，前面的可由對方偽造。
        let forwarded = req
            .headers()
            .get_all("x-forwarded-for")
            .iter()
            .next_back()
            .and_then(|v| v.to_str().ok()?.rsplit(',').next()?.trim().parse().ok());
        if let Some(ip) = forwarded {
            return ip;
        }
    }
    req.extensions()
        .get::<ConnectInfo<SocketAddr>>()
        .map_or(IpAddr::V4(Ipv4Addr::UNSPECIFIED), |c| c.0.ip())
}

fn who(headers: &HeaderMap) -> Result<&str, Error> {
    bearer(headers).ok_or(Error::Refused(codes::UNAUTHORIZED))
}

type Shared = State<Arc<Hub>>;

async fn open(State(h): Shared, b: Body<NewSession>) -> Response {
    reply(StatusCode::CREATED, body(b).and_then(|n| h.open_session(n)))
}

async fn join(State(h): Shared, b: Body<JoinSession>) -> Response {
    reply(StatusCode::CREATED, body(b).and_then(|j| h.join_session(j)))
}

async fn update(State(h): Shared, headers: HeaderMap, b: Body<SessionPatch>) -> Response {
    let r = who(&headers).and_then(|c| h.patch_session(c, body(b)?));
    reply(StatusCode::OK, r)
}

fn invite(r: Result<String, Error>) -> Response {
    reply(StatusCode::OK, r.map(|i| json!({ "invite": i })))
}

async fn rotate(State(h): Shared, headers: HeaderMap) -> Response {
    invite(who(&headers).and_then(|c| h.rotate_invite(c)))
}

async fn kick(State(h): Shared, headers: HeaderMap, Path(member): Path<String>) -> Response {
    invite(who(&headers).and_then(|c| h.kick(c, &member)))
}

async fn leave(State(h): Shared, headers: HeaderMap) -> Response {
    done(who(&headers).and_then(|c| h.leave_session(c)))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct HandOver {
    member: String,
}

async fn hand_over(State(h): Shared, headers: HeaderMap, b: Body<HandOver>) -> Response {
    done(who(&headers).and_then(|c| h.hand_over(c, &body(b)?.member)))
}

async fn listing(State(h): Shared, headers: HeaderMap) -> Response {
    let r = who(&headers).and_then(|c| h.listing_code(c));
    reply(StatusCode::OK, r.map(|c| json!({ "code": c })))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct NewRequest {
    name: String,
    public_key: String,
}

async fn request(State(h): Shared, Path(room): Path<String>, b: Body<NewRequest>) -> Response {
    let r = body(b).and_then(|n| h.request_join(&room, &n.name, &n.public_key));
    reply(StatusCode::CREATED, r)
}

/// 申請者以申請時拿到的權杖查詢。
async fn poll(State(h): Shared, headers: HeaderMap, Path(room): Path<String>) -> Response {
    let r = who(&headers).and_then(|t| h.poll_request(&room, t));
    reply(StatusCode::OK, r.map(|s| json!({ "sealed": s })))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Answer {
    /// 省略或 `null` 為拒絕。
    sealed: Option<String>,
}

async fn answer(
    State(h): Shared,
    headers: HeaderMap,
    Path(request): Path<String>,
    b: Body<Answer>,
) -> Response {
    done(who(&headers).and_then(|c| h.answer_request(c, &request, body(b)?.sealed)))
}

async fn upload(State(h): Shared, headers: HeaderMap, data: RawBody) -> Response {
    let place = async {
        let credential = who(&headers)?;
        if !h.known(credential) {
            return Err(Error::Refused(codes::UNAUTHORIZED));
        }
        let data = to_bytes(data, h.blob_limit())
            .await
            .map_err(|_| Error::Refused(codes::TOO_LARGE))?;
        let place = h.reserve_blob(credential, data.len() as u64)?;
        let target = place.clone();
        let written = tokio::task::spawn_blocking(move || {
            std::fs::create_dir_all(&target.dir)?;
            std::fs::write(target.path(), &data)
        })
        .await;
        if !matches!(written, Ok(Ok(()))) {
            h.forget_blob(&place.id);
            return Err(Error::Store("附件寫入失敗".into()));
        }
        // 寫入期間房間可能剛好被刪除，不可留下沒有主人的檔案。
        if h.blob(credential, &place.id).is_err() {
            let _ = std::fs::remove_file(place.path());
            let _ = std::fs::remove_dir(&place.dir);
            return Err(Error::Refused(codes::ROOM_ENDED));
        }
        Ok(place)
    };
    reply(
        StatusCode::CREATED,
        place.await.map(|p: BlobPlace| json!({ "id": p.id })),
    )
}

async fn download(State(h): Shared, headers: HeaderMap, Path(id): Path<String>) -> Response {
    let place = match who(&headers).and_then(|c| h.blob(c, &id)) {
        Ok(p) => p,
        Err(e) => return refuse(&e),
    };
    match tokio::task::spawn_blocking(move || std::fs::read(place.path())).await {
        Ok(Ok(data)) => {
            ([(header::CONTENT_TYPE, "application/octet-stream")], data).into_response()
        }
        _ => refuse(&Error::Refused(codes::BLOB_NOT_FOUND)),
    }
}

const CSP: &str = "default-src 'none'; script-src 'self'; style-src 'unsafe-inline'; \
                   base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

/// 邀請頁。邀請與金鑰在網址 `#` 之後，瀏覽器不會送到伺服器，由頁面交給 App。
async fn landing() -> Response {
    (
        [
            (header::CONTENT_TYPE, "text/html; charset=utf-8"),
            (header::CONTENT_SECURITY_POLICY, CSP),
            (header::REFERRER_POLICY, "no-referrer"),
        ],
        include_str!("landing.html"),
    )
        .into_response()
}

async fn landing_js() -> Response {
    (
        [(header::CONTENT_TYPE, "text/javascript; charset=utf-8")],
        include_str!("landing.js"),
    )
        .into_response()
}
