//! 以真正的 HTTP 與 WebSocket 驗證兩個介面，用戶端使用 App 的同一份連線程式。

use std::net::TcpListener;
use std::sync::Arc;
use std::time::{Duration, Instant};

use nextak_room::client::{connect, RoomConnection, RoomError};
use nextak_room::wire::{ClientMsg, ServerMsg, To};
use nextak_room_server::hub::Hub;
use nextak_room_server::store::Store;
use nextak_room_server::{control, player};
use serde_json::{json, Value};

const TOKEN: &str = "test-only-admin-token-0123456789abcdef";
const T: Duration = Duration::from_secs(5);

struct Server {
    public: String,
    admin: String,
}

fn listener() -> (TcpListener, String) {
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    l.set_nonblocking(true).unwrap();
    let url = format!("http://{}", l.local_addr().unwrap());
    (l, url)
}

fn start() -> Server {
    let (pl, public) = listener();
    let (al, admin) = listener();
    std::thread::spawn(move || {
        let rt = tokio::runtime::Runtime::new().unwrap();
        rt.block_on(async {
            let hub = Arc::new(Hub::new(Store::in_memory().unwrap()).unwrap());
            let p = tokio::net::TcpListener::from_std(pl).unwrap();
            let a = tokio::net::TcpListener::from_std(al).unwrap();
            let _ = tokio::join!(
                axum::serve(p, player::router(hub.clone())),
                axum::serve(a, control::router(hub, TOKEN)),
            );
        });
    });
    Server { public, admin }
}

impl Server {
    fn post(&self, path: &str, token: &str, body: Value) -> (u16, Value) {
        let agent: ureq::Agent = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .proxy(None)
            .build()
            .into();
        let mut r = agent
            .post(format!("{}{path}", self.admin))
            .header("Authorization", format!("Bearer {token}"))
            .send_json(body)
            .unwrap();
        let status = r.status().as_u16();
        (status, r.body_mut().read_json().unwrap())
    }

    fn room(&self) -> String {
        let (s, v) = self.post(
            "/v1/rooms",
            TOKEN,
            json!({"name": "A", "capacity": 2, "factions": [
                {"id": "red", "name": "紅"}, {"id": "blue", "name": "藍"}]}),
        );
        assert_eq!(s, 201);
        v["id"].as_str().unwrap().to_string()
    }

    fn admit(&self, room: &str, name: &str, faction: &str) -> (u16, Value) {
        self.post(
            &format!("/v1/rooms/{room}/members"),
            TOKEN,
            json!({"name": name, "role": "player", "faction": faction}),
        )
    }

    fn join(&self, credential: &Value) -> Result<RoomConnection, RoomError> {
        connect(
            &self.public,
            credential.as_str().unwrap(),
            T,
            Duration::from_millis(50),
        )
    }
}

/// 收到符合條件的訊息為止。
fn until(c: &mut RoomConnection, f: impl Fn(&ServerMsg) -> bool) -> ServerMsg {
    let end = Instant::now() + T;
    while Instant::now() < end {
        if let Some(m) = c.poll().unwrap() {
            if f(&m) {
                return m;
            }
        }
    }
    panic!("逾時");
}

#[test]
fn admin_token_is_required() {
    let s = start();
    let (status, v) = s.post("/v1/rooms", "wrong", json!({}));
    assert_eq!((status, v["code"].as_str().unwrap()), (401, "UNAUTHORIZED"));
    let (status, v) = s.post("/v1/rooms", TOKEN, json!({"name": 1}));
    assert_eq!((status, v["code"].as_str().unwrap()), (400, "BAD_REQUEST"));
}

#[test]
fn players_join_talk_and_switch_sides() {
    let s = start();
    let room = s.room();
    let (_, a) = s.admit(&room, "a", "red");
    let (_, b) = s.admit(&room, "b", "blue");
    let (status, v) = s.admit(&room, "c", "red");
    assert_eq!((status, v["code"].as_str().unwrap()), (409, "ROOM_FULL"));

    let bad = s.join(&json!("nope")).err().unwrap();
    assert!(matches!(bad, RoomError::Unauthorized));

    let mut ca = s.join(&a["credential"]).unwrap();
    let mut cb = s.join(&b["credential"]).unwrap();
    until(&mut ca, |m| matches!(m, ServerMsg::Hello { .. }));
    until(&mut cb, |m| matches!(m, ServerMsg::Hello { .. }));

    let send = |epoch, data: &str| ClientMsg::Send {
        epoch,
        to: To::Faction { id: None },
        key: None,
        ttl_s: 0,
        data: data.into(),
    };
    ca.send(&send(1, "紅方秘密")).unwrap();
    let (status, _) = s.post(
        &format!("/v1/rooms/{room}/assign"),
        TOKEN,
        json!([{"member": a["member"]["id"], "faction": "blue"}]),
    );
    assert_eq!(status, 200);
    until(&mut ca, |m| {
        matches!(m, ServerMsg::Faction { epoch: 2, .. })
    });
    ca.send(&send(2, "藍方你好")).unwrap();
    let got = until(&mut cb, |m| matches!(m, ServerMsg::Msg { .. }));
    let ServerMsg::Msg { from, data, .. } = got else {
        unreachable!()
    };
    assert_eq!(from, a["member"]["id"].as_str().unwrap());
    assert_eq!(data, "藍方你好");
}

#[test]
fn oversized_frame_closes_connection() {
    let s = start();
    let room = s.room();
    let (_, a) = s.admit(&room, "a", "red");
    let mut c = s.join(&a["credential"]).unwrap();
    let _ = c.send(&ClientMsg::Send {
        epoch: 1,
        to: To::Organizers,
        key: None,
        ttl_s: 0,
        data: "x".repeat(200_000),
    });
    let end = Instant::now() + T;
    while c.poll().is_ok() {
        assert!(Instant::now() < end, "應該要斷線");
    }
}
