//! TAK Server 串流（XML 模式）的事件切分。
//!
//! 串流中的 CoT XML 事件直接相接，中間可能夾 `<?xml?>` 宣告或空白；以 `</event>` 切分。
//! 以位元組緩衝，避免 UTF-8 多位元組字元被 TCP 分段切開時出錯。

/// 單一事件的上限。超過時丟棄緩衝區，避免異常資料耗盡記憶體。
pub const MAX_EVENT_BYTES: usize = 1024 * 1024;

const END_TAG: &[u8] = b"</event>";

#[derive(Default)]
pub struct EventFramer {
    buf: Vec<u8>,
    /// 因過大被丟棄的事件數。
    pub dropped: usize,
}

impl EventFramer {
    pub fn new() -> Self {
        Self::default()
    }

    /// 加入收到的位元組，回傳已完整的事件 XML（從 `<event` 開始）。
    pub fn push(&mut self, data: &[u8]) -> Vec<String> {
        self.buf.extend_from_slice(data);
        let mut out = Vec::new();
        while let Some(end) = find(&self.buf, END_TAG) {
            let chunk: Vec<u8> = self.buf.drain(..end + END_TAG.len()).collect();
            if let Some(start) = find(&chunk, b"<event") {
                out.push(String::from_utf8_lossy(&chunk[start..]).into_owned());
            }
        }
        if self.buf.len() > MAX_EVENT_BYTES {
            self.buf.clear();
            self.dropped += 1;
        }
        out
    }
}

fn find(hay: &[u8], needle: &[u8]) -> Option<usize> {
    hay.windows(needle.len()).position(|w| w == needle)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn splits_concatenated_events_across_chunks() {
        let a = "<?xml version=\"1.0\"?><event uid=\"a\"><detail><remarks>中文</remarks></detail></event>";
        let b = "\n<event uid=\"b\"/></event>";
        let all = format!("{a}{b}");
        let bytes = all.as_bytes();
        let mut f = EventFramer::new();
        let mut got = Vec::new();
        // 一次一個位元組，確保中文被切開也沒問題。
        for byte in bytes {
            got.extend(f.push(std::slice::from_ref(byte)));
        }
        assert_eq!(got.len(), 2);
        assert!(got[0].starts_with("<event uid=\"a\""));
        assert!(got[0].contains("中文"));
        assert!(got[1].starts_with("<event uid=\"b\""));
    }

    #[test]
    fn oversized_garbage_is_dropped() {
        let mut f = EventFramer::new();
        f.push(&vec![b'x'; MAX_EVENT_BYTES + 1]);
        assert_eq!(f.dropped, 1);
        assert_eq!(f.push(b"<event/></event>").len(), 1);
    }
}
