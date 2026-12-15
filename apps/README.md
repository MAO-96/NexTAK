# apps/

各平台 App 外殼。

- `apps/nextak/`：Flutter App（Android 為主要平台，iOS、Windows 同一專案）。Rust 核心經 `apps/nextak/rust_builder/`（Cargokit）編入。

平台原生程式碼（Kotlin、Swift、Windows API）放在 Flutter 專案各自的平台目錄。建置步驟見 docs/SETUP.md §4。
