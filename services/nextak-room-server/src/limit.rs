//! 未登入端點的來源限流。

use std::collections::HashMap;
use std::net::{IpAddr, Ipv6Addr};
use std::sync::Mutex;
use std::time::{Duration, Instant};

/// 記錄過多來源時清掉已過期的，避免記憶體被大量位址撐大。
const MAX_SOURCES: usize = 10_000;

/// 固定時間窗內，每個來源最多 `max` 次。
pub struct Limiter {
    window: Duration,
    max: u32,
    seen: Mutex<HashMap<IpAddr, (Instant, u32)>>,
}

impl Limiter {
    pub fn new(max: u32, window: Duration) -> Self {
        Self {
            window,
            max,
            seen: Mutex::default(),
        }
    }

    /// 是否放行。
    pub fn take(&self, ip: IpAddr) -> bool {
        let ip = source(ip);
        let now = Instant::now();
        let mut seen = self.seen.lock().unwrap();
        if seen.len() >= MAX_SOURCES && !seen.contains_key(&ip) {
            seen.retain(|_, (start, _)| now.duration_since(*start) < self.window);
            if seen.len() >= MAX_SOURCES {
                return false;
            }
        }
        let e = seen.entry(ip).or_insert((now, 0));
        if now.duration_since(e.0) >= self.window {
            *e = (now, 0);
        }
        e.1 += 1;
        e.1 <= self.max
    }
}

/// IPv6 以 /64 計：一般用戶可任意更換後 64 位元。
fn source(ip: IpAddr) -> IpAddr {
    match ip.to_canonical() {
        IpAddr::V6(v6) => {
            let mut o = v6.octets();
            o[8..].fill(0);
            IpAddr::V6(Ipv6Addr::from(o))
        }
        v4 => v4,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn counts_per_source_and_resets() {
        let l = Limiter::new(2, Duration::from_millis(40));
        let a: IpAddr = "2001:db8::1".parse().unwrap();
        let same_net: IpAddr = "2001:db8::2".parse().unwrap();
        let other: IpAddr = "192.0.2.1".parse().unwrap();
        assert!(l.take(a) && l.take(same_net));
        assert!(!l.take(a));
        assert!(l.take(other));
        std::thread::sleep(Duration::from_millis(60));
        assert!(l.take(a));
    }
}
