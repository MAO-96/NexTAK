//! NexTAK Transport Adapter：建立 TCP／TLS 位元組串流。
//!
//! 規則（AGENTS.md §7）：本 crate 只處理位元組與連線狀態，不解析 CoT。
//!
//! TAK Server 串流連線使用 TLS 雙向憑證：用戶端以 `.p12`（私鑰＋憑證鏈）證明身分，
//! 並以伺服器的 CA（truststore `.p12` 或 PEM）驗證伺服器。明文 TCP 只供本機或隔離測試網路。

use std::io::{Read, Write};
use std::net::{SocketAddr, TcpStream, ToSocketAddrs};
use std::sync::Arc;
use std::time::Duration;

use p12_keystore::{KeyStore, KeyStoreEntry, Pkcs12ImportPolicy};
use rustls::client::danger::{HandshakeSignatureValid, ServerCertVerified, ServerCertVerifier};
use rustls::client::WebPkiServerVerifier;
use rustls::pki_types::{CertificateDer, PrivateKeyDer, ServerName, UnixTime};
use rustls::{CertificateError, DigitallySignedStruct, RootCertStore, SignatureScheme};

/// 連線與憑證錯誤。`code()` 回傳穩定錯誤碼，App 依此顯示 ARB 文字（ADR-017）。
#[derive(Debug, thiserror::Error)]
pub enum TransportError {
    #[error("無法解析主機名稱：{0}")]
    Resolve(String),
    #[error("連線失敗：{0}")]
    Connect(String),
    #[error("連線逾時")]
    Timeout,
    #[error("用戶端憑證無法開啟（密碼錯誤或格式不支援）：{0}")]
    ClientCertUnreadable(String),
    #[error("用戶端憑證檔內沒有私鑰或憑證")]
    ClientCertNoKey,
    #[error("CA 憑證無法開啟（密碼錯誤或格式不支援）：{0}")]
    CaUnreadable(String),
    #[error("CA 檔內沒有可用的憑證")]
    CaEmpty,
    #[error("伺服器憑證不是由匯入的 CA 簽發")]
    ServerUntrusted,
    #[error("伺服器憑證的名稱與連線位址不符")]
    ServerNameMismatch,
    #[error("伺服器憑證已過期或尚未生效")]
    ServerCertExpired,
    #[error("伺服器拒絕用戶端憑證：{0}")]
    ClientCertRejected(String),
    #[error("TLS 交握失敗：{0}")]
    Handshake(String),
    #[error("連線中斷：{0}")]
    Io(String),
}

impl TransportError {
    /// 穩定錯誤碼（不隨訊息文字變動）。
    pub fn code(&self) -> &'static str {
        match self {
            TransportError::Resolve(_) => "NET_RESOLVE",
            TransportError::Connect(_) => "NET_CONNECT",
            TransportError::Timeout => "NET_TIMEOUT",
            TransportError::ClientCertUnreadable(_) => "TLS_CLIENT_CERT_UNREADABLE",
            TransportError::ClientCertNoKey => "TLS_CLIENT_CERT_NO_KEY",
            TransportError::CaUnreadable(_) => "TLS_CA_UNREADABLE",
            TransportError::CaEmpty => "TLS_CA_EMPTY",
            TransportError::ServerUntrusted => "TLS_SERVER_UNTRUSTED",
            TransportError::ServerNameMismatch => "TLS_SERVER_NAME_MISMATCH",
            TransportError::ServerCertExpired => "TLS_SERVER_CERT_EXPIRED",
            TransportError::ClientCertRejected(_) => "TLS_CLIENT_CERT_REJECTED",
            TransportError::Handshake(_) => "TLS_HANDSHAKE",
            TransportError::Io(_) => "NET_IO",
        }
    }
}

/// TLS 設定：用戶端身分與伺服器 CA。
#[derive(Clone)]
pub struct TlsSettings {
    /// 用戶端 `.p12`（私鑰＋憑證鏈）。
    pub client_p12: Vec<u8>,
    pub client_password: String,
    /// 伺服器 CA：truststore `.p12` 或 PEM。
    pub ca: Vec<u8>,
    pub ca_password: String,
    /// 是否比對伺服器憑證名稱。TAK Server 憑證常只有 IP 或主機名，關閉時仍驗證 CA 簽章鏈。
    pub verify_hostname: bool,
}

impl std::fmt::Debug for TlsSettings {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        // 不印出憑證內容與密碼。
        f.debug_struct("TlsSettings")
            .field("client_p12_len", &self.client_p12.len())
            .field("ca_len", &self.ca.len())
            .field("verify_hostname", &self.verify_hostname)
            .finish()
    }
}

/// 連線目標。
#[derive(Debug, Clone)]
pub struct Endpoint {
    pub host: String,
    pub port: u16,
    /// None 表示明文 TCP。
    pub tls: Option<TlsSettings>,
}

/// 可讀寫的位元組串流。
pub trait ByteStream: Read + Write + Send {}
impl<T: Read + Write + Send> ByteStream for T {}

/// 用戶端憑證摘要（匯入時顯示給使用者確認）。
#[derive(Debug, Clone, PartialEq)]
pub struct IdentityInfo {
    pub subject: String,
    pub issuer: String,
}

/// 建立連線並完成 TLS 交握。`read_timeout` 套用在之後的每次讀取，讓呼叫端可以輪詢。
pub fn connect(
    ep: &Endpoint,
    connect_timeout: Duration,
    read_timeout: Duration,
) -> Result<Box<dyn ByteStream>, TransportError> {
    let addrs: Vec<SocketAddr> = (ep.host.as_str(), ep.port)
        .to_socket_addrs()
        .map_err(|e| TransportError::Resolve(e.to_string()))?
        .collect();
    if addrs.is_empty() {
        return Err(TransportError::Resolve(ep.host.clone()));
    }
    let mut last = TransportError::Timeout;
    let mut tcp = None;
    for addr in addrs {
        match TcpStream::connect_timeout(&addr, connect_timeout) {
            Ok(s) => {
                tcp = Some(s);
                break;
            }
            Err(e) if e.kind() == std::io::ErrorKind::TimedOut => last = TransportError::Timeout,
            Err(e) => last = TransportError::Connect(e.to_string()),
        }
    }
    let tcp = tcp.ok_or(last)?;
    let _ = tcp.set_nodelay(true);
    let Some(tls) = &ep.tls else {
        tcp.set_read_timeout(Some(read_timeout))
            .map_err(|e| TransportError::Io(e.to_string()))?;
        return Ok(Box::new(tcp));
    };
    // 交握期間用較長的逾時，完成後再改成輪詢用的短逾時。
    tcp.set_read_timeout(Some(connect_timeout))
        .map_err(|e| TransportError::Io(e.to_string()))?;
    let stream = handshake(tcp, &ep.host, tls)?;
    stream
        .sock
        .set_read_timeout(Some(read_timeout))
        .map_err(|e| TransportError::Io(e.to_string()))?;
    Ok(Box::new(stream))
}

/// 檢查 `.p12` 能否以密碼開啟並含有私鑰，回傳憑證主體。
pub fn inspect_identity(p12: &[u8], password: &str) -> Result<IdentityInfo, TransportError> {
    let ks = KeyStore::from_pkcs12(p12, password, Pkcs12ImportPolicy::Relaxed)
        .map_err(|e| TransportError::ClientCertUnreadable(e.to_string()))?;
    let (_, chain) = ks
        .private_key_chain()
        .ok_or(TransportError::ClientCertNoKey)?;
    let leaf = chain
        .certs()
        .first()
        .ok_or(TransportError::ClientCertNoKey)?;
    Ok(IdentityInfo {
        subject: leaf.subject().to_string(),
        issuer: leaf.issuer().to_string(),
    })
}

/// 檢查 CA 檔，回傳其中的憑證數量。
pub fn inspect_ca(ca: &[u8], password: &str) -> Result<usize, TransportError> {
    Ok(load_ca(ca, password)?.len())
}

fn load_identity(
    p12: &[u8],
    password: &str,
) -> Result<(Vec<CertificateDer<'static>>, PrivateKeyDer<'static>), TransportError> {
    let ks = KeyStore::from_pkcs12(p12, password, Pkcs12ImportPolicy::Relaxed)
        .map_err(|e| TransportError::ClientCertUnreadable(e.to_string()))?;
    let (_, chain) = ks
        .private_key_chain()
        .ok_or(TransportError::ClientCertNoKey)?;
    let certs: Vec<_> = chain
        .certs()
        .iter()
        .map(|c| CertificateDer::from(c.as_der().to_vec()))
        .collect();
    if certs.is_empty() {
        return Err(TransportError::ClientCertNoKey);
    }
    let key = PrivateKeyDer::try_from(chain.key().as_der().to_vec())
        .map_err(|e| TransportError::ClientCertUnreadable(e.to_string()))?;
    Ok((certs, key))
}

fn load_ca(data: &[u8], password: &str) -> Result<RootCertStore, TransportError> {
    let mut ders: Vec<Vec<u8>> = Vec::new();
    if data.trim_ascii_start().starts_with(b"-----BEGIN") {
        use rustls::pki_types::pem::PemObject;
        for item in CertificateDer::pem_slice_iter(data) {
            let c = item.map_err(|e| TransportError::CaUnreadable(format!("{e:?}")))?;
            ders.push(c.to_vec());
        }
    } else {
        let ks = KeyStore::from_pkcs12(data, password, Pkcs12ImportPolicy::Raw)
            .map_err(|e| TransportError::CaUnreadable(e.to_string()))?;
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
        roots
            .add(CertificateDer::from(d))
            .map_err(|e| TransportError::CaUnreadable(e.to_string()))?;
    }
    if roots.is_empty() {
        return Err(TransportError::CaEmpty);
    }
    Ok(roots)
}

/// 驗證 CA 簽章鏈，但忽略伺服器名稱不符。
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

fn map_tls_error(e: rustls::Error) -> TransportError {
    use rustls::{AlertDescription, Error};
    match e {
        Error::InvalidCertificate(CertificateError::UnknownIssuer)
        | Error::InvalidCertificate(CertificateError::BadSignature) => {
            TransportError::ServerUntrusted
        }
        Error::InvalidCertificate(CertificateError::NotValidForName)
        | Error::InvalidCertificate(CertificateError::NotValidForNameContext { .. }) => {
            TransportError::ServerNameMismatch
        }
        Error::InvalidCertificate(CertificateError::Expired)
        | Error::InvalidCertificate(CertificateError::ExpiredContext { .. })
        | Error::InvalidCertificate(CertificateError::NotValidYet)
        | Error::InvalidCertificate(CertificateError::NotValidYetContext { .. }) => {
            TransportError::ServerCertExpired
        }
        Error::AlertReceived(
            a @ (AlertDescription::BadCertificate
            | AlertDescription::CertificateRequired
            | AlertDescription::CertificateRevoked
            | AlertDescription::CertificateExpired
            | AlertDescription::UnknownCA
            | AlertDescription::CertificateUnknown
            | AlertDescription::AccessDenied),
        ) => TransportError::ClientCertRejected(format!("{a:?}")),
        other => TransportError::Handshake(other.to_string()),
    }
}

fn io_to_transport(e: std::io::Error) -> TransportError {
    // rustls 把 TLS 錯誤包在 io::Error 裡。
    if let Some(inner) = e.get_ref().and_then(|r| r.downcast_ref::<rustls::Error>()) {
        return map_tls_error(inner.clone());
    }
    match e.kind() {
        std::io::ErrorKind::TimedOut | std::io::ErrorKind::WouldBlock => TransportError::Timeout,
        // 伺服器在交握後直接關閉，多半是拒絕了用戶端憑證（TLS 1.3 下拒絕會在交握後才發生）。
        std::io::ErrorKind::UnexpectedEof | std::io::ErrorKind::ConnectionReset => {
            TransportError::ClientCertRejected(e.to_string())
        }
        _ => TransportError::Io(e.to_string()),
    }
}

fn handshake(
    tcp: TcpStream,
    host: &str,
    tls: &TlsSettings,
) -> Result<rustls::StreamOwned<rustls::ClientConnection, TcpStream>, TransportError> {
    // ring 供應器在 Android、iOS、Windows 都不需 cmake／NASM；TAK Server 不使用後量子金鑰交換。
    #[allow(deprecated)]
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let (certs, key) = load_identity(&tls.client_p12, &tls.client_password)?;
    let roots = Arc::new(load_ca(&tls.ca, &tls.ca_password)?);

    let builder = rustls::ClientConfig::builder_with_provider(provider.clone())
        .with_safe_default_protocol_versions()
        .map_err(|e| TransportError::Handshake(e.to_string()))?;
    let builder = if tls.verify_hostname {
        builder.with_root_certificates(roots)
    } else {
        let inner = WebPkiServerVerifier::builder_with_provider(roots, provider)
            .build()
            .map_err(|e| TransportError::Handshake(e.to_string()))?;
        builder
            .dangerous()
            .with_custom_certificate_verifier(Arc::new(ChainOnlyVerifier(inner)))
    };
    let config = builder
        .with_client_auth_cert(certs, key)
        .map_err(|e| TransportError::ClientCertUnreadable(e.to_string()))?;

    let host = host.trim_start_matches('[').trim_end_matches(']');
    let server_name = ServerName::try_from(host.to_string())
        .map_err(|e| TransportError::Resolve(e.to_string()))?;
    let conn = rustls::ClientConnection::new(Arc::new(config), server_name)
        .map_err(|e| TransportError::Handshake(e.to_string()))?;
    let mut stream = rustls::StreamOwned::new(conn, tcp);
    while stream.conn.is_handshaking() {
        stream
            .conn
            .complete_io(&mut stream.sock)
            .map_err(io_to_transport)?;
    }
    Ok(stream)
}

#[cfg(test)]
mod tests;
