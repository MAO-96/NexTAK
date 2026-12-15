# core/

Rust 共用核心（NexTAK Core），三平台共用。Cargo workspace。

| crate | 狀態 | 內容 |
|---|---|---|
| `nextak-model` | Phase 0 | NexTAK 自有模型（目前只有 `PositionReport`）。不得依賴 CoT 或 MapLibre 型別。 |
| `nextak-tak` | Phase 0 | TAK 相容閘道：CoT XML 編解碼、CoT ↔ 自有模型映射。範例工具 `examples/cot_smoke.rs`。 |
| `nextak-ffi`（package `nextak_ffi`） | Phase 0 | 給 Flutter 呼叫的綁定層（flutter_rust_bridge 2.13.0）。package 名稱必須與函式庫名相同（Cargokit 限制），所以用底線。 |
| `nextak-store` | 規劃 | SQLite 本機儲存（Phase 1）。 |
| `nextak-transport` | 規劃 | Transport Adapter 介面與傳輸管理。 |

```bash
cargo test --workspace
cargo run -p nextak-tak --example cot_smoke -- 127.0.0.1:8087
```

授權：GPL-3.0-or-later（ADR-014）。含第三方 GPL 元件的功能必須能以 cargo feature 從 iOS 建置排除（PLATFORM-GAPS IOS-08），規則見 AGENTS.md §4。
修改 `nextak-ffi/src/api/` 後執行 `tools/frb-generate.sh`。建置與工具版本見 docs/SETUP.md。
