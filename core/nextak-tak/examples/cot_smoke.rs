//! TAK 測試床冒煙測試工具（僅供開發，非產品程式碼）。
//!
//! 連到 TAK 相容伺服器，每隔數秒送出一筆位置 CoT，並印出收到的事件（解碼後的 uid、
//! 呼號、座標）。用來確認「NexTAK 送出的 CoT 能被 ATAK 看到」與「ATAK 送出的 CoT 能被
//! NexTAK 解碼」。
//!
//! 用法：
//!   cot_smoke <host:port> [呼號] [緯度] [經度] [TLS 選項]
//!
//! TLS 選項（不加則用明文 TCP，例如 8087）：
//!   --cert <檔案.p12>        用戶端憑證（TAK 資料包裡的使用者 .p12），出現即啟用 TLS
//!   --ca <檔案.p12|.pem>     伺服器 CA（資料包裡的 truststore .p12，或 PEM）
//!   --server-name <名稱>     憑證驗證用的伺服器名稱（預設取 host）
//!   --no-verify-hostname     仍驗證 CA 簽章鏈，但不比對伺服器名稱（伺服器憑證未含 IP 時使用）
//!
//! 互通測試選項：
//!   --raw                    印出收到事件的原始 XML（他人位置 `a-f-*` 除外，避免印出真實位置）
//!   --chat <文字>            連線後對「All Chat Rooms」送出一則 GeoChat（實驗性）
//!   --dm <uid> <呼號>        搭配 --chat：改成私訊給指定對象（uid 與呼號可由 --raw 收到的事件取得）
//!   --stale <秒>             自己位置的 stale 秒數（預設 60），用來測對方的過期處理
//!   --duration <秒>          執行指定秒數後自動結束
//!   --uid <值>               固定自己的 uid（預設每次啟動不同），讓 ATAK 的私訊視窗跨次測試沿用
//!   --listen-only            不送任何事件，只接收（第二個接收端用）
//!   --nextak-detail          在標記加上 `__nextak` 自訂 detail（需搭配 --marker），測伺服器是否原樣轉送
//!   --marker                 連線後在自己位置北方約 1 公里放一個標記，60 秒後移動、120 秒後送出刪除（實驗性）
//!
//! 密碼一律從環境變數讀取，避免留在命令列歷史：
//!   NEXTAK_CERT_PASS（用戶端 .p12）、NEXTAK_CA_PASS（truststore .p12，未設則用 NEXTAK_CERT_PASS）
//!
//! 例：
//!   cargo run -p nextak-tak --example cot_smoke -- 127.0.0.1:8087 NEXTAK-SMOKE 25.0 121.5
//!   NEXTAK_CERT_PASS=... cargo run -p nextak-tak --example cot_smoke -- \
//!       tak.example:8089 NEXTAK-SMOKE 25.0 121.5 --cert nextak-test.p12 --ca truststore.p12
//!
//! 注意：明文 TCP 只能在本機或隔離的測試網路使用。
//! 座標請用測試值，不要輸入真實位置（AGENTS.md §5）。

use std::io::{Read, Write};
use std::net::TcpStream;
use std::sync::Arc;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use nextak_model::PositionReport;
use nextak_tak::mapping::{cot_to_position, position_to_cot};
use nextak_tak::CotEvent;
use rustls::client::danger::{HandshakeSignatureValid, ServerCertVerified, ServerCertVerifier};
use rustls::client::WebPkiServerVerifier;
use rustls::pki_types::{CertificateDer, PrivateKeyDer, ServerName, UnixTime};
use rustls::{CertificateError, DigitallySignedStruct, RootCertStore, SignatureScheme};

type BoxError = Box<dyn std::error::Error>;

fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .expect("系統時間早於 1970")
        .as_millis() as i64
}

#[derive(Default)]
struct TlsOpts {
    cert: Option<String>,
    ca: Option<String>,
    server_name: Option<String>,
    no_verify_hostname: bool,
}

#[derive(Default)]
struct TestOpts {
    raw: bool,
    chat: Option<String>,
    marker: bool,
    dm: Option<(String, String)>,
    stale_s: i64,
    duration_s: Option<i64>,
    listen_only: bool,
    nextak_detail: bool,
}

/// 測試用 NexTAK 自訂 detail（巢狀結構，檢查伺服器是否完整保留）。
const NEXTAK_DETAIL: &str =
    "<__nextak v=\"1\"><indoor building=\"TEST-BLDG\" floor=\"2F\" level=\"2\"/><probe>保留測試 &amp; ok</probe></__nextak>";

trait Stream: Read + Write {}
impl<T: Read + Write> Stream for T {}

fn main() -> Result<(), BoxError> {
    let mut positional = Vec::new();
    let mut uid_override: Option<String> = None;
    let mut tls = TlsOpts::default();
    let mut test = TestOpts {
        stale_s: 60,
        ..TestOpts::default()
    };
    let mut args = std::env::args().skip(1);
    while let Some(a) = args.next() {
        match a.as_str() {
            "--cert" => tls.cert = Some(args.next().ok_or("--cert 需要檔名")?),
            "--ca" => tls.ca = Some(args.next().ok_or("--ca 需要檔名")?),
            "--server-name" => tls.server_name = Some(args.next().ok_or("--server-name 需要名稱")?),
            "--no-verify-hostname" => tls.no_verify_hostname = true,
            "--raw" => test.raw = true,
            "--chat" => test.chat = Some(args.next().ok_or("--chat 需要文字")?),
            "--marker" => test.marker = true,
            "--dm" => {
                let u = args.next().ok_or("--dm 需要 uid 與呼號")?;
                let c = args.next().ok_or("--dm 需要 uid 與呼號")?;
                test.dm = Some((u, c));
            }
            "--stale" => test.stale_s = args.next().ok_or("--stale 需要秒數")?.parse()?,
            "--duration" => {
                test.duration_s = Some(args.next().ok_or("--duration 需要秒數")?.parse()?)
            }
            "--listen-only" => test.listen_only = true,
            "--uid" => uid_override = Some(args.next().ok_or("--uid 需要值")?),
            "--nextak-detail" => test.nextak_detail = true,
            _ => positional.push(a),
        }
    }
    let mut pos = positional.into_iter();
    let addr = pos
        .next()
        .ok_or("用法：cot_smoke <host:port> [呼號] [緯度] [經度] [--cert x.p12 --ca y.p12]")?;
    let callsign = pos.next().unwrap_or_else(|| "NEXTAK-SMOKE".into());
    let lat: f64 = pos.next().map(|s| s.parse()).transpose()?.unwrap_or(25.0);
    let lon: f64 = pos.next().map(|s| s.parse()).transpose()?.unwrap_or(121.5);
    let mut uid = format!("NEXTAK-SMOKE-{}", std::process::id());
    if let Some(u) = uid_override.take() {
        uid = u;
    }

    let tcp = TcpStream::connect(&addr)?;
    tcp.set_read_timeout(Some(Duration::from_secs(5)))?;
    let mut stream: Box<dyn Stream> = if tls.cert.is_some() {
        let host = addr.rsplit_once(':').map(|(h, _)| h).unwrap_or(&addr);
        let host = host
            .trim_start_matches('[')
            .trim_end_matches(']')
            .to_string();
        Box::new(connect_tls(tcp, &host, &tls)?)
    } else {
        Box::new(tcp)
    };
    let mode = if tls.cert.is_some() {
        "TLS"
    } else {
        "明文 TCP"
    };
    println!("已連線 {addr}（{mode}），uid={uid}，呼號={callsign}；按 Ctrl+C 結束");

    let mut buf = String::new();
    let mut chunk = [0u8; 8192];
    let started = now_ms();
    let marker_uid = format!("{uid}-MARK");
    let mut marker_stage = 0u8;
    let mut chat_pending = test.chat.clone();
    loop {
        let now = now_ms();
        if let Some(d) = test.duration_s {
            if now - started >= d * 1000 {
                println!("已達 {d} 秒，結束");
                return Ok(());
            }
        }
        if test.listen_only {
            chat_pending = None;
        }
        if let Some(text) = chat_pending.take() {
            let to = test.dm.as_ref().map(|(u, c)| (u.as_str(), c.as_str()));
            let ev = test_events::chat(&uid, &callsign, lat, lon, &text, to, now);
            stream.write_all(ev.to_xml().as_bytes())?;
            println!("→ 已送出聊天「{text}」uid={}", ev.uid);
        }
        if test.marker && !test.listen_only {
            let elapsed = now - started;
            let (stage, ev) = match marker_stage {
                0 => (
                    1,
                    Some(test_events::marker(&marker_uid, lat + 0.01, lon, now)),
                ),
                1 if elapsed >= 60_000 => (
                    2,
                    Some(test_events::marker(
                        &marker_uid,
                        lat + 0.01,
                        lon + 0.01,
                        now,
                    )),
                ),
                2 if elapsed >= 120_000 => {
                    (3, Some(test_events::delete(&marker_uid, lat, lon, now)))
                }
                s => (s, None),
            };
            if let Some(mut ev) = ev {
                if test.nextak_detail && ev.cot_type == "a-n-G" {
                    ev.detail_xml.push_str(NEXTAK_DETAIL);
                }
                stream.write_all(ev.to_xml().as_bytes())?;
                println!(
                    "→ 已送出標記事件 [{}] {} @ {},{}",
                    ev.cot_type, ev.uid, ev.point.lat, ev.point.lon
                );
                marker_stage = stage;
            }
        }
        let report = PositionReport {
            uid: uid.clone(),
            callsign: callsign.clone(),
            lat,
            lon,
            hae_m: None,
            accuracy_m: Some(10.0),
            battery: None,
            timestamp_ms: now,
            stale_ms: now + test.stale_s * 1000,
        };
        if !test.listen_only {
            // 人員位置不帶樓層（ADR-011），`__nextak` 只加在標記上。
            let ev = position_to_cot(&report)?;
            stream.write_all(ev.to_xml().as_bytes())?;
            stream.flush()?;
            println!("→ 已送出位置 {lat},{lon}（stale {} 秒）", test.stale_s);
        }

        match stream.read(&mut chunk) {
            Ok(0) => return Err("伺服器關閉連線".into()),
            Ok(n) => buf.push_str(&String::from_utf8_lossy(&chunk[..n])),
            Err(e)
                if matches!(
                    e.kind(),
                    std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut
                ) => {}
            Err(e) => return Err(e.into()),
        }
        // 串流中的 CoT XML 事件直接相接，以 </event> 切分。
        while let Some(end) = buf.find("</event>") {
            let raw: String = buf.drain(..end + "</event>".len()).collect();
            let start = raw.find("<event").unwrap_or(0);
            match CotEvent::from_xml(&raw[start..]) {
                Ok(e) => {
                    let p = cot_to_position(&e);
                    println!(
                        "← {} [{}] {} @ {},{}",
                        p.callsign, e.cot_type, p.uid, p.lat, p.lon
                    );
                    if let Some(text) = test_events::element_text(&e.detail_xml, "remarks") {
                        println!("   remarks：{text}");
                    }
                    if e.detail_xml.contains("<__nextak") {
                        let kept = e.detail_xml.contains(NEXTAK_DETAIL);
                        println!("   __nextak：{}", if kept { "完整保留" } else { "有變動" });
                        if !kept {
                            println!("   detail：{}", e.detail_xml);
                        }
                    }
                    if test.raw && !e.cot_type.starts_with("a-f-") {
                        println!("   原始 XML：{}", &raw[start..]);
                    }
                }
                Err(err) => println!("← 無法解碼的事件：{err}"),
            }
        }
    }
}

fn read_file(path: &str) -> Result<Vec<u8>, BoxError> {
    std::fs::read(path).map_err(|e| format!("無法讀取 {path}：{e}").into())
}

/// 從 .p12 取出私鑰與憑證鏈（TAK 使用者憑證）。
fn load_client_identity(
    path: &str,
    password: &str,
) -> Result<(Vec<CertificateDer<'static>>, PrivateKeyDer<'static>), BoxError> {
    use p12_keystore::{KeyStore, Pkcs12ImportPolicy};
    let ks = KeyStore::from_pkcs12(&read_file(path)?, password, Pkcs12ImportPolicy::Relaxed)
        .map_err(|e| format!("無法解開 {path}（密碼錯誤或格式不支援）：{e}"))?;
    let (_, chain) = ks
        .private_key_chain()
        .ok_or_else(|| format!("{path} 內沒有私鑰"))?;
    let certs = chain
        .certs()
        .iter()
        .map(|c| CertificateDer::from(c.as_der().to_vec()))
        .collect::<Vec<_>>();
    if certs.is_empty() {
        return Err(format!("{path} 內沒有憑證").into());
    }
    let key = PrivateKeyDer::try_from(chain.key().as_der().to_vec())
        .map_err(|e| format!("{path} 的私鑰格式不支援：{e}"))?;
    Ok((certs, key))
}

/// 讀取伺服器 CA：.p12 truststore 或 PEM。
fn load_ca(path: &str, password: &str) -> Result<RootCertStore, BoxError> {
    use p12_keystore::{KeyStore, KeyStoreEntry, Pkcs12ImportPolicy};
    let data = read_file(path)?;
    let mut ders: Vec<Vec<u8>> = Vec::new();
    if data.starts_with(b"-----BEGIN") {
        for item in rustls::pki_types::pem::PemObject::pem_slice_iter(&data) {
            let c: CertificateDer = item.map_err(|e| format!("{path} PEM 解析失敗：{e:?}"))?;
            ders.push(c.to_vec());
        }
    } else {
        let ks = KeyStore::from_pkcs12(&data, password, Pkcs12ImportPolicy::Raw)
            .map_err(|e| format!("無法解開 {path}（密碼錯誤或格式不支援）：{e}"))?;
        for (_, entry) in ks.entries() {
            match entry {
                KeyStoreEntry::Certificate(c) => ders.push(c.as_der().to_vec()),
                KeyStoreEntry::PrivateKeyChain(ch) => {
                    ders.extend(ch.certs().iter().map(|c| c.as_der().to_vec()))
                }
                _ => {}
            }
        }
    }
    let mut roots = RootCertStore::empty();
    for d in ders {
        roots.add(CertificateDer::from(d))?;
    }
    if roots.is_empty() {
        return Err(format!("{path} 內沒有可用的 CA 憑證").into());
    }
    println!("已載入 {} 張 CA 憑證", roots.len());
    Ok(roots)
}

/// 驗證 CA 簽章鏈，但忽略伺服器名稱不符（測試伺服器憑證常只有主機名、沒有 IP）。
#[derive(Debug)]
struct ChainOnlyVerifier(Arc<WebPkiServerVerifier>);

impl ServerCertVerifier for ChainOnlyVerifier {
    fn verify_server_cert(
        &self,
        end_entity: &CertificateDer<'_>,
        intermediates: &[CertificateDer<'_>],
        server_name: &ServerName<'_>,
        ocsp: &[u8],
        now: UnixTime,
    ) -> Result<ServerCertVerified, rustls::Error> {
        match self
            .0
            .verify_server_cert(end_entity, intermediates, server_name, ocsp, now)
        {
            Err(rustls::Error::InvalidCertificate(CertificateError::NotValidForName))
            | Err(rustls::Error::InvalidCertificate(CertificateError::NotValidForNameContext {
                ..
            })) => Ok(ServerCertVerified::assertion()),
            other => other,
        }
    }
    fn verify_tls12_signature(
        &self,
        m: &[u8],
        c: &CertificateDer<'_>,
        d: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        self.0.verify_tls12_signature(m, c, d)
    }
    fn verify_tls13_signature(
        &self,
        m: &[u8],
        c: &CertificateDer<'_>,
        d: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        self.0.verify_tls13_signature(m, c, d)
    }
    fn supported_verify_schemes(&self) -> Vec<SignatureScheme> {
        self.0.supported_verify_schemes()
    }
}

fn connect_tls(
    tcp: TcpStream,
    host: &str,
    opts: &TlsOpts,
) -> Result<rustls::StreamOwned<rustls::ClientConnection, TcpStream>, BoxError> {
    #[allow(deprecated)] // ring 供應器在 Windows 不需 cmake／NASM；測試工具不需後量子演算法
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let cert_pass = std::env::var("NEXTAK_CERT_PASS").unwrap_or_default();
    let ca_pass = std::env::var("NEXTAK_CA_PASS").unwrap_or_else(|_| cert_pass.clone());

    let cert_path = opts.cert.as_deref().expect("已確認有 --cert");
    let ca_path = opts
        .ca
        .as_deref()
        .ok_or("TLS 需要 --ca（伺服器 truststore）")?;
    let (certs, key) = load_client_identity(cert_path, &cert_pass)?;
    let roots = Arc::new(load_ca(ca_path, &ca_pass)?);

    let builder = rustls::ClientConfig::builder_with_provider(provider.clone())
        .with_safe_default_protocol_versions()?;
    let builder = if opts.no_verify_hostname {
        let inner = WebPkiServerVerifier::builder_with_provider(roots, provider).build()?;
        builder
            .dangerous()
            .with_custom_certificate_verifier(Arc::new(ChainOnlyVerifier(inner)))
    } else {
        builder.with_root_certificates(roots)
    };
    let config = builder.with_client_auth_cert(certs, key)?;

    let name = opts.server_name.clone().unwrap_or_else(|| host.to_string());
    let server_name = ServerName::try_from(name)?;
    let conn = rustls::ClientConnection::new(Arc::new(config), server_name)?;
    let mut tls = rustls::StreamOwned::new(conn, tcp);
    // 先完成交握，讓憑證錯誤在連線階段就顯示。
    while tls.conn.is_handshaking() {
        tls.conn.complete_io(&mut tls.sock)?;
    }
    println!(
        "TLS 交握完成：{:?}，{:?}",
        tls.conn.protocol_version(),
        tls.conn.negotiated_cipher_suite().map(|s| s.suite())
    );
    Ok(tls)
}

/// 互通測試用的標記、聊天、刪除事件（實驗性，依公開 CoT 說明與實機觀察撰寫，待對測修正）。
mod test_events {
    use chrono::{TimeZone, Utc};
    use nextak_tak::cot::UNKNOWN_ERROR;
    use nextak_tak::{CotEvent, CotPoint};

    fn esc(s: &str) -> String {
        s.replace('&', "&amp;")
            .replace('<', "&lt;")
            .replace('>', "&gt;")
            .replace('"', "&quot;")
    }

    #[allow(clippy::too_many_arguments)]
    fn event(
        uid: &str,
        cot_type: &str,
        how: &str,
        lat: f64,
        lon: f64,
        now: i64,
        stale_s: i64,
        detail: String,
    ) -> CotEvent {
        let t = Utc.timestamp_millis_opt(now).single().expect("時間有效");
        CotEvent {
            version: "2.0".into(),
            uid: uid.into(),
            cot_type: cot_type.into(),
            how: how.into(),
            time: t,
            start: t,
            stale: t + chrono::Duration::seconds(stale_s),
            point: CotPoint {
                lat,
                lon,
                hae: UNKNOWN_ERROR,
                ce: UNKNOWN_ERROR,
                le: UNKNOWN_ERROR,
            },
            detail_xml: detail,
        }
    }

    /// 不嚴謹的唯一識別字串（測試用，不需真正的 UUID）。
    fn pseudo_id(now: i64) -> String {
        format!(
            "{:08x}-{:04x}-4000-8000-{:012x}",
            now as u32,
            std::process::id() & 0xffff,
            now as u64 & 0xffff_ffff_ffff
        )
    }

    /// 中性地面標記（與 ATAK 點標記同為 `a-n-G` 系列）。
    pub fn marker(uid: &str, lat: f64, lon: f64, now: i64) -> CotEvent {
        event(
            uid,
            "a-n-G",
            "h-g-i-g-o",
            lat,
            lon,
            now,
            600,
            "<contact callsign=\"NEXTAK-MARK\"/><remarks>NexTAK interop test marker</remarks>"
                .into(),
        )
    }

    /// 刪除既有物件。
    pub fn delete(target: &str, lat: f64, lon: f64, now: i64) -> CotEvent {
        event(
            &format!("{target}-DEL"),
            "t-x-d-d",
            "h-g-i-g-o",
            lat,
            lon,
            now,
            20,
            format!(
                "<link uid=\"{}\" relation=\"none\" type=\"none\"/><__forcedelete/>",
                esc(target)
            ),
        )
    }

    /// 對 All Chat Rooms 發送 GeoChat。
    pub fn chat(
        sender_uid: &str,
        callsign: &str,
        lat: f64,
        lon: f64,
        text: &str,
        to: Option<(&str, &str)>,
        now: i64,
    ) -> CotEvent {
        // 群組：聊天室 id 與名稱都是 All Chat Rooms；私訊：id 為對方 uid、名稱為對方呼號。
        let (room, room_name) = to.unwrap_or(("All Chat Rooms", "All Chat Rooms"));
        let marti = match to {
            Some((_, cs)) => format!("<marti><dest callsign=\"{}\"/></marti>", esc(cs)),
            None => String::new(),
        };
        let msg_id = pseudo_id(now);
        let t = nextak_tak::cot::format_time(
            &Utc.timestamp_millis_opt(now).single().expect("時間有效"),
        );
        let detail = format!(
            "<__chat parent=\"RootContactGroup\" groupOwner=\"false\" messageId=\"{msg_id}\" chatroom=\"{rn}\" id=\"{room}\" senderCallsign=\"{cs}\">\
<chatgrp uid0=\"{su}\" uid1=\"{room}\" id=\"{room}\"/></__chat>\
<link uid=\"{su}\" type=\"a-f-G-U-C\" relation=\"p-p\"/>\
<remarks source=\"BAO.F.ATAK.{su}\" to=\"{room}\" time=\"{t}\">{text}</remarks>{marti}",
            cs = esc(callsign), su = esc(sender_uid), text = esc(text),
            rn = esc(room_name), room = esc(room),
        );
        event(
            &format!("GeoChat.{sender_uid}.{room}.{msg_id}"),
            "b-t-f",
            "h-g-i-g-o",
            lat,
            lon,
            now,
            86_400,
            detail,
        )
    }

    /// 取出 detail 中某元素的文字內容（簡易字串搜尋，只供測試工具顯示用）。
    pub fn element_text(detail: &str, name: &str) -> Option<String> {
        let open = detail.find(&format!("<{name}"))?;
        let rest = &detail[open..];
        let gt = rest.find('>')?;
        if rest[..gt].ends_with('/') {
            return None;
        }
        let body = &rest[gt + 1..];
        let end = body.find(&format!("</{name}>"))?;
        Some(
            body[..end]
                .replace("&lt;", "<")
                .replace("&gt;", ">")
                .replace("&quot;", "\"")
                .replace("&amp;", "&"),
        )
    }
}
