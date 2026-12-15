//! 由倉庫內的 Meshtastic `.proto`（`third_party/meshtastic-protobufs/`）產生 Rust 型別。
//! 使用 protox（純 Rust 的 protobuf 編譯器），建置不需要安裝 protoc。

use std::path::PathBuf;

fn main() {
    let root =
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../third_party/meshtastic-protobufs");
    let files = [
        "meshtastic/mesh.proto",
        "meshtastic/admin.proto",
        "meshtastic/apponly.proto",
        "meshtastic/atak.proto",
    ];
    for f in &files {
        println!("cargo:rerun-if-changed={}", root.join(f).display());
    }
    let fds = protox::compile(files, [&root]).expect("compile Meshtastic protobufs");
    prost_build::Config::new()
        .compile_fds(fds)
        .expect("generate Meshtastic protobuf types");
}
