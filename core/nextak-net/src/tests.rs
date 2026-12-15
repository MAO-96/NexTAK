//! 以本機產生的測試 CA、伺服器與用戶端憑證驗證 TLS 雙向連線（不含任何真實憑證）。

use std::io::{Read, Write};
use std::net::TcpListener;
use std::sync::Arc;
use std::thread;
use std::time::Duration;

use p12_keystore::{Certificate, KeyStore, KeyStoreEntry, PrivateKey, PrivateKeyChain};
use rcgen::{BasicConstraints, CertificateParams, CertifiedIssuer, IsCa, KeyPair};
use rustls::pki_types::{CertificateDer, PrivateKeyDer, PrivatePkcs8KeyDer};
use rustls::server::WebPkiClientVerifier;

use super::*;

struct Pki {
    ca_der: Vec<u8>,
    ca_pem: String,
    server_cert: Vec<u8>,
    server_key: Vec<u8>,
    client_cert: Vec<u8>,
    client_key: Vec<u8>,
}

fn pki(server_names: &[&str]) -> Pki {
    let mut ca_params = CertificateParams::new(Vec::<String>::new()).unwrap();
    ca_params.is_ca = IsCa::Ca(BasicConstraints::Unconstrained);
    let ca = CertifiedIssuer::self_signed(ca_params, KeyPair::generate().unwrap()).unwrap();

    let server_key = KeyPair::generate().unwrap();
    let names: Vec<String> = server_names.iter().map(|s| s.to_string()).collect();
    let server = CertificateParams::new(names)
        .unwrap()
        .signed_by(&server_key, &ca)
        .unwrap();

    let client_key = KeyPair::generate().unwrap();
    let mut cp = CertificateParams::new(Vec::<String>::new()).unwrap();
    cp.distinguished_name
        .push(rcgen::DnType::CommonName, "nextak-test-user");
    let client = cp.signed_by(&client_key, &ca).unwrap();

    Pki {
        ca_der: ca.der().to_vec(),
        ca_pem: ca.pem(),
        server_cert: server.der().to_vec(),
        server_key: server_key.serialize_der(),
        client_cert: client.der().to_vec(),
        client_key: client_key.serialize_der(),
    }
}

fn client_p12(p: &Pki, password: &str) -> Vec<u8> {
    let mut ks = KeyStore::new();
    let chain = PrivateKeyChain::new(
        b"1".as_slice(),
        PrivateKey::from_der(&p.client_key).unwrap(),
        [
            Certificate::from_der(&p.client_cert).unwrap(),
            Certificate::from_der(&p.ca_der).unwrap(),
        ],
    );
    ks.add_entry("user", KeyStoreEntry::PrivateKeyChain(chain));
    ks.writer(password).write().unwrap()
}

fn truststore_p12(p: &Pki, password: &str) -> Vec<u8> {
    let mut ks = KeyStore::new();
    ks.add_entry(
        "ca",
        KeyStoreEntry::Certificate(Certificate::from_der(&p.ca_der).unwrap()),
    );
    ks.writer(password).write().unwrap()
}

/// 啟動一個要求用戶端憑證的 TLS 回音伺服器，回傳埠號。
fn echo_server(p: &Pki, client_ca_der: Vec<u8>) -> u16 {
    #[allow(deprecated)]
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let mut roots = RootCertStore::empty();
    roots.add(CertificateDer::from(client_ca_der)).unwrap();
    let verifier = WebPkiClientVerifier::builder_with_provider(Arc::new(roots), provider.clone())
        .build()
        .unwrap();
    let config = rustls::ServerConfig::builder_with_provider(provider)
        .with_safe_default_protocol_versions()
        .unwrap()
        .with_client_cert_verifier(verifier)
        .with_single_cert(
            vec![CertificateDer::from(p.server_cert.clone())],
            PrivateKeyDer::Pkcs8(PrivatePkcs8KeyDer::from(p.server_key.clone())),
        )
        .unwrap();
    let config = Arc::new(config);
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let port = listener.local_addr().unwrap().port();
    thread::spawn(move || {
        for sock in listener.incoming().flatten() {
            let config = config.clone();
            thread::spawn(move || {
                let conn = rustls::ServerConnection::new(config).unwrap();
                let mut s = rustls::StreamOwned::new(conn, sock);
                let mut buf = [0u8; 1024];
                while let Ok(n) = s.read(&mut buf) {
                    if n == 0 || s.write_all(&buf[..n]).is_err() {
                        break;
                    }
                }
            });
        }
    });
    port
}

fn endpoint(port: u16, tls: TlsSettings) -> Endpoint {
    Endpoint {
        host: "localhost".into(),
        port,
        tls: Some(tls),
    }
}

fn settings(p: &Pki) -> TlsSettings {
    TlsSettings {
        client_p12: client_p12(p, "atakatak"),
        client_password: "atakatak".into(),
        ca: truststore_p12(p, "capass"),
        ca_password: "capass".into(),
        verify_hostname: true,
    }
}

fn read_exact_with_retry(s: &mut dyn ByteStream, n: usize) -> Vec<u8> {
    let mut out = Vec::new();
    let mut buf = [0u8; 64];
    for _ in 0..50 {
        match s.read(&mut buf) {
            Ok(0) => break,
            Ok(k) => {
                out.extend_from_slice(&buf[..k]);
                if out.len() >= n {
                    break;
                }
            }
            Err(e)
                if matches!(
                    e.kind(),
                    std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut
                ) => {}
            Err(e) => panic!("讀取失敗：{e}"),
        }
    }
    out
}

const T: Duration = Duration::from_secs(5);
const R: Duration = Duration::from_millis(100);

#[test]
fn mutual_tls_echo() {
    let p = pki(&["localhost"]);
    let port = echo_server(&p, p.ca_der.clone());
    let mut s = connect(&endpoint(port, settings(&p)), T, R).unwrap();
    s.write_all(b"<event/>").unwrap();
    s.flush().unwrap();
    assert_eq!(read_exact_with_retry(s.as_mut(), 8), b"<event/>");
}

#[test]
fn pem_ca_is_accepted() {
    let p = pki(&["localhost"]);
    let port = echo_server(&p, p.ca_der.clone());
    let tls = TlsSettings {
        ca: p.ca_pem.clone().into_bytes(),
        ca_password: String::new(),
        ..settings(&p)
    };
    assert!(connect(&endpoint(port, tls), T, R).is_ok());
}

#[test]
fn hostname_check_can_be_relaxed() {
    let p = pki(&["tak.example.com"]);
    let port = echo_server(&p, p.ca_der.clone());
    let err = connect(&endpoint(port, settings(&p)), T, R).err().unwrap();
    assert_eq!(err.code(), "TLS_SERVER_NAME_MISMATCH");
    let relaxed = TlsSettings {
        verify_hostname: false,
        ..settings(&p)
    };
    assert!(connect(&endpoint(port, relaxed), T, R).is_ok());
}

#[test]
fn unknown_server_ca_is_rejected() {
    let p = pki(&["localhost"]);
    let other = pki(&["localhost"]);
    let port = echo_server(&p, p.ca_der.clone());
    let tls = TlsSettings {
        ca: truststore_p12(&other, "capass"),
        ..settings(&p)
    };
    let err = connect(&endpoint(port, tls), T, R).err().unwrap();
    assert_eq!(err.code(), "TLS_SERVER_UNTRUSTED");
}

#[test]
fn client_cert_from_other_ca_is_rejected() {
    let p = pki(&["localhost"]);
    let other = pki(&["localhost"]);
    // 伺服器只信任 other 的 CA，用戶端憑證由 p 的 CA 簽發。
    let port = echo_server(&p, other.ca_der.clone());
    let result = connect(&endpoint(port, settings(&p)), T, R);
    match result {
        // TLS 1.3：拒絕可能在交握完成後的第一次讀寫才出現。
        Ok(mut s) => {
            let _ = s.write_all(b"x");
            let _ = s.flush();
            let mut buf = [0u8; 8];
            let r = s.read(&mut buf);
            assert!(matches!(r, Ok(0) | Err(_)), "伺服器應該拒絕：{r:?}");
        }
        Err(e) => assert_eq!(e.code(), "TLS_CLIENT_CERT_REJECTED"),
    }
}

#[test]
fn inspect_identity_and_wrong_password() {
    let p = pki(&["localhost"]);
    let p12 = client_p12(&p, "atakatak");
    let info = inspect_identity(&p12, "atakatak").unwrap();
    assert!(info.subject.contains("nextak-test-user"), "{info:?}");
    assert_eq!(
        inspect_identity(&p12, "wrong").err().unwrap().code(),
        "TLS_CLIENT_CERT_UNREADABLE"
    );
    // truststore 沒有私鑰，不能當用戶端憑證。
    assert_eq!(
        inspect_identity(&truststore_p12(&p, "x"), "x")
            .err()
            .unwrap()
            .code(),
        "TLS_CLIENT_CERT_NO_KEY"
    );
    assert_eq!(inspect_ca(&truststore_p12(&p, "x"), "x").unwrap(), 1);
}

#[test]
fn plain_tcp_and_connect_refused() {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let port = listener.local_addr().unwrap().port();
    let ep = Endpoint {
        host: "127.0.0.1".into(),
        port,
        tls: None,
    };
    assert!(connect(&ep, T, R).is_ok());
    drop(listener);
    let err = connect(&ep, T, R).err().unwrap();
    assert_eq!(err.code(), "NET_CONNECT");
}
