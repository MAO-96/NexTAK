//! 以真正的 HTTP 與 WebSocket 驗證兩個介面，用戶端使用 App 的同一份連線程式。

use std::net::TcpListener;
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;
use std::time::{Duration, Instant};

use nextak_model::{ChatMessage, ChatTarget, PositionReport};
use nextak_room::client::{connect, RoomConnection, RoomError};
use nextak_room::wire::{ClientMsg, ServerMsg, To};
use nextak_room_server::hub::Hub;
use nextak_room_server::store::Store;
use nextak_room_server::{control, player};
use nextak_tak::client::{ClientConfig, ClientEvent, LinkTarget, TakClient};
use nextak_tak::room::{RoomStatus, RoomTicket};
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

/// App 端：與 TAK Server 共用的工作階段，改連房間。
struct AppSide {
    client: TakClient,
    events: Receiver<ClientEvent>,
}

impl AppSide {
    fn start(s: &Server, credential: &Value) -> Self {
        let (tx, events) = channel();
        let target = LinkTarget::Room(RoomTicket {
            url: s.public.clone(),
            credential: credential.as_str().unwrap().into(),
        });
        let config = ClientConfig {
            target,
            uid: String::new(),
        };
        let client = TakClient::start(config, move |e| {
            let _ = tx.send(e);
        });
        Self { client, events }
    }

    fn wait<R>(&self, mut f: impl FnMut(ClientEvent) -> Option<R>) -> R {
        let end = Instant::now() + T;
        loop {
            let left = end.saturating_duration_since(Instant::now());
            if let Some(r) = f(self.events.recv_timeout(left).expect("逾時")) {
                return r;
            }
        }
    }

    fn room(&self) -> RoomStatus {
        self.wait(|e| match e {
            ClientEvent::Room(r) => Some(r),
            _ => None,
        })
    }

    fn say(&self, uid: &str, text: &str) {
        self.client.send_chat(
            ChatMessage {
                message_id: text.into(),
                sender_uid: uid.into(),
                sender_callsign: "x".into(),
                target: ChatTarget::All,
                text: text.into(),
                timestamp_ms: 1_767_225_600_000,
            },
            None,
        );
    }

    fn chat(&self) -> ChatMessage {
        self.wait(|e| match e {
            ClientEvent::Chat(m) => Some(m),
            _ => None,
        })
    }
}

#[test]
fn app_session_works_in_a_room() {
    let s = start();
    let room = s.room();
    let (_, a) = s.admit(&room, "小明", "red");
    let (_, b) = s.admit(&room, "小華", "red");
    let (aa, bb) = (
        AppSide::start(&s, &a["credential"]),
        AppSide::start(&s, &b["credential"]),
    );
    let (ra, rb) = (aa.room(), bb.room());
    assert_eq!((ra.faction.as_deref(), ra.reset), (Some("紅"), true));

    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap()
        .as_millis() as i64;
    let p = PositionReport {
        uid: ra.uid.clone(),
        callsign: "自稱".into(),
        lat: 25.0,
        lon: 121.0,
        hae_m: None,
        accuracy_m: None,
        timestamp_ms: now,
        stale_ms: now + 120_000,
    };
    aa.client.send_position(p, Default::default());
    let unit = bb.wait(|e| match e {
        ClientEvent::Unit(u) => Some(u),
        _ => None,
    });
    assert_eq!(unit.report.callsign, "小明");
    aa.say(&ra.uid, "紅方");
    assert_eq!(bb.chat().text, "紅方");

    // 換邊：uid 改變；以舊 uid 寫的訊息不會送進新陣營。
    let list = json!([
        {"member": a["member"]["id"], "faction": "blue"},
        {"member": b["member"]["id"], "faction": "blue"}]);
    s.post(&format!("/v1/rooms/{room}/assign"), TOKEN, list);
    let (na, nb) = (aa.room(), bb.room());
    assert_ne!(na.uid, ra.uid);
    assert_ne!(nb.uid, rb.uid);
    aa.say(&ra.uid, "給紅方的話");
    aa.say(&na.uid, "藍方");
    assert_eq!(bb.chat().text, "藍方");

    // 同一資格在別處連線：舊的停止，不再重試。
    let second = AppSide::start(&s, &a["credential"]);
    second.room();
    let code = aa.wait(|e| match e {
        ClientEvent::Disconnected {
            code,
            retry_in_ms: None,
            ..
        } => Some(code),
        _ => None,
    });
    assert_eq!(code, "REPLACED");
}
