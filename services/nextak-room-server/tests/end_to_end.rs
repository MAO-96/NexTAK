//! 以真正的 HTTP 與 WebSocket 驗證兩個介面，用戶端使用 App 的同一份連線程式。

use std::net::TcpListener;
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;
use std::time::{Duration, Instant};

use nextak_model::{ChatMessage, ChatTarget, PositionReport};
use nextak_room::client::{connect, RoomConnection, RoomError};
use nextak_room::seal::{open_blob, seal_blob, SessionKey};
use nextak_room::wire::{ClientMsg, ServerMsg, To};
use nextak_room_server::hub::{Hub, Limits};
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
            let blobs = tempfile::tempdir().unwrap();
            let limits = Limits {
                max_sessions: 10,
                session_capacity: 40,
                blob_dir: Some(blobs.path().into()),
                blob_bytes: 1024,
                room_blob_bytes: 10_000,
                total_blob_bytes: 10_000,
            };
            let hub = Arc::new(Hub::with_limits(Store::in_memory().unwrap(), limits).unwrap());
            let p = tokio::net::TcpListener::from_std(pl).unwrap();
            let a = tokio::net::TcpListener::from_std(al).unwrap();
            let _ = tokio::join!(
                axum::serve(p, player::router(hub.clone(), false)),
                axum::serve(a, control::router(hub, TOKEN)),
            );
        });
    });
    Server { public, admin }
}

fn raw(method: &str, url: &str, token: &str, kind: &str, body: Vec<u8>) -> (u16, Vec<u8>) {
    let agent: ureq::Agent = ureq::Agent::config_builder()
        .http_status_as_error(false)
        .allow_non_standard_methods(true)
        .proxy(None)
        .build()
        .into();
    let request = ureq::http::Request::builder()
        .method(method)
        .uri(url)
        .header("Authorization", format!("Bearer {token}"))
        .header("Content-Type", kind)
        .body(body)
        .unwrap();
    let mut r = agent.run(request).unwrap();
    let status = r.status().as_u16();
    (status, r.body_mut().read_to_vec().unwrap())
}

/// 沒有內容的回應回傳 `null`。
fn call(method: &str, url: &str, token: &str, body: Value) -> (u16, Value) {
    let (status, out) = raw(
        method,
        url,
        token,
        "application/json",
        body.to_string().into(),
    );
    (status, serde_json::from_slice(&out).unwrap_or(Value::Null))
}

impl Server {
    fn post(&self, path: &str, token: &str, body: Value) -> (u16, Value) {
        call("POST", &format!("{}{path}", self.admin), token, body)
    }

    fn public(&self, method: &str, path: &str, token: &Value, body: Value) -> (u16, Value) {
        let url = format!("{}{path}", self.public);
        call(method, &url, token.as_str().unwrap_or(""), body)
    }

    fn set_active(&self, room: &str) {
        let url = format!("{}/v1/rooms/{room}", self.admin);
        let (status, _) = call("PATCH", &url, TOKEN, json!({"state": "active"}));
        assert_eq!(status, 200);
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
            0,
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
        log: false,
        ack: None,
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
        log: false,
        ack: None,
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
    fn start(s: &Server, credential: &Value, key: Option<&SessionKey>) -> Self {
        let (tx, events) = channel();
        let target = LinkTarget::Room(RoomTicket::new(
            s.public.clone(),
            credential.as_str().unwrap().into(),
            key.cloned(),
        ));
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
                ext: None,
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
    s.set_active(&room);
    let (_, a) = s.admit(&room, "小明", "red");
    let (_, b) = s.admit(&room, "小華", "red");
    let (aa, bb) = (
        AppSide::start(&s, &a["credential"], None),
        AppSide::start(&s, &b["credential"], None),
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
        battery: None,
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
    let second = AppSide::start(&s, &a["credential"], None);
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

#[test]
fn self_serve_session_end_to_end() {
    let s = start();
    let key = SessionKey::generate();
    let (host_device, guest_device) = ("h".repeat(43), "g".repeat(43));
    let none = Value::Null;
    let (status, host) = s.public(
        "POST",
        "/v1/play/sessions",
        &none,
        json!({"name": key.seal_name("週末場"), "callsign": key.seal_name("小明"),
               "device": host_device}),
    );
    assert_eq!(status, 201, "{host}");
    let (status, guest) = s.public(
        "POST",
        "/v1/play/join",
        &none,
        json!({"invite": host["invite"], "callsign": key.seal_name("小華"),
               "device": guest_device}),
    );
    assert_eq!(status, 201, "{guest}");

    let a = AppSide::start(&s, &host["credential"], Some(&key));
    let ra = a.room();
    assert_eq!((ra.name.as_str(), ra.callsign.as_str()), ("週末場", "小明"));
    assert!(ra.host && ra.session && ra.state == "standby");

    // 對方還沒連線時送出：連上後補收，自己收到「已送出」。
    a.say(&ra.uid, "有人在嗎");
    a.wait(|e| matches!(e, ClientEvent::ChatSent { ok: true, .. }).then_some(()));
    let b = AppSide::start(&s, &guest["credential"], Some(&key));
    let got = b.chat();
    assert_eq!(
        (got.text.as_str(), got.sender_callsign.as_str()),
        ("有人在嗎", "小明")
    );
    let list = a.wait(|e| match e {
        ClientEvent::RoomMembers(l) if l.iter().any(|m| m.online) => Some(l),
        _ => None,
    });
    assert_eq!(list[0].name, "小華");

    // 開場者開始場次；其他人不行。
    let active = json!({"state": "active"});
    let (status, _) = s.public(
        "PATCH",
        "/v1/play/session",
        &guest["credential"],
        active.clone(),
    );
    assert_eq!(status, 403);
    let (status, _) = s.public("PATCH", "/v1/play/session", &host["credential"], active);
    assert_eq!(status, 200);
    b.wait(|e| matches!(e, ClientEvent::Room(r) if r.state == "active").then_some(()));

    // 附件：內容加密，成員可下載，外人與過大的檔案被拒。
    let (blob_key, sealed) = seal_blob(b"photo");
    let bytes = "application/octet-stream";
    let url = format!("{}/v1/play/blobs", s.public);
    let host_token = host["credential"].as_str().unwrap();
    let guest_token = guest["credential"].as_str().unwrap();
    let (status, out) = raw("POST", &url, host_token, bytes, sealed);
    assert_eq!(status, 201);
    let id: Value = serde_json::from_slice(&out).unwrap();
    let one = format!("{url}/{}", id["id"].as_str().unwrap());
    let (status, got) = raw("GET", &one, guest_token, bytes, Vec::new());
    assert_eq!(status, 200);
    assert_eq!(open_blob(&blob_key, &got).unwrap(), b"photo");
    assert_eq!(raw("GET", &one, "nope", bytes, Vec::new()).0, 401);
    assert_eq!(raw("POST", &url, host_token, bytes, vec![0; 2000]).0, 413);
    assert_eq!(raw("POST", &url, "nope", bytes, vec![0; 10]).0, 401);

    // 沒有金鑰或金鑰不對的人連上也讀不到，直接停止。
    for bad in [None, Some(SessionKey::generate())] {
        let x = AppSide::start(&s, &guest["credential"], bad.as_ref());
        let code = x.wait(|e| match e {
            ClientEvent::Disconnected {
                code,
                retry_in_ms: None,
                ..
            } => Some(code),
            _ => None,
        });
        assert_eq!(code, "ROOM_KEY_INVALID");
    }

    // 邀請頁不含任何場次資料，並禁止載入外部內容。
    let (status, page) = raw("GET", &format!("{}/s", s.public), "", "", Vec::new());
    assert_eq!(status, 200);
    assert!(String::from_utf8(page).unwrap().contains("/s.js"));
}

#[test]
fn opening_sessions_is_rate_limited_per_source() {
    let s = start();
    let open = || {
        let body = json!({"name": "a", "callsign": "b", "device": "short"});
        s.public("POST", "/v1/play/sessions", &Value::Null, body).0
    };
    let got: Vec<u16> = (0..11).map(|_| open()).collect();
    assert!(got[..10].iter().all(|c| *c == 400), "{got:?}");
    assert_eq!(got[10], 429);
}
