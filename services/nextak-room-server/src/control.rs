//! 管理介面。以固定權杖驗證，應只綁定本機或內部網路。

use std::sync::Arc;

use axum::extract::rejection::JsonRejection;
use axum::extract::{DefaultBodyLimit, Path, Request, State};
use axum::http::StatusCode;
use axum::middleware::{self, Next};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::{Json, Router};
use nextak_room::wire::codes;
use serde::{Deserialize, Serialize};

use crate::hub::{Assignment, Hub, NewMember, NewRoom, RoomPatch};
use crate::player::{bearer, refuse};
use crate::{token, Error};

/// 管理權杖的最短長度。
pub const MIN_TOKEN_CHARS: usize = 32;

pub fn router(hub: Arc<Hub>, admin_token: &str) -> Router {
    let expected = token::hash(admin_token);
    Router::new()
        .route("/v1/rooms", get(list_rooms).post(create_room))
        .route(
            "/v1/rooms/{room}",
            get(get_room).patch(update_room).delete(delete_room),
        )
        .route("/v1/rooms/{room}/members", get(list_members).post(admit))
        .route("/v1/rooms/{room}/members/{member}", delete(remove_member))
        .route("/v1/rooms/{room}/assign", post(assign))
        .route("/v1/rooms/{room}/listing", delete(unpublish))
        .route("/v1/publish", post(publish))
        .layer(DefaultBodyLimit::max(256 * 1024))
        .layer(middleware::from_fn(move |req: Request, next: Next| {
            let ok = bearer(req.headers()).is_some_and(|t| token::same(&token::hash(t), &expected));
            async move {
                if ok {
                    next.run(req).await
                } else {
                    refuse(&Error::Refused(codes::UNAUTHORIZED))
                }
            }
        }))
        .with_state(hub)
}

pub(crate) type Body<T> = Result<Json<T>, JsonRejection>;

pub(crate) fn body<T>(b: Body<T>) -> Result<T, Error> {
    b.map(|Json(v)| v)
        .map_err(|_| Error::Refused(codes::BAD_REQUEST))
}

pub(crate) fn reply<T: Serialize>(status: StatusCode, r: Result<T, Error>) -> Response {
    match r {
        Ok(v) => (status, Json(v)).into_response(),
        Err(e) => refuse(&e),
    }
}

pub(crate) fn done(r: Result<(), Error>) -> Response {
    match r {
        Ok(()) => StatusCode::NO_CONTENT.into_response(),
        Err(e) => refuse(&e),
    }
}

async fn list_rooms(State(h): State<Arc<Hub>>) -> Response {
    reply(StatusCode::OK, Ok(h.rooms()))
}

async fn create_room(State(h): State<Arc<Hub>>, b: Body<NewRoom>) -> Response {
    reply(StatusCode::CREATED, body(b).and_then(|n| h.create_room(n)))
}

async fn get_room(State(h): State<Arc<Hub>>, Path(room): Path<String>) -> Response {
    reply(StatusCode::OK, h.room(&room))
}

async fn update_room(
    State(h): State<Arc<Hub>>,
    Path(room): Path<String>,
    b: Body<RoomPatch>,
) -> Response {
    reply(
        StatusCode::OK,
        body(b).and_then(|p| h.update_room(&room, p)),
    )
}

async fn delete_room(State(h): State<Arc<Hub>>, Path(room): Path<String>) -> Response {
    done(h.delete_room(&room))
}

async fn list_members(State(h): State<Arc<Hub>>, Path(room): Path<String>) -> Response {
    reply(StatusCode::OK, h.members(&room))
}

async fn admit(
    State(h): State<Arc<Hub>>,
    Path(room): Path<String>,
    b: Body<NewMember>,
) -> Response {
    reply(StatusCode::CREATED, body(b).and_then(|n| h.admit(&room, n)))
}

async fn remove_member(
    State(h): State<Arc<Hub>>,
    Path((room, member)): Path<(String, String)>,
) -> Response {
    done(h.remove_member(&room, &member))
}

async fn assign(
    State(h): State<Arc<Hub>>,
    Path(room): Path<String>,
    b: Body<Vec<Assignment>>,
) -> Response {
    reply(StatusCode::OK, body(b).and_then(|l| h.assign(&room, &l)))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Publish {
    code: String,
    title: String,
}

/// 以開場者取得的一次性代碼把自助場次公開。
async fn publish(State(h): State<Arc<Hub>>, b: Body<Publish>) -> Response {
    reply(
        StatusCode::OK,
        body(b).and_then(|p| h.publish(&p.code, &p.title)),
    )
}

async fn unpublish(State(h): State<Arc<Hub>>, Path(room): Path<String>) -> Response {
    done(h.unpublish(&room))
}
