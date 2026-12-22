//! 工作階段底下的連線：把 CoT 事件送到對方，把收到的內容轉成 [`ClientEvent`]。

use std::io::ErrorKind;

use nextak_net::{ByteStream, Endpoint};

use crate::client::{interpret, ClientEvent, CONNECT_TIMEOUT, POLL};
use crate::cot::CotEvent;
use crate::framer::EventFramer;

/// 連線中斷的原因。
#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) struct Lost {
    pub code: String,
    pub detail: String,
    /// 重連也不會成功，停止重試。
    pub fatal: bool,
}

impl Lost {
    pub fn retry(code: &str, detail: String) -> Self {
        Self {
            code: code.into(),
            detail,
            fatal: false,
        }
    }
}

pub(crate) trait EventLink {
    fn send(&mut self, e: CotEvent) -> Result<(), Lost>;
    /// 等待收到的內容；最長等待一個輪詢間隔，沒有內容回傳空清單。
    fn poll(&mut self) -> Result<Vec<ClientEvent>, Lost>;
    /// 是否需要上層在閒置時送 ping。
    fn needs_ping(&self) -> bool;
}

/// TAK Server 的 CoT XML 串流。
pub(crate) struct ServerLink {
    stream: Box<dyn ByteStream>,
    framer: EventFramer,
    uid: String,
}

impl ServerLink {
    pub fn open(e: &Endpoint, uid: &str) -> Result<Self, Lost> {
        let stream = nextak_net::connect(e, CONNECT_TIMEOUT, POLL)
            .map_err(|e| Lost::retry(e.code(), e.to_string()))?;
        Ok(Self {
            stream,
            framer: EventFramer::new(),
            uid: uid.into(),
        })
    }
}

impl EventLink for ServerLink {
    fn send(&mut self, e: CotEvent) -> Result<(), Lost> {
        self.stream
            .write_all(e.to_xml().as_bytes())
            .and_then(|_| self.stream.flush())
            .map_err(|e| Lost::retry("NET_IO", e.to_string()))
    }

    fn poll(&mut self) -> Result<Vec<ClientEvent>, Lost> {
        let mut chunk = [0u8; 16 * 1024];
        match self.stream.read(&mut chunk) {
            Ok(0) => Err(Lost::retry("NET_CLOSED", "伺服器關閉連線".into())),
            Ok(n) => Ok(self
                .framer
                .push(&chunk[..n])
                .iter()
                .filter_map(|xml| CotEvent::from_xml(xml).ok())
                .flat_map(|e| interpret(&e, &self.uid))
                .collect()),
            Err(e) if matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut) => {
                Ok(Vec::new())
            }
            Err(e) => Err(Lost::retry("NET_IO", e.to_string())),
        }
    }

    fn needs_ping(&self) -> bool {
        true
    }
}
