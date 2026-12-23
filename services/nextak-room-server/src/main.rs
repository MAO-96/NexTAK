//! 啟動程式。設定全部來自環境變數（docs/SETUP.md §5.9）。

use std::error::Error;
use std::net::SocketAddr;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;

use nextak_room_server::hub::{Hub, Limits};
use nextak_room_server::store::Store;
use nextak_room_server::{control, player};
use tokio::net::TcpListener;

fn env(name: &str, default: &str) -> String {
    std::env::var(name).unwrap_or_else(|_| default.to_string())
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn Error>> {
    let listen = env("NEXTAK_ROOM_LISTEN", "127.0.0.1:8470");
    let admin_listen = env("NEXTAK_ROOM_ADMIN_LISTEN", "127.0.0.1:8471");
    let db = PathBuf::from(env("NEXTAK_ROOM_DB", "nextak-room.sqlite"));
    let keep_days: u64 = env("NEXTAK_ROOM_KEEP_DAYS", "7").parse()?;
    let token = env("NEXTAK_ROOM_ADMIN_TOKEN", "");
    if token.len() < control::MIN_TOKEN_CHARS {
        return Err(format!(
            "NEXTAK_ROOM_ADMIN_TOKEN 至少要 {} 個字元，可用 `openssl rand -hex 32` 產生",
            control::MIN_TOKEN_CHARS
        )
        .into());
    }

    const MB: u64 = 1024 * 1024;
    let blob_dir = env("NEXTAK_ROOM_BLOB_DIR", "");
    let limits = Limits {
        max_sessions: env("NEXTAK_ROOM_SESSIONS", "0").parse()?,
        session_capacity: env("NEXTAK_ROOM_SESSION_CAPACITY", "40").parse()?,
        blob_dir: (!blob_dir.is_empty()).then(|| PathBuf::from(blob_dir)),
        blob_bytes: 2 * MB,
        room_blob_bytes: 200 * MB,
        total_blob_bytes: env("NEXTAK_ROOM_BLOB_MB", "5120")
            .parse::<u64>()?
            .saturating_mul(MB),
    };
    let idle_days: u64 = env("NEXTAK_ROOM_SESSION_IDLE_DAYS", "7").parse()?;
    let trust_proxy = env("NEXTAK_ROOM_TRUST_PROXY", "0") == "1";

    let hub = Arc::new(Hub::with_limits(Store::open(&db)?, limits)?);
    hub.sweep_blobs()?;
    let public = TcpListener::bind(&listen).await?;
    let admin = TcpListener::bind(&admin_listen).await?;
    println!("玩家介面 {listen}，管理介面 {admin_listen}");

    let cleaner = hub.clone();
    let clean = async move {
        let days = |n: u64| Duration::from_secs(n.saturating_mul(24 * 60 * 60));
        let mut every = tokio::time::interval(Duration::from_secs(60 * 60));
        loop {
            every.tick().await;
            if let Err(e) = cleaner
                .purge_ended(days(keep_days))
                .and_then(|_| cleaner.purge_idle(days(idle_days)))
            {
                eprintln!("清除舊房間失敗：{e}");
            }
        }
    };

    // 任何一個服務停止就整個結束，由服務管理程式重新啟動。
    tokio::select! {
        r = axum::serve(
            public,
            player::router(hub.clone(), trust_proxy)
                .into_make_service_with_connect_info::<SocketAddr>(),
        ) => r?,
        r = axum::serve(admin, control::router(hub, &token)) => r?,
        _ = clean => {}
        _ = shutdown() => println!("收到停止訊號"),
    }
    Ok(())
}

async fn shutdown() {
    #[cfg(unix)]
    {
        use tokio::signal::unix::{signal, SignalKind};
        if let Ok(mut term) = signal(SignalKind::terminate()) {
            tokio::select! {
                _ = term.recv() => {}
                _ = tokio::signal::ctrl_c() => {}
            }
            return;
        }
    }
    let _ = tokio::signal::ctrl_c().await;
}
