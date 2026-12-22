//! 每條連線的待送佇列。
//!
//! 換陣營或移除成員時可以整個清空，確保尚未送出的舊陣營內容不會再送達。

use std::collections::VecDeque;
use std::sync::Mutex;

use nextak_room::wire::{codes, ServerMsg};
use tokio::sync::Notify;

/// 待送上限，超過代表對方接收太慢。
const MAX_ITEMS: usize = 4_000;
const MAX_BYTES: usize = 4 * 1024 * 1024;

struct Item {
    /// 寄件者與 key；同一組的舊內容尚未送出時直接以新內容取代。
    slot: Option<(String, String)>,
    json: String,
}

#[derive(Default)]
struct State {
    queue: VecDeque<Item>,
    bytes: usize,
    /// 送完佇列後關閉，不再接受新內容。
    closing: bool,
}

#[derive(Default)]
pub struct Outbox {
    state: Mutex<State>,
    notify: Notify,
}

fn encode(msg: &ServerMsg) -> String {
    serde_json::to_string(msg).expect("ServerMsg 一定可以轉為 JSON")
}

impl Outbox {
    pub fn push(&self, msg: &ServerMsg) {
        let slot = match msg {
            ServerMsg::Msg {
                from, key: Some(k), ..
            } => Some((from.clone(), k.clone())),
            _ => None,
        };
        let json = encode(msg);
        {
            let mut s = self.state.lock().unwrap();
            if s.closing {
                return;
            }
            if slot.is_some() {
                if let Some(i) = s.queue.iter().position(|q| q.slot == slot) {
                    if let Some(old) = s.queue.remove(i) {
                        s.bytes -= old.json.len();
                    }
                }
            }
            s.bytes += json.len();
            s.queue.push_back(Item { slot, json });
            if s.queue.len() > MAX_ITEMS || s.bytes > MAX_BYTES {
                Self::close_with(&mut s, codes::TOO_SLOW);
            }
        }
        self.notify.notify_one();
    }

    /// 丟棄所有尚未送出的內容。
    pub fn clear(&self) {
        let mut s = self.state.lock().unwrap();
        if !s.closing {
            s.queue.clear();
            s.bytes = 0;
        }
    }

    /// 丟棄尚未送出的內容，送出原因後關閉連線。
    pub fn close(&self, code: &str) {
        {
            let mut s = self.state.lock().unwrap();
            if s.closing {
                return;
            }
            Self::close_with(&mut s, code);
        }
        self.notify.notify_one();
    }

    fn close_with(s: &mut State, code: &str) {
        s.queue.clear();
        s.bytes = 0;
        s.queue.push_back(Item {
            slot: None,
            json: encode(&ServerMsg::Bye { code: code.into() }),
        });
        s.closing = true;
    }

    /// 取下一則；連線該關閉時回傳 `None`。
    pub async fn next(&self) -> Option<String> {
        loop {
            {
                let mut s = self.state.lock().unwrap();
                if let Some(i) = s.queue.pop_front() {
                    s.bytes -= i.json.len().min(s.bytes);
                    return Some(i.json);
                }
                if s.closing {
                    return None;
                }
            }
            self.notify.notified().await;
        }
    }

    #[cfg(test)]
    pub fn drain(&self) -> Vec<ServerMsg> {
        let mut s = self.state.lock().unwrap();
        s.bytes = 0;
        s.queue
            .drain(..)
            .map(|i| serde_json::from_str(&i.json).unwrap())
            .collect()
    }
}
