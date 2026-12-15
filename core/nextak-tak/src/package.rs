//! TAK Server 連線資料包（Data Package）解析。
//!
//! TAK Server 管理者發給使用者的連線資料包是 ZIP，常見內容：
//! - `MANIFEST/manifest.xml`
//! - 一個 `.pref` 偏好設定檔（例如 `config.pref`、`certs/server.pref`），內含
//!   `cot_streams` 段的 `connectString0="主機:埠:ssl"`，以及憑證位置與密碼
//!   （`caLocation`、`certificateLocation`、`caPassword`、`clientPassword`，可能帶 `0` 後綴）。
//! - truststore `.p12`（伺服器 CA）與使用者 `.p12`（用戶端憑證）。
//!
//! 只要求伺服器 CA、改以帳密向 8446 註冊換發憑證的資料包（`enrollForCertificateWithTrust0`）
//! 會標記 `needs_enrollment`，目前尚不支援自動註冊（TAK-COMPATIBILITY #6）。

use std::collections::HashMap;
use std::io::{Read, Seek};

use quick_xml::events::Event;
use quick_xml::Reader;

/// 單一檔案上限：連線資料包只含設定與憑證，1 MiB 綽綽有餘。
const MAX_ENTRY_BYTES: u64 = 1 << 20;

/// 串流協定。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum StreamProtocol {
    Ssl,
    Tcp,
    Quic,
}

impl StreamProtocol {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "ssl" | "tls" => Some(Self::Ssl),
            "tcp" => Some(Self::Tcp),
            "quic" => Some(Self::Quic),
            _ => None,
        }
    }
}

/// 從資料包取出的伺服器設定。
#[derive(Clone, PartialEq, Default)]
pub struct ServerPackage {
    pub description: Option<String>,
    pub host: Option<String>,
    pub port: Option<u16>,
    pub protocol: Option<StreamProtocol>,
    pub ca: Option<Vec<u8>>,
    pub ca_password: Option<String>,
    pub client_cert: Option<Vec<u8>>,
    pub client_password: Option<String>,
    /// 資料包要求以帳密向伺服器註冊換發憑證。
    pub needs_enrollment: bool,
}

impl std::fmt::Debug for ServerPackage {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ServerPackage")
            .field("description", &self.description)
            .field("host", &self.host)
            .field("port", &self.port)
            .field("protocol", &self.protocol)
            .field("has_ca", &self.ca.is_some())
            .field("has_client_cert", &self.client_cert.is_some())
            .field("needs_enrollment", &self.needs_enrollment)
            .finish()
    }
}

#[derive(Debug, thiserror::Error, PartialEq)]
pub enum PackageError {
    #[error("不是有效的 ZIP：{0}")]
    InvalidZip(String),
    #[error("資料包內沒有伺服器連線設定")]
    NoServer,
}

impl PackageError {
    pub fn code(&self) -> &'static str {
        match self {
            PackageError::InvalidZip(_) => "TAK_PACKAGE_INVALID",
            PackageError::NoServer => "TAK_PACKAGE_NO_SERVER",
        }
    }
}

/// 解析 `host:port:protocol`。
pub fn parse_connect_string(s: &str) -> Option<(String, u16, StreamProtocol)> {
    let mut parts = s.trim().rsplitn(3, ':');
    let proto = StreamProtocol::parse(parts.next()?)?;
    let port = parts.next()?.trim().parse().ok()?;
    let host = parts
        .next()?
        .trim()
        .trim_start_matches('[')
        .trim_end_matches(']');
    if host.is_empty() {
        return None;
    }
    Some((host.to_string(), port, proto))
}

/// 讀取連線資料包。
pub fn read_server_package<R: Read + Seek>(reader: R) -> Result<ServerPackage, PackageError> {
    let mut zip =
        zip::ZipArchive::new(reader).map_err(|e| PackageError::InvalidZip(e.to_string()))?;
    // 檔名（小寫、不含目錄）→ 內容；只讀設定與憑證。
    let mut files: HashMap<String, Vec<u8>> = HashMap::new();
    let mut prefs: Vec<Vec<u8>> = Vec::new();
    for i in 0..zip.len() {
        let mut entry = zip
            .by_index(i)
            .map_err(|e| PackageError::InvalidZip(e.to_string()))?;
        if entry.is_dir() || entry.size() > MAX_ENTRY_BYTES {
            continue;
        }
        let Some(name) = entry.enclosed_name().and_then(|p| {
            p.file_name()
                .map(|n| n.to_string_lossy().to_ascii_lowercase())
        }) else {
            continue;
        };
        let is_pref = name.ends_with(".pref");
        let is_cert = [".p12", ".pfx", ".pem", ".crt"]
            .iter()
            .any(|ext| name.ends_with(ext));
        if !is_pref && !is_cert {
            continue;
        }
        let mut data = Vec::new();
        (&mut entry)
            .take(MAX_ENTRY_BYTES)
            .read_to_end(&mut data)
            .map_err(|e| PackageError::InvalidZip(e.to_string()))?;
        if is_pref {
            prefs.push(data);
        } else {
            files.insert(name, data);
        }
    }

    let mut entries: HashMap<String, String> = HashMap::new();
    for p in &prefs {
        for (k, v) in parse_pref_entries(p) {
            entries.entry(k).or_insert(v);
        }
    }
    let get = |keys: &[&str]| -> Option<String> {
        keys.iter()
            .find_map(|k| entries.get(*k).filter(|v| !v.trim().is_empty()).cloned())
    };

    let mut pkg = ServerPackage {
        description: get(&["description0"]),
        ..ServerPackage::default()
    };
    if let Some((host, port, proto)) =
        get(&["connectString0"]).and_then(|s| parse_connect_string(&s))
    {
        pkg.host = Some(host);
        pkg.port = Some(port);
        pkg.protocol = Some(proto);
    }
    pkg.ca_password = get(&["caPassword0", "caPassword"]);
    pkg.client_password = get(&["clientPassword0", "clientPassword"]);
    let by_location = |keys: &[&str]| -> Option<Vec<u8>> {
        let loc = get(keys)?;
        let base = loc
            .rsplit(['/', '\\'])
            .next()
            .unwrap_or(&loc)
            .to_ascii_lowercase();
        files.get(&base).cloned()
    };
    pkg.ca = by_location(&["caLocation0", "caLocation"]);
    pkg.client_cert = by_location(&["certificateLocation0", "certificateLocation"]);
    pkg.needs_enrollment = get(&["enrollForCertificateWithTrust0"])
        .is_some_and(|v| v.trim().eq_ignore_ascii_case("true"));

    // 沒有 pref 指向時，依檔名猜：含 truststore／ca 的是 CA，其餘 .p12 是用戶端憑證。
    if pkg.ca.is_none() || pkg.client_cert.is_none() {
        let mut names: Vec<&String> = files.keys().collect();
        names.sort();
        for name in names {
            let looks_ca = name.contains("truststore") || name.starts_with("ca");
            if looks_ca && pkg.ca.is_none() {
                pkg.ca = files.get(name).cloned();
            } else if !looks_ca
                && pkg.client_cert.is_none()
                && !pkg.needs_enrollment
                && (name.ends_with(".p12") || name.ends_with(".pfx"))
            {
                pkg.client_cert = files.get(name).cloned();
            }
        }
    }

    if pkg.host.is_none() && pkg.ca.is_none() && pkg.client_cert.is_none() {
        return Err(PackageError::NoServer);
    }
    Ok(pkg)
}

/// 讀出 `.pref` 內所有 `<entry key="...">值</entry>`（不分段）。
fn parse_pref_entries(data: &[u8]) -> Vec<(String, String)> {
    let mut out = Vec::new();
    let mut reader = Reader::from_reader(data);
    let mut buf = Vec::new();
    let mut current: Option<String> = None;
    let mut text = String::new();
    loop {
        match reader.read_event_into(&mut buf) {
            Ok(Event::Start(e)) if e.name().as_ref() == b"entry" => {
                current = e
                    .attributes()
                    .flatten()
                    .find(|a| a.key.as_ref() == b"key")
                    .and_then(|a| a.unescape_value().ok().map(|v| v.into_owned()));
                text.clear();
            }
            Ok(Event::Text(t)) if current.is_some() => {
                if let Ok(s) = t.unescape() {
                    text.push_str(&s);
                }
            }
            Ok(Event::End(e)) if e.name().as_ref() == b"entry" => {
                if let Some(k) = current.take() {
                    out.push((k, text.trim().to_string()));
                }
            }
            Ok(Event::Eof) | Err(_) => break,
            _ => {}
        }
        buf.clear();
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::{Cursor, Write};

    fn zip(files: &[(&str, &[u8])]) -> Vec<u8> {
        let mut out = Cursor::new(Vec::new());
        {
            let mut w = zip::ZipWriter::new(&mut out);
            let opts = zip::write::SimpleFileOptions::default()
                .compression_method(zip::CompressionMethod::Deflated);
            for (name, data) in files {
                w.start_file(*name, opts).unwrap();
                w.write_all(data).unwrap();
            }
            w.finish().unwrap();
        }
        out.into_inner()
    }

    const PREF: &str = r#"<?xml version='1.0' standalone='yes'?>
<preferences>
  <preference version="1" name="cot_streams">
    <entry key="count" class="class java.lang.Integer">1</entry>
    <entry key="description0" class="class java.lang.String">Example TAK</entry>
    <entry key="enabled0" class="class java.lang.Boolean">true</entry>
    <entry key="connectString0" class="class java.lang.String">203.0.113.10:8089:ssl</entry>
  </preference>
  <preference version="1" name="com.atakmap.app_preferences">
    <entry key="caLocation" class="class java.lang.String">/storage/emulated/0/atak/cert/truststore-root.p12</entry>
    <entry key="caPassword" class="class java.lang.String">ca&amp;pass</entry>
    <entry key="clientPassword" class="class java.lang.String">atakatak</entry>
    <entry key="certificateLocation" class="class java.lang.String">cert/user1.p12</entry>
  </preference>
</preferences>"#;

    #[test]
    fn reads_standard_connection_package() {
        let data = zip(&[
            ("MANIFEST/manifest.xml", b"<MissionPackageManifest/>"),
            ("certs/config.pref", PREF.as_bytes()),
            ("certs/truststore-root.p12", b"CA"),
            ("certs/user1.p12", b"USER"),
            ("other/readme.txt", b"ignored"),
        ]);
        let p = read_server_package(Cursor::new(data)).unwrap();
        assert_eq!(p.description.as_deref(), Some("Example TAK"));
        assert_eq!(p.host.as_deref(), Some("203.0.113.10"));
        assert_eq!(p.port, Some(8089));
        assert_eq!(p.protocol, Some(StreamProtocol::Ssl));
        assert_eq!(p.ca.as_deref(), Some(b"CA".as_slice()));
        assert_eq!(p.client_cert.as_deref(), Some(b"USER".as_slice()));
        assert_eq!(p.ca_password.as_deref(), Some("ca&pass"));
        assert_eq!(p.client_password.as_deref(), Some("atakatak"));
        assert!(!p.needs_enrollment);
    }

    #[test]
    fn enrollment_package_without_client_cert() {
        let pref = r#"<preferences><preference name="cot_streams">
<entry key="connectString0">tak.example.com:8089:ssl</entry>
<entry key="caLocation0">cert/truststore-intermediate.p12</entry>
<entry key="caPassword0">pw</entry>
<entry key="enrollForCertificateWithTrust0">true</entry>
<entry key="useAuth0">true</entry>
</preference></preferences>"#;
        let data = zip(&[
            ("a.pref", pref.as_bytes()),
            ("cert/truststore-intermediate.p12", b"CA"),
        ]);
        let p = read_server_package(Cursor::new(data)).unwrap();
        assert_eq!(p.host.as_deref(), Some("tak.example.com"));
        assert!(p.needs_enrollment);
        assert!(p.client_cert.is_none());
        assert_eq!(p.ca.as_deref(), Some(b"CA".as_slice()));
    }

    #[test]
    fn guesses_certs_without_pref() {
        let data = zip(&[("truststore.p12", b"CA"), ("alpha.p12", b"USER")]);
        let p = read_server_package(Cursor::new(data)).unwrap();
        assert!(p.host.is_none());
        assert_eq!(p.ca.as_deref(), Some(b"CA".as_slice()));
        assert_eq!(p.client_cert.as_deref(), Some(b"USER".as_slice()));
    }

    #[test]
    fn errors() {
        assert_eq!(
            read_server_package(Cursor::new(b"not a zip".to_vec()))
                .err()
                .unwrap()
                .code(),
            "TAK_PACKAGE_INVALID"
        );
        let data = zip(&[("map.xml", b"<customMapSource/>")]);
        assert_eq!(
            read_server_package(Cursor::new(data)).err().unwrap(),
            PackageError::NoServer
        );
    }

    #[test]
    fn connect_strings() {
        assert_eq!(
            parse_connect_string("tak.example.com:8089:ssl"),
            Some(("tak.example.com".into(), 8089, StreamProtocol::Ssl))
        );
        assert_eq!(
            parse_connect_string("[2001:db8::1]:8087:tcp"),
            Some(("2001:db8::1".into(), 8087, StreamProtocol::Tcp))
        );
        assert_eq!(parse_connect_string("host:abc:ssl"), None);
        assert_eq!(parse_connect_string(":8089:ssl"), None);
    }
}
