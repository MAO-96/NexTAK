#!/usr/bin/env bash
# 重新產生 flutter_rust_bridge 綁定程式碼（修改 core/nextak-ffi/src/api 後執行）。
# 需求：flutter_rust_bridge_codegen 2.13.0（cargo install flutter_rust_bridge_codegen@2.13.0 --locked）
set -euo pipefail
cd "$(dirname "$0")/../apps/nextak"
flutter_rust_bridge_codegen generate
# nextak-ffi 屬於 core/ 的 Cargo workspace，編譯產物在 core/target，而非 crate 自己的 target。
sed -i.bak "s#ioDirectory: '../../core/nextak-ffi/target/release/'#ioDirectory: '../../core/target/release/'#" lib/src/rust/frb_generated.dart
rm -f lib/src/rust/frb_generated.dart.bak
