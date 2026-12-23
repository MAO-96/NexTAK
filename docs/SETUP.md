# NexTAK 設置文件（SETUP）

> 規則：任何建置、環境、工具鏈、相依套件、簽署、平台或伺服器設定的變更，都必須在同一個 PR 內更新本文件（見 AGENTS.md §2）。
> 目標：另一個人從零照本文件操作，能重現同樣的開發與測試環境。

最後更新：2026-12-23（玩家自助場次 ADR-031：§4.2 權限、§5.5、§5.9、§7；房間伺服器 ADR-030：新增 §5.9、§7；地形通視分析 ROADMAP 1.24：§6 高程圖源與快取位置、§7 新相依 png；演練倒地與救援 ADR-025：新增 §5.6、§7 `ring` 改為 `nextak-tak` 直接相依；App 內更新與正式版發佈 ADR-024：§1、§4.2 簽署與 `REQUEST_INSTALL_PACKAGES`、§4.5 Release workflow、新增 §4.6 發佈金鑰與發佈流程、§7.2 原始碼對應；導航與分享行程 ADR-023：新 crate `nextak-route`、`lib/nav/`、§1、§4.0、§4.2 TTS 宣告、§6 路線資料來源與條款、§7 新相依（osmpbf、serde_json、flutter_tts）；Meshtastic 藍牙連線（ROADMAP 0.6）：新 crate `nextak-mesh`、`third_party/` 內的 Meshtastic `.proto` 與 V2 字典、§1、§4.0、§4.2 藍牙與相機權限、§4.3 用途說明、§5.1 改為實際步驟、§7 新相依（prost、protox、zstd、base64、universal_ble、flutter_zxing）、§7.1；App 連線 TAK Server（ROADMAP 0.4）：新 crate `nextak-net`、§1、§4.0、§4.2 定位權限、§4.3 定位用途說明、§5.5 連線步驟、§7 新相依（rustls、p12-keystore 進產品、rcgen、geolocator、flutter_secure_storage）；離線地圖與 ATAK 地圖來源匯入 ADR-021：§1、§3、§4.0–§4.4、§6 圖資、§7 新相依（rusqlite、zip、path_provider、file_picker、http、intl、flutter_localizations）；雲端場次伺服器、手錶、網頁指揮所、即時影像設計：§5.4 測試環境計畫、§7 候選相依，ADR-018–020；全文件方向檢查：TAK 測試床狀態改為已驗證、8090 實為 TLS 串流；Mesh 後端三選一：MeshCore、Reticulum 測試環境計畫與候選相依，ADR-015；改為 GPL-3.0-or-later 開源；內建 Meshtastic 測試環境計畫，ADR-013）

## 1. 目前狀態

| 項目 | 狀態 |
|---|---|
| 倉庫骨架與文件 | 已建立 |
| Rust 核心 workspace（`core/`） | 已驗證（2026-12-13，Linux x86_64 雲端開發機：fmt、clippy、12 項測試通過） |
| Flutter App 專案（`apps/nextak/`） | 已驗證（2026-12-13，Linux 主機：analyze、widget 測試、Dart↔Rust 綁定測試通過） |
| Android 建置 | 已驗證（2026-12-13，GitHub Actions ubuntu-latest，CI run 49112377892，arm64 debug APK）；實機尚未安裝 |
| iOS 建置 | 已驗證（2026-12-13，GitHub Actions macos-latest，CI run 49112377892，不簽署）；實機尚未執行 |
| Windows 建置 | 已驗證（2026-12-13，GitHub Actions windows-latest，CI run 49112377892，debug）；尚未在實機啟動 |
| TAK 測試床 | 已驗證（2026-12-14，產品負責人既有的官方 TAK Server 5.7，從其 Windows 電腦以 `cot_smoke` 經 8089、8090 TLS 與 ATAK 雙向實測，見 §5、PR #3）；自架 Docker 版與 OpenTAKServer 尚未建立 |
| 離線地圖（OpenFreeMap 離線區域、ATAK 圖源下載成 MBTiles、匯入 XML／MBTiles／PMTiles／ZIP） | 主機測試已驗證（2026-12-15，Linux 雲端開發機：Rust 新增 13 項、Flutter 20 項）；Android 實機尚未驗證（AC-02） |
| App 連線 TAK Server（伺服器資訊＋資料包／`.p12` 匯入、位置、聊天） | 主機測試已驗證（2026-12-15，Linux 雲端開發機：Rust 新增 26 項，含本機產生憑證的 TLS 雙向驗證；Flutter 新增 10 項，含 Dart→Rust→本機 TCP 伺服器端對端）；Android 實機對 TAK Server 與 ATAK 尚未驗證（AC-05，§5.5） |
| 自架 OSM 圖源 | 暫不架設：OpenFreeMap 條款允許單次 3,000 張／50 MB 的離線下載（ADR-021）；需要更大範圍時再自架 PMTiles |
| App 連線 Meshtastic 電台（BLE、頻道 QR、TAK 位置與聊天 V1／V2） | 主機測試已驗證（2026-12-15，Linux 雲端開發機：Rust 新增 21 項，含 TAKPacket-SDK 測試資料解碼；Flutter 新增 8 項）；Android 實機對電台與 ATAK 尚未驗證（AC-04、AC-17，§5.1） |
| 導航（開車、步行；離線路網與線上路線；語音；分享路線給隊友、抵達自動移除） | 主機測試已驗證（2026-12-15，Linux 雲端開發機：Rust：`nextak-route` 24 項（含合成 OSM PBF 匯入與路線計算），另加 CoT、Mesh V2、FFI 路線往返測試；Flutter 新增 13 項，含 Dart→Rust 以測試路網計算路線）；Android 實機尚未驗證（AC-29） |
| App 內更新與正式版發佈（GitHub Releases、發佈金鑰簽署、啟動時檢查、下載後驗證安裝） | 主機測試已驗證（2026-12-16，Linux 雲端開發機：Flutter 新增 10 項，含模擬 GitHub 回應的下載與校驗流程）；Release workflow 與 Android 實機安裝尚未驗證（需先設定發佈金鑰，§4.6；AC-30） |
| Meshtastic 測試環境（實機） | 尚未建立（步驟見 §5.1，ADR-013） |
| MeshCore、Reticulum 測試環境 | 尚未建立（計畫見 §5.2，ADR-015） |
| 類比對講機測試環境 | 尚未建立（計畫見 §5.3，ADR-016） |
| NexTAK Server 場次中繼、影像中繼、網頁指揮所 | 尚未建立（計畫見 §5.4，ADR-018、ADR-020） |
| 房間伺服器（§5.9，ADR-030） | 主機測試已驗證（2026-12-22，Linux 雲端開發機：伺服器 16 項、用戶端 4 項，並實際啟動程式確認兩個介面）；對外 TLS 部署與 App 尚未驗證 |
| 手錶開發環境（Wear OS、watchOS、Connect IQ） | 尚未建立（計畫見 §5.4，ADR-020） |

狀態欄只能填「尚未建立／尚未驗證／已驗證（日期、機器）」。未實際跑過的步驟不得寫成已驗證。CI 執行紀錄：https://github.com/MAO-96/NexTAK/actions 。

## 2. 取得原始碼

```bash
git clone https://github.com/MAO-96/NexTAK.git
cd NexTAK
```

倉庫為公開倉庫（2026-12-15 起），任何人都可以 clone；推送需被加入為協作者，外部貢獻走 fork＋PR。專案以 GPL-3.0-or-later 授權（`LICENSE`、`NOTICE.md`、ADR-014）。公開倉庫的 GitHub Actions 標準 runner 免費，CI 不受私有倉庫分鐘數額度限制。文件內容規則見 AGENTS.md §4A。

## 3. 工具鏈與版本

| 工具 | 用途 | 版本 | 狀態 |
|---|---|---|---|
| Git | 版本管理 | 2.40+ | 已驗證 |
| Flutter SDK（stable） | 跨平台 UI | **3.50.3**（CI 鎖定） | 已驗證（Linux 主機） |
| Dart | 隨 Flutter | 3.14.3 | 已驗證 |
| Rust（rustup，stable） | 共用核心 | 1.97.0 開發驗證；最低 1.85（`rust-version`） | 已驗證 |
| flutter_rust_bridge ＋ codegen | Flutter ↔ Rust 綁定 | **2.13.0**（Rust、Dart、codegen 三者必須同版）；codegen 需要 `cargo-expand`，第一次執行時會自動安裝 | 已驗證（主機） |
| C 編譯器 | `rusqlite` 的 `bundled` 功能從原始碼編譯 SQLite | Android 用 NDK clang、iOS 用 Xcode clang、Windows 用 MSVC、Linux 主機用 gcc／clang（Cargokit 與 `cc` crate 自動挑選） | 已驗證（Linux 主機）；三平台待 CI |
| Cargokit（隨 flutter_rust_bridge 模板） | 在 Gradle／CMake／CocoaPods 建置中編譯 Rust | 模板內建，位於 `apps/nextak/rust_builder/cargokit/` | 已驗證（CI 三平台） |
| Android Studio ＋ Android SDK ＋ NDK | Android 建置 | 依 Flutter 3.50 預設 compileSdk／ndkVersion | 尚未驗證 |
| JDK 21 | Gradle（maplibre_gl 0.28 以 Java 21 編譯，JDK 17 會失敗） | 21（Temurin） | 已驗證（CI） |
| Xcode（macOS） | iOS 建置與簽署 | GitHub `macos-latest` 預設版 | 已驗證（CI，不簽署） |
| Visual Studio（C++ 桌面工作負載） | Windows 建置 | 2022 以上；CI 的 `windows-latest` 為 Visual Studio 18（2026） | 已驗證（CI） |
| Docker ＋ Docker Compose | TAK 測試床、圖源伺服器 | Docker 29、Compose v5 以上 | 候選 |
| GDAL | GeoTIFF、GeoPackage、DTED 轉檔 | 待定 | 候選 |

### 3.1 安裝（開發機）

```bash
# Rust
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
rustup default stable

# Flutter 3.50.3（或用 fvm 鎖版本）
#   https://docs.flutter.dev/install → 下載 3.50.3 stable，加入 PATH
flutter --version

# 只有修改 Rust API 時才需要：綁定程式碼產生器
cargo install flutter_rust_bridge_codegen@2.13.0 --locked
```

Android 交叉編譯的 Rust target 由 Cargokit 在建置時自動用 rustup 安裝（`aarch64-linux-android`、`armv7-linux-androideabi`、`x86_64-linux-android`），不需手動加。

## 4. 平台建置

### 4.0 專案結構

| 路徑 | 內容 |
|---|---|
| `core/` | Rust workspace：`nextak-model`（自有模型）、`nextak-tak`（CoT 閘道：CoT、GeoChat、連線資料包、TAK Server 串流工作階段）、`nextak-net`（TCP／TLS Transport Adapter：TCP／TLS、`.p12` 與 CA 載入，不解析 CoT）、`nextak-mapdata`（ATAK 地圖來源 XML、MBTiles 讀寫、PMTiles 檔頭、ZIP 地圖包）、`nextak-mesh`（Meshtastic 電台協定：握手、頻道網址、TAK 封包 V1／V2；不做 I/O，iOS 建置不含）、`nextak-route`（OSM PBF 轉路網、路線計算、逐步指示、導航追蹤、線上路線回應解析）、`nextak-ffi` 目錄（Flutter 綁定；package 與函式庫名皆為 `nextak_ffi`，Cargokit 要求兩者相同） |
| `core/nextak-room/` | 房間協定的線上格式（伺服器共用）與用戶端 WebSocket 連線（ROOM-SERVER.md） |
| `services/nextak-room-server/` | 房間伺服器（AGPL-3.0-or-later，獨立 workspace 與 `Cargo.lock`，ADR-030） |
| `apps/nextak/` | Flutter App（Android、iOS、Windows） |
| `apps/nextak/rust_builder/` | 把 `core/nextak-ffi` 編進 App 的 Flutter FFI 外掛（Cargokit） |
| `apps/nextak/lib/src/rust/` | 自動產生的 Dart 綁定（勿手改） |
| `tools/frb-generate.sh` | 重新產生綁定 |
| `tools/app-icon/build.py` | 產生 App 圖示：寫出 `apps/nextak/branding/*.svg`（原創向量圖），再輸出 Android 自適應圖示（`mipmap-*/ic_launcher*.png`、`mipmap-anydpi-v26/ic_launcher.xml`，含 Android 13 主題用 monochrome）、iOS `AppIcon.appiconset`（不透明）與 Windows `app_icon.ico`。需要 Python Pillow、Node.js 的 playwright（Chromium）；改圖示只改這支腳本再執行，不要手改 PNG |
| `apps/nextak/lib/l10n/` | 介面字串 ARB（`app_en.arb` 範本、`app_zh_Hant.arb` 繁中、`app_zh.arb` gen-l10n 要求的基底檔）與產生的 `app_localizations*.dart`；`flutter pub get` 依 `l10n.yaml` 自動重新產生，改 ARB 後執行 `flutter gen-l10n` 並一起提交。`lib/l10n/locale.dart` 的 `LocaleController` 保存使用者選的語言（`<App 私有資料夾>/ui/settings.json`）；`test/l10n/arb_keys_test.dart` 在 `flutter test`（CI）檢查各 ARB 的鍵與參數一致 |
| `apps/nextak/lib/map/` | 底圖清單（`basemap*.dart`）、匯入、離線下載（`offline/`） |
| `apps/nextak/lib/tak/` | TAK Server 設定頁、連線控制（`tak_controller.dart`）、聊天頁、定位來源 |
| `apps/nextak/lib/room/` | 房間：掃碼入場（`venue_api.dart`）、入場資格保存（`room_store.dart`）、自助場次（`session_api.dart`、`host_panel.dart`）、加入前檢查（`device_status.dart`）、示範場（`demo_session.dart`）、房間頁（ROOM-SERVER.md §7、§8） |
| `apps/nextak/lib/lobby/` | 場地大廳與場地管理：服務用戶端（`lobby_api.dart`）、登入狀態（`lobby_controller.dart`）、大廳頁、場地管理頁 |
| `apps/nextak/lib/mesh/` | Meshtastic 電台頁、BLE 連線（`mesh_link.dart`）、連線控制（`mesh_controller.dart`） |
| `apps/nextak/lib/settings/` | 設定頁：介面語言（跟隨系統／English／繁體中文，即時切換，ADR-017）、關於與更新 |
| `apps/nextak/lib/chat/` | 聊天來源介面與 TAK＋Mesh 合併聊天（`chat_hub.dart`）、房間聊天功能（`room_chat.dart`）、存檔（`chat_archive.dart`）、輸入列與訊息元件、照片去除拍攝資訊（`photo_privacy.dart`） |
| `apps/nextak/lib/nav/` | 導航：路線來源選擇（`routing_service.dart`）、離線道路資料下載與管理（`routing_data.dart`）、導航流程與分享（`nav_controller.dart`）、導航面板、設定頁、語音 |
| `core/nextak-route/tests/fixtures/grid.osm.pbf` | 合成 8×8 格狀道路 PBF（947 位元組，不是真實地區），Rust 與 Dart 綁定測試共用；改格式後以 `NEXTAK_WRITE_FIXTURES=1 cargo test -p nextak-route` 重新產生 |
| `third_party/meshtastic-protobufs/` | Meshtastic `.proto`（GPL-3.0，`nextak-mesh` 建置時以 protox 產生 Rust 型別，不需安裝 protoc） |
| `third_party/takpacket-sdk/dictionaries/` | TAK 封包 V2 的 zstd 字典（GPL-3.0，編進 Android／Windows 的 App） |
| `tests/fixtures/mesh/takpacket-sdk/` | V2 線上格式測試資料（`.bin` 線上封包、`.pb` 對應 protobuf） |

`rust_builder` 指向 `core/nextak-ffi` 的相對路徑寫在三個地方，搬動目錄時必須一起改：
`rust_builder/android/build.gradle`（`manifestDir`）、`rust_builder/ios/rust_lib_nextak.podspec`、`rust_builder/windows/CMakeLists.txt`。

### 4.1 共通：測試

```bash
# Rust 核心
cd core
cargo fmt --all --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# 房間伺服器（獨立 workspace，ADR-030）
cd ../services/nextak-room-server
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test
cd ../../core

# Flutter（先建主機版 Rust 函式庫，Dart 綁定測試才會執行，否則自動略過）
cargo build --release -p nextak_ffi
cd ../apps/nextak
flutter pub get
flutter analyze
flutter test
```

修改 `core/nextak-ffi/src/api/` 後，執行 `tools/frb-generate.sh` 重新產生綁定並一起提交。

### 4.2 Android（主要平台）

```bash
cd apps/nextak
flutter build apk --debug          # 產出 build/app/outputs/flutter-apk/app-debug.apk（四個 ABI；只要實機用可加 --target-platform android-arm64）
flutter run                        # 接上實機或模擬器
flutter test integration_test      # 在裝置上驗證 App 啟動與 Rust CoT 往返
```

- applicationId／namespace：`app.nextak.nextak`（**暫定**，網域與商標檢索 ROADMAP 0.9 完成後再定案；上架後不可更改）。
- minSdk／targetSdk／compileSdk：沿用 Flutter 3.50 預設（`flutter.minSdkVersion` 等），尚未另外鎖定。
- 權限：`INTERNET`（線上圖磚、離線下載、TAK Server 連線）；`ACCESS_FINE_LOCATION`、`ACCESS_COARSE_LOCATION`（自己的位置，第一次連線 TAK Server 時詢問；只要「使用 App 時允許」，不需要 `ACCESS_BACKGROUND_LOCATION`）。匯入地圖用系統檔案選擇器（Storage Access Framework），不需要儲存空間權限；選到的檔案先複製到 App 私有資料夾 `files/maps/`。MainActivity 另宣告 `SEND`（text/plain、XML、ZIP、octet-stream、SQLite）與 `VIEW`（只收 `content://` 的 XML、ZIP、SQLite；不收 `file://`，避免其他 App 讓 NexTAK 讀自己的私有檔案）intent-filter，讓其他 App 可「分享到 NexTAK」或「以 NexTAK 開啟」地圖來源與圖資包（`ShareInbox.kt` 複製到 `cacheDir/shared/`，Dart 依序匯入後刪除，MethodChannel `app.nextak/share`）。MainActivity 為 `launchMode="singleTask"`：分享時回到既有的 NexTAK，不在對方 App 的工作裡多開一個；系統回收後重建或從「最近使用」重開時不會重複匯入同一個分享。Meshtastic 電台：`BLUETOOTH_SCAN`（`neverForLocation`）、`BLUETOOTH_CONNECT`（Android 12 起），Android 11 以下用 `BLUETOOTH`、`BLUETOOTH_ADMIN` 與定位權限；`CAMERA`（掃頻道 QR code）。藍牙與相機標為非必要硬體（`uses-feature required=false`）。背景連線：`FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_LOCATION`、`FOREGROUND_SERVICE_CONNECTED_DEVICE`、`WAKE_LOCK`、`POST_NOTIFICATIONS`（Android 13 起第一次連線時詢問一次）。之後加入：USB Host。語音導航：`<queries>` 宣告 `android.intent.action.TTS_SERVICE`（Android 11 起才能找到系統 TTS 引擎），不需權限；手機沒有中文語音資料時改用英文或不發聲，到系統設定 → 文字轉語音下載。
- **語音訊息**：`RECORD_AUDIO` 只在房間聊天按下錄音時詢問與使用。
- **邀請連結**：`nextak://join` 由 `MainActivity` 接收，經 `ShareInbox` 交給房間頁，加入前一定先顯示確認畫面。
- **加入前檢查**：`DeviceStatus.kt`（channel `app.nextak/device`）只讀取定位、通知、電池最佳化與省電模式的狀態，並開啟對應的系統設定頁；不使用需要商店審查的 `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`。
- **背景連線（前景服務 `LinkService`，ADR-022）**：TAK Server 連線中（含重連中）或 Meshtastic 電台連線中時，App 啟動前景服務並在通知列顯示「NexTAK 正在背景運作」，App 進背景或鎖屏後仍持續回報位置、收發訊息；全部中斷時自動停止。服務類型依已取得的權限決定：有定位權限加 `location`，電台連線且有藍牙權限加 `connectedDevice`；兩者都沒有時不常駐（Android 14 起系統會拒絕），只在前景運作。鎖屏時以 partial wake lock 讓回報計時器照常執行。服務只能在 App 前景時啟動：在背景才開始的連線不會常駐。從「最近使用的 App」滑掉 NexTAK 會一併停止連線與服務。導航中也會啟動此服務（通知文字改為「導航中」），螢幕關閉時語音提示照常。程式：`android/app/src/main/kotlin/app/nextak/nextak/LinkService.kt`、`MainActivity.kt`（MethodChannel `app.nextak/link_service`）、`lib/background/link_service.dart`。
- **背景系統通知（ROADMAP 1.17）**：App 不在前景時，隊友的緊急求救、電子圍籬進出與聊天訊息發成系統通知；三個通知頻道「緊急警報」（高重要性、震動）、「電子圍籬警報」（高重要性）、「聊天訊息」（預設），使用者可在系統設定 → 應用程式 → NexTAK → 通知分別關閉。沿用 `POST_NOTIFICATIONS` 權限（第一次連線時詢問；未允許則不發通知，App 內提示照常）。同一隊友的警報、同一個對話只佔一則通知；警報取消或過期時收回，回到 App 時收回聊天通知；鎖定畫面只顯示通知種類，不顯示聊天內容、呼號與圍籬名稱。程式：`android/app/src/main/kotlin/app/nextak/nextak/AlertNotifications.kt`、`MainActivity.kt`（MethodChannel `app.nextak/alerts`）、`lib/background/alerts.dart`。iOS、Windows 不發（PLATFORM-GAPS IOS-18、WIN-20）。
- 介面語言（ADR-017）：`res/xml/locales_config.xml`（`en`、`zh-Hant`）由 `AndroidManifest.xml` 的 `android:localeConfig` 引用；Android 13 起可在系統設定 → 應用程式 → NexTAK → 語言 單獨選語言，App 內「跟隨系統」會跟著它。Android 12 以下只能用 App 內設定或整機語言。新增語言時同步更新 ARB、此檔與 iOS `CFBundleLocalizations`。
- **省電設定（實機必做）**：部分廠牌（例如小米、華為、OPPO、vivo、三星）會在背景強制停止前景服務。測試前把 NexTAK 的電池設定改為「不限制」或「不最佳化」（設定 → 應用程式 → NexTAK → 電池），三星另需從「深度睡眠應用程式」移除。耗電：GPS 持續定位（每 10 秒回報 TAK Server、60 秒回報 Mesh）加上 wake lock，量測結果待實機補上。
- 簽署：正式版由 CI 以發佈金鑰簽署（§4.6）；金鑰只存在 GitHub Secrets 與產品負責人的備份，不進倉庫。本機 `flutter build apk --release` 沒有設定 `NEXTAK_KEYSTORE_BASE64`、`NEXTAK_KEYSTORE_PASSWORD` 環境變數時改用 debug 金鑰，只能自己測試，**不可發佈**，也無法透過 App 內更新升級。
- App 內更新（ADR-024）：`REQUEST_INSTALL_PACKAGES`（下載的新版 APK 交給系統安裝程式；第一次更新時系統會要求使用者允許「安裝不明應用程式」）；`FileProvider`（`.UpdateFileProvider`，authority `app.nextak.nextak.updates`，只開放 `cacheDir/updates/`，`res/xml/update_paths.xml`）。程式：`lib/update/`、`android/app/src/main/kotlin/app/nextak/nextak/UpdateInstaller.kt`（MethodChannel `app.nextak/updater`）。

### 4.3 iOS

需要 macOS ＋ Xcode。目前只驗證「不簽署建置」，尚未在實機執行。

```bash
cd apps/nextak
flutter build ios --debug --no-codesign
```

- Bundle ID：`app.nextak.nextak`（暫定）。顯示名稱 `NexTAK`。
- 最低 iOS 版本：**15.5**（maplibre_gl 透過 Swift Package Manager 引入的 `maplibre-gl` 要求 15.5 以上；Flutter 模板預設 15.0）。
- Rust target：`aarch64-apple-ios`、`aarch64-apple-ios-sim`（Cargokit 透過 CocoaPods 腳本自動編譯）。
- 定位用途說明：`Info.plist` 的 `NSLocationWhenInUseUsageDescription`（連線 TAK Server 時回報位置）；`NSBluetoothAlwaysUsageDescription`、`NSCameraUsageDescription`（藍牙、QR 掃描與拍照標記）、`NSPhotoLibraryUsageDescription`（拍照標記從相簿選照片；iOS 建置不含 Meshtastic 協定，Mesh 頁顯示不支援，見 PLATFORM-GAPS IOS-08）。
- 介面語言：`Info.plist` 的 `CFBundleLocalizations`（`en`、`zh-Hant`），iOS 設定 → NexTAK → 語言 可單獨選語言，App 內「跟隨系統」會跟著它（ADR-017）。
- 待加入：Background Modes（`bluetooth-central`、`location`）、AccessorySetupKit、Multicast networking entitlement（見 PLATFORM-GAPS.md）。
- 簽署：需要 Apple Developer 帳號（待決）。

### 4.4 Windows

需要 Windows ＋ Visual Studio 2022（「使用 C++ 的桌面開發」工作負載）＋ Rust（`x86_64-pc-windows-msvc`）。

```powershell
cd apps\nextak
flutter build windows --debug
```

- 地圖：maplibre_gl 不支援 Windows，目前顯示替代畫面（PLATFORM-GAPS WIN-04）；底圖清單與匯入可用，但看不到地圖、也不能下載 OpenFreeMap 離線區域（WIN-09）。
- 視窗標題 `NexTAK`。

### 4.5 CI（GitHub Actions）

設定檔：`.github/workflows/ci.yml`。觸發：所有 PR、推送到 `main`、手動執行。

| Job | 執行環境 | 內容 |
|---|---|---|
| `rust` | ubuntu-latest | `core/` 與 `services/nextak-room-server/`：fmt、clippy（警告即失敗）、`cargo test` |
| `flutter` | ubuntu-latest | 建主機版 Rust 核心 → `dart format` 檢查、`flutter analyze`、`flutter test`（含 Dart↔Rust 綁定測試） |
| `android` | ubuntu-latest | 先刪除 runner 上用不到的 SDK 釋出磁碟（否則四個 ABI 的 Rust 除錯版會塞滿磁碟），再 `flutter build apk --debug --target-platform android-arm64`，APK 以 artifact 保存 14 天 |
| `windows` | windows-latest | 以 `git clone` 安裝 Flutter（映像缺 unzip，無法用 flutter-action），再 `flutter build windows --debug` |
| `ios` | macos-latest | `flutter build ios --debug --no-codesign`。**PR 上不執行**，只在推送 `main` 與手動執行（Actions → CI → Run workflow）時建置 |

推送 `main` 時只跑 `ios`：其他 job 已在 PR 上對同一個 commit 跑過（main 以快轉合併），不重跑以節省 Actions 用量；需要時可手動執行整套。

另一個設定檔 `.github/workflows/release.yml`（Release）：`main` 上的 `apps/nextak/pubspec.yaml` 改變時，或手動執行時，建置並發佈正式版，見 §4.6。

Android 相關 job 以 `actions/setup-java` 的 `cache: gradle` 快取 Gradle 相依；Release 建置 APK 失敗時等 90 秒重試（最多三次），因為 Maven Central 偶爾回 HTTP 429。另外 Android job 會把 `tools/ci/maven-mirror.init.gradle` 複製到 `~/.gradle/init.d/`，把 Google 提供的 Maven Central 鏡像（`maven-central.storage-download.googleapis.com/maven2`）排在所有套件來源最前面，先從鏡像下載（v0.2.12 在三次重試後仍被 429 擋下）。本機建置不需要；本機也被限流時可用 `--init-script tools/ci/maven-mirror.init.gradle`。

2026-12-14 起 `ios` 不在 PR 上執行：GitHub macOS runner 容量不足，PR 的 iOS 建置連續兩次排隊 15 分鐘後被取消、讓 PR 顯示失敗。代價是 iOS 建置問題要到合併進 `main` 後才會發現；需要時可在 PR 分支手動觸發。

注意：私有倉庫的 macOS runner 以 10 倍計費、Windows 以 2 倍計費。若 Actions 額度不足，可把 `ios`、`windows` 改為只在 `main` 與手動觸發時執行。

### 4.6 正式版發佈與 App 內更新（ADR-024）

**流程**：在 PR 裡把 `apps/nextak/pubspec.yaml` 的版本號改大，並在 `CHANGELOG.md` 加一段 `## [新版本] - 日期`（就是發佈說明）→ PR 合併進 `main` → Release workflow 自動：

1. 檢查版本號格式 `主.次.修+build`，build 必須等於 `主×1000000＋次×1000＋修`（例如 `0.2.0+2000`、`1.4.12+1004012`），新版本必須大於目前最新的 Release；tag `v<版本>` 已存在時略過（只改 pubspec 其他內容不會重複發佈）。
2. 用發佈金鑰建置 `flutter build apk --release --target-platform android-arm64`，以 `apksigner` 確認不是 debug 金鑰。
3. 建立 GitHub Release `v<版本>`（指向該次 commit，也就是 GPL 要求的原始碼對應，§7.2），附檔 `nextak-<版本>-arm64-v8a.apk` 與 `nextak-<版本>-arm64-v8a.apk.sha256`。

versionCode 由版本號推算，所以新版本一定比舊版大，Android 不會拒絕升級。

**App 端**：
- 啟動時（設定可關閉）向 `https://api.github.com/repos/MAO-96/NexTAK/releases/latest` 查詢一次（未登入，每個 IP 每小時 60 次上限，足夠）；離線或失敗不提示。有新版時跳出提示，顯示更新內容。只看正式版，不看 draft、prerelease。
- 主畫面底部「更多」→「關於與更新」（或「更多」→「設定」→「關於與更新」）：版本、手動檢查、下載進度、自動檢查開關、開放原始碼授權頁。有新版時「更多」與「關於與更新」出現紅點。
- 下載到 App 快取的 `updates/`，大小與 GitHub 的 `sha256:` 摘要（沒有時讀 `.sha256` 附檔）必須相符；兩者都沒有就不安裝。
- 交給系統前 Android 端再檢查：SHA-256、套件名稱 `app.nextak.nextak`、versionCode 比目前大、簽章憑證與目前安裝的 App 相同。全部通過才開啟系統安裝畫面。
- 第一次更新時 Android 會開啟「安裝不明應用程式」設定，使用者允許 NexTAK 後回到 App 再按「安裝」。

**發佈金鑰（產品負責人做一次）**：

金鑰一旦遺失或更換，所有已安裝的使用者都要解除安裝重裝（資料會清除），所以務必備份。

1. 在自己的電腦產生 PKCS12 金鑰，別名必須是 `nextak`、金鑰密碼與 keystore 密碼相同。Windows PowerShell，有 Android Studio 時：
   ```powershell
   cd $HOME\Documents
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -storetype PKCS12 -keystore nextak-release.p12 -alias nextak -keyalg RSA -keysize 4096 -validity 36500 -dname "CN=NexTAK Release"
   ```
   會詢問兩次密碼（建議 20 字以上英數）。沒有 Android Studio 但有 Git for Windows 時，可用 OpenSSL：
   ```powershell
   cd $HOME\Documents
   $openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
   & $openssl req -x509 -newkey rsa:4096 -sha256 -days 36500 -nodes -subj "/CN=NexTAK Release" -keyout nextak-key.pem -out nextak-cert.pem
   & $openssl pkcs12 -export -name nextak -inkey nextak-key.pem -in nextak-cert.pem -out nextak-release.p12
   Remove-Item nextak-key.pem
   ```
2. 把 keystore 轉成 Base64 並複製到剪貼簿：
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\nextak-release.p12")) | Set-Clipboard
   ```
3. GitHub 倉庫 → Settings → Secrets and variables → Actions → New repository secret，新增兩個：
   - `NEXTAK_KEYSTORE_BASE64`：貼上剪貼簿內容。
   - `NEXTAK_KEYSTORE_PASSWORD`：上面設定的密碼。
4. 把 `nextak-release.p12` 與密碼備份到安全的地方（例如密碼管理器加上離線隨身碟），不要放進倉庫或雲端共用資料夾。
5. 若 Release workflow 因為尚未設定金鑰而失敗：設定後到 Actions → Release → Run workflow（分支選 `main`）重新執行。

**從測試版改用正式版**：之前從 Actions artifact 下載的 debug APK 與正式版簽章不同，Android 不允許直接覆蓋。第一次要先解除安裝 NexTAK（設定、匯入的地圖與憑證會清除），再從 Releases 頁安裝正式版；之後都可以在 App 內更新。App 偵測到簽章不同時會顯示這段說明。

**限制**：只發佈 arm64 APK（32 位元或 x86 裝置會顯示「沒有適用這台裝置的安裝檔」）；iOS、Windows 沒有 App 內更新（PLATFORM-GAPS IOS-15、WIN-14）。

## 5. TAK 測試床

目的：以官方 TAK Server 與 ATAK 實機驗證 CoT 互通（AC-05）。完整步驟見 `services/testbed/README.md`。

| 元件 | 取得方式 | 版本 | 狀態 |
|---|---|---|---|
| 官方 TAK Server 5.x（Docker） | tak.gov 帳號下載 `takserver-docker-*.zip` | 待定 | 尚未架設（備用；目前改用下方既有伺服器） |
| OpenTAKServer 或 FreeTAKServer | GitHub／GHCR | 待定 | 尚未架設（選用） |
| ATAK-CIV | Google Play | 待確認 | 產品負責人的 Android 手機已安裝並連上測試伺服器（SSL 8090） |
| 官方 TAK Server（產品負責人既有，DigitalOcean VPS） | 既有伺服器，不另架設；對外開放 TCP 443、1935、8089、8090、8443、8444、8554 | 5.7-RELEASE-43 | 已連線測試（2026-12-14，8089、8090 TLS，伺服器名稱比對通過）；測試沿用產品負責人個人憑證（決定不另發），憑證檔只放在測試電腦 |
| `cot_smoke` 冒煙測試工具 | 本倉庫 `core/nextak-tak/examples/cot_smoke.rs`；Windows 版由 CI 產出 artifact `cot_smoke-windows-x64` | 0.1.0 | 明文 TCP：已驗證（2026-12-13，本機假伺服器）；TLS ＋ 用戶端 `.p12`：已驗證（2026-12-13，本機 OpenSSL `s_server` 要求用戶端憑證、RC2 加密的 legacy `.p12`） |
| iTAK | App Store | 待定 | 第二輪 |
| WinTAK | tak.gov | 待定 | 第二輪 |

`cot_smoke` TLS 用法：`--cert <使用者.p12> --ca <truststore.p12 或 PEM>`，密碼放環境變數 `NEXTAK_CERT_PASS`（truststore 不同密碼時用 `NEXTAK_CA_PASS`）；伺服器憑證名稱不符時用 `--server-name` 或 `--no-verify-hostname`。詳見 `services/testbed/README.md` §3A。

連接埠：8087（明文 TCP，僅測試網路）、8089（TLS 串流）、8443（REST／Marti API、管理介面）、8446（憑證註冊）、8090（TAK Server 預設為 QUIC，可設成 TLS 串流；產品負責人的伺服器 8090 為 TLS 串流，2026-12-14 實測）。

TAK Server 的設定範本、腳本與 Docker 設定可以提交到 `services/testbed/`（ADR-014，保留原著作權聲明並記入 §7）；測試用憑證只在測試機產生，不提交。

### 5.5 NexTAK App 連線 TAK Server（ROADMAP 0.4）

主畫面底部「連線」（或點上方狀態列）→「TAK Server」進入設定頁；也可從「更多」→「設定」→「連線」進入（ADR-026）。

1. **取得連線資料**：向 TAK Server 管理者索取連線資料包（`.zip`，內含 `.pref` 設定、truststore `.p12`、使用者 `.p12`），或分別取得使用者 `.p12`、伺服器 CA（truststore `.p12` 或 `.pem`）與密碼。資料包只在手機上匯入，不提交到倉庫（AGENTS.md §5）。
2. **匯入**：按「匯入資料包」，App 讀出 `connectString0`（`主機:埠:ssl`）並帶入位址與埠，CA 與使用者憑證以資料包內的密碼開啟；密碼不對時會詢問。也可手動輸入位址、埠，再分別按使用者憑證與 CA 旁的匯入鈕。
3. **呼號、隊伍顏色、職務**：輸入自己的呼號（ATAK 地圖上顯示的名稱），選隊伍顏色與職務（與同隊使用相同顏色；TAK Server 與 Mesh 共用）。uid 由 App 第一次使用時產生（`NEXTAK-` 加 16 位十六進位），之後固定。
4. **比對伺服器名稱**：預設關閉，因為 TAK Server 憑證常只有 IP 或主機名；關閉時仍驗證伺服器憑證是由匯入的 CA 簽發。憑證名稱與輸入的位址一致時建議開啟。
5. **連線**：按「連線」，第一次會詢問定位權限。連上後狀態顯示「已連線」與伺服器版本；斷線自動重連（2 秒起指數退避，最長 60 秒），斷線期間送出的聊天排隊、重連後送出。
6. **位置與聊天**：自己的位置每 10 秒送一次（stale 2 分鐘），帶自己選的隊伍色與職務（預設 Cyan、Team Member）、`takv`、`uid Droid`、移動方向與速度，ATAK 會把 NexTAK 列為使用者（聯絡人清單、可私訊），不是一般標記；他人位置（以對方的隊伍色畫，沒有隊伍資訊時為藍綠色）與標記（依敵我：友軍藍、敵軍紅、中立綠、不明黃，ATAK 的點標記橘色）畫在地圖上，點一下顯示呼號與隊伍職務或備註，過期 30 秒後移除；收到 `t-x-d-d` 刪除事件時移除。底部「聊天」：「所有聊天室」與各聯絡人的私訊，未讀數顯示在圖示上。
7. **放標記**：長按地圖 →「在這裡放標記」，輸入名稱、選友軍／敵軍／中立／不明、可加備註。標記存在手機，並送給所有已連線的 TAK Server 與 Mesh（Mesh 只有 TAK V2 網路）；沒連線時先存著，連上後自動補送。點自己的標記可編輯、導航過去或刪除（刪除時隊友地圖上的也會移除）。

資料存放（App 私有，解除安裝即刪除）：

| 內容 | 位置 |
|---|---|
| 伺服器位址、埠、TLS、呼號、隊伍顏色、職務 | `<ApplicationSupport>/tak/server.json` |
| uid | `<ApplicationSupport>/tak/uid` |
| 自己放的標記 | `<ApplicationSupport>/markers/markers.json` |
| 標記照片（ROADMAP 1.13） | `<ApplicationSupport>/markers/photos/<uid 的 base64url>.<副檔名>`（只存在本機；資料包匯出時一併打包） |
| 繪圖（ROADMAP 1.14） | `<ApplicationSupport>/shapes/shapes.json`（自己畫的圖形；隊友的圖形只在記憶體，過期 5 分鐘後移除） |
| 範圍環（ROADMAP 1.15） | `<ApplicationSupport>/shapes/range_rings.json`（只在本機，不分享） |
| 規劃路線（ROADMAP 1.18） | `<ApplicationSupport>/routes/plans.json`（自己規劃與資料包匯入的路線；清除本機資料時刪除） |
| 行動後檢討記錄（ROADMAP 1.21） | `<ApplicationSupport>/aar/<id>.jsonl`（JSON Lines，第一行為標頭；只在本機，清除本機資料時刪除） |
| 傷患回報（ROADMAP 1.2） | `<ApplicationSupport>/casualty/casualties.json`（自己的傷患與 9-Line，以標準文字保存）、`casualty/settings.json`（時區、平時版、第 2 行預設值） |
| 地圖顯示設定：過期單位保留時間（ROADMAP 1.8）、座標格式（ROADMAP 1.9） | `<ApplicationSupport>/ui/display.json` |
| 自己的移動軌跡與軌跡設定（ROADMAP 1.7；隊友軌跡不存檔） | `<ApplicationSupport>/tracks/self.json`、`prefs.json` |
| 電子圍籬（ROADMAP 1.11） | `<ApplicationSupport>/geofences/geofences.json` |
| 使用者憑證、伺服器 CA | `<ApplicationSupport>/tak/client.p12`、`ca.p12` |
| 房間場次、場地與上次呼號（ROADMAP 2.7） | `<ApplicationSupport>/room/room.json`；入場資格與裝置秘密存系統安全儲存區 |
| 大廳位址（ROADMAP 2.8） | `<ApplicationSupport>/room/lobby.json`；登入權杖存系統安全儲存區 |
| 聊天紀錄與附件（ROADMAP 2.10） | `<ApplicationSupport>/chat/`（每個連線或場次一個 JSON，附件在 `media/`）；離開場次時刪除該場次的紀錄與附件。場次金鑰與邀請碼存系統安全儲存區 |
| 憑證密碼 | 系統安全儲存區（flutter_secure_storage：Android Keystore 加密、iOS Keychain、Windows DPAPI） |

目前限制（Phase 0.4）：只支援 XML 串流（不升級 TAK Protocol v1 protobuf，#3）；不支援以帳密向 8446 註冊換發憑證（#6，資料包要求註冊時 App 會提示改索取含 `.p12` 的資料包）；不支援 QUIC（資料包指定 QUIC 時改用 TLS 串流）；伺服器 CA 必須匯入（不使用系統信任的公開 CA）；Android 背景與鎖屏時靠前景服務持續回報（§4.2），iOS、Windows 只在前景（IOS-05、WIN-12）；聊天只支援「所有聊天室」與私訊，隊伍聊天室（例如 Cyan）尚未支援；圖形（線、多邊形、圓）尚未支援；只能編輯自己放的標記，不能修改別人的標記。明文 TCP（例如 8087）只能在測試網路使用。

### 5.1 Meshtastic 電台連線與測試（ROADMAP 0.6，ADR-013）

主畫面底部「連線」→「Meshtastic 電台」進入設定頁（Android、Windows；iOS 版不含，IOS-08）。

1. **準備電台**：韌體 **2.8.0 以上**送 TAK 封包 V2（埠 78），2.7 以下送 V1（埠 72）；NexTAK 依握手取得的韌體版本自動選擇，網路上聽到 V1 封包時位置與聊天另送一份 V1。韌體用官方 Web Flasher 刷，NexTAK 不提供刷機。
2. **中斷其他 App**：一台電台同時只接受一個藍牙 App，先在 Meshtastic App 中斷連線（或關閉其藍牙）。
3. **搜尋與連線**：按「搜尋電台」，App 詢問藍牙權限，列出廣播 Meshtastic 服務的電台；點選後連線、要求 MTU 512、讀取電台設定與節點資料庫。成功後狀態為「已連線」，顯示韌體、TAK 封包版本、調變預設值與主頻道。App 記住這台電台，下次啟動自動重連；手動「中斷連線」後不再自動重連。斷線時 5 秒起指數退避重連（最長 60 秒）。
4. **區域**：新電台區域為 `UNSET` 時不會發射，頁面以紅字提示並提供下拉選單（韌體支援的全部區域，不依國家限制）。
5. **加入頻道**：「加入頻道」→ 掃 QR code、從圖片讀取 QR code，或貼上 `https://meshtastic.org/e/#…` 網址。確認畫面列出頻道名稱、網址的 LoRa 區域與調變預設值，以及預設公開金鑰警告。「取代」把電台 8 個頻道與 LoRa 設定改成網址內容（網址沒有區域時保留電台現有區域）；「加入為次要頻道」放進空的次要頻道位置，不改 LoRa 設定。寫入後電台可能重新開機，App 會自動重連。
6. **分享頻道**：「分享頻道」顯示目前頻道的網址與 QR code（含金鑰），可給 Meshtastic App 使用者掃描。
7. **電台名稱**：「把電台名稱設成我的呼號」設定長名稱＝呼號、短名稱＝呼號前 4 個英數字。
8. **電台角色與廣播間隔**：「電台角色」可選一般（`CLIENT`，預設）、一般不轉發（`CLIENT_MUTE`）、TAK（`TAK`，有 ATAK 隊友時）、TAK 追蹤器（`TAK_TRACKER`，車輛或無人值守信標）；選 TAK 類角色時一併把 TAK 頁的隊伍顏色與職務寫入電台的 TAK 模組。電台套用角色後會重新開機，App 自動重新握手。電台原本是選單以外的角色時照樣顯示，不會被改掉。「位置廣播間隔」可選 30 秒、1、2、5、10 分鐘（預設 1 分鐘），連線中立即生效；間隔越短越佔用頻道與耗電。
9. **位置與聊天**：自己的位置依廣播間隔送出（預設 60 秒，有效期限 5 分鐘），送到主頻道；收到的 TAK 位置（人員）與標記畫在地圖上，與 TAK Server 收到的同 uid 合併。聊天圖示為 TAK Server 與 Mesh 合併的聊天，送出時經所有已連線的來源送出同一則訊息（同一訊息 id，對方只顯示一次）；Meshtastic App 使用者在頻道打的一般文字也會顯示（寄件者為 `!` 加節點編號）。uid、呼號、隊伍顏色與職務沿用 TAK Server 頁的設定。

資料存放：上次連線的電台記在 `<ApplicationSupport>/mesh/radio.json`（裝置 id、名稱、是否自動重連）；位置廣播間隔記在 `<ApplicationSupport>/mesh/prefs.json`；電台角色只存在電台上；頻道金鑰只存在電台上，App 不另外保存。

目前限制（Phase 0.6 第一版）：只支援 BLE（USB 序列與 Wi-Fi／TCP 尚未做）；Android 背景與鎖屏時靠前景服務維持藍牙連線（§4.2）；TAK 資料固定走主頻道（索引 0）；收送只有位置、GeoChat，收到的 V2 標記只顯示位置（圖形、路線、9-Line、緊急求救尚未處理），V2 分段封包（`0xFE`）略過並計入「無法解讀」；回覆 Meshtastic App 使用者的私訊以 TAK 私訊送出，對方的 Meshtastic App 看不到（可讀文字副本為 Phase 0.6.6）；NexTAK 私有埠 256 尚未使用。

**實機驗收步驟**（AC-04、AC-17，結果填入 TAK-COMPATIBILITY.md §4 與 TEST-PLAN.md）：

1. 準備至少 2 台電台（韌體 2.8 以上；另留 1 台可刷 2.7 以測 V1）。區域設 `TW`，建立**非預設金鑰**的測試頻道（頻道網址含金鑰，不提交到倉庫）。
2. A：Android 手機只裝 NexTAK，依上面步驟連線並掃 QR 加入頻道。
3. B：ATAK 測試手機裝 Meshtastic App 2.8，開啟 App 的本機 TAK 伺服器並把 Data Package 匯入 ATAK，電台角色設 `TAK`；確認雙方地圖互相看到位置、All Chat Rooms 與私訊雙向。
4. C：第二台 NexTAK（NexTAK 之間，AC-04）；V1：電台改刷 2.7 再測一次位置與聊天。
5. 錄封包：去識別化後放 `tests/fixtures/mesh/`（AGENTS.md §5）。

可讀文字副本（ADR-015，Phase 0.6.6）另需一支**只裝 Meshtastic App** 的手機加入同一頻道，確認全關時看不到內容、開啟後收到文字（AC-18）。

### 5.2 MeshCore 與 Reticulum 測試環境（計畫，ADR-015）

尚未建立；Phase 2 照做並回填結果。設計見 `docs/COMMS.md`。

**MeshCore**

1. 至少 2 台電台刷 **MeshCore BLE Companion** 韌體（官方 Web Flasher `flasher.meshcore.io`），另 1 台刷 USB Serial Companion 測 USB。頻率依台灣法規設定（實作前查證並寫入本節）。
2. 建一個**私人頻道**（隨機金鑰），以 `meshcore://channel/add` QR 分享給各裝置；金鑰不提交到倉庫。
3. 裝置分工：A、B 兩台 NexTAK（測 NexTAK 之間的頻道資料封包，data type `0xFF00`）；C 一支只裝 MeshCore 官方 App 的手機（測隔離與可讀文字副本，TAK-COMPATIBILITY #26）。

**Reticulum**

1. 至少 2 台電台刷 **RNode 韌體**（GPL-3.0，用官方 RNode 刷機工具；NexTAK 不提供刷機也不散布韌體）。其中 1 台支援 BLE 以測 iOS。
2. 一台 Linux 測試機跑 官方 Python 實作 `rnsd` 與 `lxmd`（**只用來做互通對測**，不進 NexTAK 建置；Reticulum License 見 COMMS.md §7.2），提供 TCP 介面與傳遞節點。
3. 裝置分工：A、B 兩台 NexTAK（RNode USB、BLE、區網、TCP 各測一次）；C 一支裝 Columba（MPL-2.0，Google Play 搶先體驗版或 GitHub 發布頁）或 Sideband 的手機（測 LXMF 互通與可讀文字副本，TAK-COMPATIBILITY #27）。
4. 測 AC-19：Android 終端設定、Windows 閘道（2 台 RNode＋網路線）、參數指紋、拔網路後切 LoRa、無線電靜默（以 SDR 或另一台 RNode 監聽確認零發射）。
5. Rust 實作選型（ROADMAP 2.3.1）的結果填入 §7。

封包錄製與去識別化照 §5.1 第 4 點，放 `tests/fixtures/meshcore/`、`tests/fixtures/rns/`。

### 5.3 類比對講機測試環境（計畫，ADR-016）

尚未建立；Phase 2.4 照做並回填結果。設計見 `docs/COMMS.md` §8。

1. **執照**：App 本身不設限（COMMS.md §8.5），但我們自己的測試要合法：對空發射須由持業餘無線電執照者以其呼號進行，且業餘頻段上不測加密（台灣業餘無線電管理辦法第 6、42 條）；加密與 TAK 二進位測試以假負載（dummy load）加衰減器接線進行，不對空發射。
2. 硬體：BTECH UV-PRO 1 台（測藍牙 KISS TNC）；一般對講機（如 UV-5R）1 台＋ Digirig（或同類 USB 音效卡加序列埠 PTT 的音源線）；另一支手機裝 APRSdroid 對測。
3. 一台 Linux 測試機跑 Dire Wolf（GPL-2.0-or-later）做軟體 TNC 與側錄解碼，用來驗證 NexTAK 送出的封包格式、確認 APRS 副本格式正確、加密開關確實生效（AC-21）。
4. 軟體數據機的解碼率以 Dire Wolf 提供的 APRS 測試音檔驗證，結果填入本節。
5. 封包錄製去識別化（改寫呼號與座標）後放 `tests/fixtures/radio/`。

### 5.4 雲端場次、影像與手錶測試環境（計畫，ADR-018、ADR-019、ADR-020）

只有計畫，尚未建立；開工時（ROADMAP 2.5 起）依實際步驟改寫本節，並把狀態改為已驗證。

- **場次中繼**：Linux 主機或 VPS（建議 2 核 4 GB 起）以 `docker compose` 跑 NexTAK Server（場次中繼模式）、PostgreSQL、S3 相容物件儲存（開發用 MinIO 或本機磁碟）；TLS 憑證用 Let's Encrypt；網域待定（CLOUD.md §11）。官方雲端放日本（Mao 2026-12-14），供應商待選。TAK 相容場次另開 8089、8446。可與既有 TAK Server VPS 分開，避免互相影響。
- **計費**：開發只用金流商的測試模式；Google Play 與 App Store 用各自的沙盒測試帳號。任何金鑰、Webhook 密鑰不得提交（SECURITY §1）。
- **影像中繼**：同一台主機加 MediaMTX 容器；開放 RTMP（1935）、RTSP（8554）、SRT（8890/udp）、WebRTC（8889 與 UDP）；DJI Fly 或 DJI Pilot 2 推流到 `rtmp://<主機>/<路徑>`；區網測試則推到 NexTAK 手機或筆電的內建接收端（埠待實作時定）。實際可推流機型實測後記錄。
- **網頁指揮所**：Flutter Web 建置（`flutter build web`）或 TypeScript 前端，由 NexTAK Server 提供靜態檔。
- **Wear OS**：Android Studio＋Wear OS 模擬器或實機（Wear OS 4 以上）。
- **Apple Watch**：Xcode＋watchOS 模擬器，實機需 Apple Developer 帳號。
- **Garmin**：Connect IQ SDK＋模擬器；SDK 授權條款查核（ROADMAP 0.9）。

### 5.6 演練「倒地與救援」（ADR-025）

不需額外伺服器：事件經已連線的 TAK Server 與 Meshtastic 電台（TAK V2 網路）傳送；兩者都沒連線時只在本機運作。

1. **建立**：裁判在主畫面「更多」→「演練」→「建立演練（我是裁判）」→ 名稱、救援時間（15 秒～5 分鐘）、倒地後判定陣亡（不限時或 2～30 分鐘）。App 產生裁判金鑰（Ed25519），私鑰只存在這台裝置；頁面顯示加入演練的 QR code（內含演練代碼、兩個時間與裁判公鑰）。
2. **加入**：隊員在「演練」→「掃描加入演練」掃裁判的 QR code。掃描者不會取得裁判權限。
3. **倒地**：隊員按「我倒地了」並確認，或裁判在隊員清單選「判定倒地」。倒地後整個畫面被蓋住，顯示救援 QR code（每次倒地重新產生代碼，不廣播）與陣亡倒數；重開 App 仍維持倒地。
4. **救援**：隊友在「演練」→「掃描救援隊友」掃倒地者的 QR code，倒地者進入「救援中」，經過救援時間恢復行動。不檢查距離（Mao 2026-12-17 決定）。救援者沒看到對方進入救援中時每 10 秒重送，最多 3 次。
5. **陣亡**：設定了陣亡時間時，倒地超過時間（救援中不計）判定陣亡；之後只有裁判能按「恢復行動」。裁判也可隨時「判定陣亡」。
6. **紀錄**：「演練」頁列出最近 200 筆事件（誰、對誰、什麼），供裁判事後檢查。

7. **任務模式**（ADR-028）：裁判在「演練」頁「任務」區按「新增目標」→ 名稱（例如「機密資料」「抓到目標人物」）與分數；點目標顯示全螢幕 QR code，截圖列印後放到現場（抓人任務交給被抓的人帶著）。按「開始任務」選時限（10 分鐘～3 小時），可按「結束任務」提前結束；開始新任務會清除得分。隊員找到目標後按「掃描任務目標」送出申請，裁判裝置（需在線）確認後才得分，每個目標由最先合格的申請者取得；倒地、陣亡、任務未開始或已結束時不能取得。得分與取得紀錄顯示在「任務」區，等待確認的申請也會列出。

資料存放：`<ApplicationSupport>/exercise/exercise.json`（演練設定、自己的狀態、倒地代碼、任務時間、目標與得分；裁判裝置另存裁判私鑰與目標清單）。「離開演練」會刪除此檔。

目前限制：沒有中央伺服器，作弊防護是「倒地者自己不能恢復、代碼每次倒地更新、裁判判定以簽章防偽造與重播」，無法防止改過的 App；Meshtastic V1 網路不送演練事件；ATAK 看不到倒地狀態（TAK-COMPATIBILITY #38）。

**實機驗收步驟**（AC-31）：3 台 Android（裁判 A、隊員 B、C），先都連上同一個 TAK Server 測一次，再全部只連 Mesh 測一次：A 建立演練（救援 30 秒、陣亡 2 分鐘）→ B、C 掃描加入 → B 按「我倒地了」→ A、C 地圖上 B 的名稱後出現「倒地」→ C 掃 B 的 QR code → 30 秒後 B 恢復 → B 再倒地且無人救援 → 2 分鐘後陣亡 → C 掃舊 QR code 無效 → A 判定恢復 → B 恢復；強制關閉 B 的 App 重開狀態仍在；結果記入 TEST-PLAN。

### 5.7 緊急求救（ADR-027）

不需額外設定：警報經已連線的 TAK Server 與 Meshtastic 電台（TAK V2 網路）傳送。

1. **發出**：主畫面「更多」→「緊急求救」→ 長按「911 求救」「接觸敵情」或「全員集合」（點一下不會送出）。狀態列出現紅色膠囊；之後每 30 秒以目前位置重送，強制關閉重開仍持續。
2. **取消**：同一頁按「取消求救」，共送兩次取消；當時沒有連線時，連上後補送。頁面顯示「沒有送到任何網路」時，表示連線中的 Mesh 不是 TAK（V2）網路。
3. **接收**：隊友（NexTAK 或 ATAK）的警報在地圖畫紅色大圓點，畫面上方紅色橫幅（點一下移到位置），並震動一次；2 分鐘沒再收到或對方取消時移除；在頁面按「關閉」後，同一警報的重送不再跳出（對方改種類才會）。對方沒有定位時只列在清單。

資料存放：`<ApplicationSupport>/emergency/emergency.json`（自己啟動中的警報種類與最後位置）。

目前限制：App 在背景時不跳系統通知；沒有警報音；Meshtastic V1 網路不送。

**實機驗收步驟**（AC-33）：NexTAK A、NexTAK B、ATAK C 連同一個 TAK Server：A 長按「911 求救」→ B 地圖紅點、橫幅、震動；C 顯示 911 警報 → A 移動 50 公尺，30 秒內 B、C 位置更新 → A 取消 → B、C 警報消失 → C 發出 ATAK 911 → A、B 顯示；C 取消 → 消失。再只用 Mesh（A、B）重做 A 的部分。結果記入 TEST-PLAN。

### 5.8 清除本機資料（ROADMAP 1.6）

不需額外設定。手機遺失、借出或交給下一位使用者前使用。

1. 主畫面「更多」→「設定」→「清除本機資料」。
2. 選擇是否「同時刪除地圖與道路資料」（預設保留匯入的圖資、離線地圖區域與離線道路資料）。
3. 按「清除並關閉 App」→ 第一次確認 →「長按清除」（點一下不會清除）。
4. App 先中斷 TAK Server 與 Mesh 連線，再刪除：系統安全儲存內的所有密碼、`<ApplicationSupport>/` 下除了 `maps/`、`routing/` 與地圖引擎離線資料庫（`mbgl-*`）以外的全部資料（含 `tak/` 憑證與裝置 ID、`mesh/`、`markers/`、`exercise/`、`emergency/`、`nav/`、`ui/`、`update/`），以及 App 快取與暫存資料夾（iOS 的 `tmp/`，檔案選擇器的複本），刪檔後立即結束 App（刪檔到結束之間不讓其他功能寫回檔案）。勾選含地圖時，Android 改用系統「清除儲存空間」（`ActivityManager.clearApplicationUserData`，MethodChannel `app.nextak/wipe`），連同地圖一併刪除，系統結束 App。
5. 清除後重開 App：沒有 TAK Server 設定、裝置 ID 是新的。

資料夾名稱集中在 `lib/settings/wipe.dart` 的 `AppDataDirs`；新增功能資料夾時加在那裡，未列入的資料夾在清除時也會被刪除（只保留地圖類）。

目前限制：聊天紀錄本來就不存檔；已送出的資料無法收回；與電台的系統藍牙配對需手動移除；還沒有「不解鎖快速清除」手勢與遠端清除。

**實機驗收步驟**（AC-36）：連上 TAK Server、配對 Mesh 電台、放 2 個標記、下載一塊離線地圖 → 清除（保留地圖）→ App 關閉 → 重開：TAK Server 未設定、標記沒有、Mesh 未配對、離線地圖仍在、ATAK 端看到新的裝置 ID → 再清除（含地圖）→ 重開：離線地圖與匯入圖資都沒有。結果記入 TEST-PLAN。

### 5.9 房間伺服器（ADR-030）

協定與管理介面見 ROOM-SERVER.md。需要 Rust（§3）與 C 編譯器（內含 SQLite）。

```bash
cd services/nextak-room-server
cargo build --release --locked
export NEXTAK_ROOM_ADMIN_TOKEN=$(openssl rand -hex 32)   # 妥善保存，不可提交
./target/release/nextak-room-server
curl http://127.0.0.1:8470/healthz                       # 回 ok
```

| 環境變數 | 預設 | 說明 |
|---|---|---|
| `NEXTAK_ROOM_ADMIN_TOKEN` | 無，必填 | 管理權杖，至少 32 字元 |
| `NEXTAK_ROOM_LISTEN` | `127.0.0.1:8470` | 玩家介面 |
| `NEXTAK_ROOM_ADMIN_LISTEN` | `127.0.0.1:8471` | 管理介面，**不可對外開放** |
| `NEXTAK_ROOM_DB` | `nextak-room.sqlite` | SQLite 檔案；含玩家呼號，資料夾只給執行帳號讀寫 |
| `NEXTAK_ROOM_KEEP_DAYS` | `7` | 結束的房間保留天數 |
| `NEXTAK_ROOM_SESSIONS` | `0` | 玩家自助場次的同時上限；0 表示不開放 |
| `NEXTAK_ROOM_SESSION_CAPACITY` | `40` | 每場人數上限 |
| `NEXTAK_ROOM_SESSION_IDLE_DAYS` | `7` | 自助場次閒置多久後刪除 |
| `NEXTAK_ROOM_BLOB_DIR` | 空，不開放 | 加密附件的資料夾 |
| `NEXTAK_ROOM_BLOB_MB` | `5120` | 附件總量上限（MB）。單檔 2 MB、每場 200 MB 為固定值 |
| `NEXTAK_ROOM_TRUST_PROXY` | `0` | 前面有反向代理時設為 `1`，以 `X-Forwarded-For` 的來源位址限制次數；直接對外時不可開啟 |

自助場次的次數限制：每個 IP 每小時開 10 場、每分鐘 300 次呼叫。

對外服務（步驟尚未驗證）：伺服器本身不處理 TLS，前面放反向代理，只轉送玩家介面。用戶端拒絕未加密的連線（本機除外），並以公開 CA 驗證憑證。Caddy 範例：

```
room.example.com {
    reverse_proxy 127.0.0.1:8470
}
```

防火牆只開 443（以及申請憑證用的 80），不開 8470、8471。

反向代理若限制請求大小，`/v1/play/blobs` 要允許至少 3 MB。

## 6. 地圖與圖源

| 圖源 | 用途 | 可否離線下載 | 授權 | 狀態 |
|---|---|---|---|---|
| OpenFreeMap（`tiles.openfreemap.org/styles/liberty`） | 內建預設底圖（免金鑰，向量，最高 z14 之後放大顯示） | 可，依其條款（[openfreemap.org/tos](https://openfreemap.org/tos/)，2026-12-15 查證）：使用者自行發起、每次最多 3,000 張圖磚且 50 MB、最多 4 條平行連線、User-Agent 可辨識 App。App 在下載前以圖磚數擋下超量，下載中超過 50 MB 自動暫停（ADR-021） | OSM 資料 ODbL，標示「© OpenStreetMap contributors」；OpenFreeMap 圖磚與樣式授權依其網站 | 使用中 |
| OpenFreeMap Dark（`tiles.openfreemap.org/styles/dark`） | 內建深色底圖（同一份向量圖磚，低亮度配色，沒有 3D 建物；ROADMAP 0.16） | 同上（同一服務與條款，2026-12-19 確認樣式公開於 OpenFreeMap 樣式庫）；離線下載以樣式為單位，Liberty 下載的區域不保證在 Dark 可離線顯示 | 同上 | 使用中 |
| 自架 OSM 向量圖磚（PMTiles） | 大範圍離線、戰術樣式 | 可 | ODbL，須標示「© OpenStreetMap contributors」 | 暫不架設（ADR-021）；需要超過 OpenFreeMap 單次上限的大範圍時再評估（需伺服器費用） |
| 可授權衛星影像 | 衛星底圖 | 依授權 | 待選定 | 尚未選定 |
| 台灣 NLSC WMTS | 台灣地區底圖 | 待確認 | 待確認授權與流量規範 | 尚未確認 |
| 使用者以 ATAK XML 匯入的圖源 | 自訂 | 可，App 寫成 MBTiles；單次上限 100,000 張圖磚、4 條連線；下載畫面提示使用者確認圖源條款 | 使用者負責 | 已實作（2026-12-15，主機測試）。匯入方式：「底圖」→ 匯入檔案、從網址或貼上 XML、掃描 QR code；Android 也可從其他 App「分享到 NexTAK」或「以 NexTAK 開啟」（2026-12-17）；匯入的來源可按 QR 圖示分享給隊友或複製 XML |
| 使用者匯入的 MBTiles、PMTiles（點陣） | 自訂離線圖資 | 本身即離線 | 使用者負責 | 已實作（2026-12-15，主機測試）；向量圖資包尚未支援 |
| 3D 建物（OpenFreeMap 向量圖磚的 OSM 建物輪廓與高度） | 地圖右下「3D」按鈕切換傾斜視角（傾斜 60°、至少 zoom 16），也可兩指上下拖曳；在 zoom 14 以上顯示立體建物 | 可：OpenFreeMap 離線區域須含 zoom 14（建物資料在 z14 圖磚，再放大沿用） | 同 OpenFreeMap（OSM ODbL） | 已實作（2026-12-17，主機測試）。點陣底圖（匯入的 XML、MBTiles、PMTiles）沒有建物資料，只會傾斜；擬真 3D（照片模型）與地形起伏不在範圍 |
| Terrain Tiles on AWS（`s3.amazonaws.com/elevation-tiles-prod/terrarium/`，AWS 公開資料集，Terrarium PNG） | 通視分析、可視範圍、路線暴露、海拔量測與降落區坡度的地形高程（ROADMAP 1.24–1.26、1.28、1.29），只抓 z12、每次最多 60 張、4 條連線，下載前詢問使用者（會讓伺服器知道該區域），存成本機 MBTiles 快取 | 可：公開資料集，下載後離線使用 | 依各來源資料授權標示（USGS SRTM／3DEP、GMTED2010、ETOPO1 為公有領域；Copernicus EU-DEM 等須標示），標示文字列於 NOTICE.md，App 內列在「設定 → 開源與資料來源」 | 已實作（2026-12-17，主機測試） |
| tile.openstreetmap.org | — | **禁止** | OSMF Tile Usage Policy 禁止離線與預抓 | 不使用 |
| Google 圖磚 | — | **禁止** | Google Maps Platform 條款 3.2.3 | 不內建、不提供預設設定檔。使用者自行匯入 Google 圖源 XML 時可顯示但不能離線下載（`_forbiddenHost`）；直接存取 Google 圖磚網址不在官方支援範圍，高倍率時常回傳「無圖磚」或被限制，屬預期的第三方限制（2026-12-17 Mao 回報） |
| 衛星影像候選（2026-12-17 查證） | 衛星底圖 | 依來源 | Esri World Imagery：需 ArcGIS 金鑰，每月 200 萬張圖磚免費、之後付費；EOX Sentinel-2 cloudless：10 公尺解析度，非商業 CC BY-NC-SA，商業需另購授權；國土測繪中心正射影像：開放授權範圍待確認 | 尚未選定（待 Mao 決定） |

內建底圖定義在 `apps/nextak/lib/map/basemap.dart`（`Basemap.openFreeMap`），禁止離線下載的網域清單在同檔 `_forbiddenHost`。下載送出的 User-Agent 為 `NexTAK/0.1 (+https://github.com/MAO-96/NexTAK)`（`offline/raster_downloader.dart`）。

資料存放位置（App 私有，解除安裝即刪除）：

| 內容 | 位置 |
|---|---|
| 底圖清單與目前選擇 | `<ApplicationSupport>/maps/basemaps.json` |
| 匯入的 MBTiles、PMTiles 與點陣離線下載 | `<ApplicationSupport>/maps/files/` |
| 通視分析高程快取（ROADMAP 1.24） | `<ApplicationSupport>/terrain/terrain.mbtiles`（Terrarium PNG，z12；圖磚範圍透露自己與目標的位置，清除本機資料時一定刪除） |
| OpenFreeMap 離線區域 | MapLibre 原生離線資料庫（Android `files/mbgl-offline.db`；iOS `Library/Application Support`，系統空間不足時可能被清除，見 IOS-13） |

地圖右下角的 (i) 按鈕顯示樣式內建的出處標示，不可關閉；這是地圖畫面上唯一的出處標示。所有資料來源（OSM、OpenFreeMap、FOSSGIS、Geofabrik、高程資料、使用者匯入圖源自帶的標示）與開源授權集中在「設定 → 開源與資料來源」（`lib/settings/credits_page.dart` 的 `builtInCredits`），其他畫面不再重複標示（2026-12-17 Mao 要求）。新增資料來源時同步更新該清單、NOTICE.md 與本節。

#### 6.1 導航路線資料（ADR-023）

| 來源 | 用途 | 條款與限制（2026-12-15 查證） | App 做法 |
|---|---|---|---|
| FOSSGIS 路線服務 `https://routing.openstreetmap.de/routed-car/`、`/routed-foot/`（OSRM 相容） | 沒有離線路網時的線上路線（開車、步行） | 公益服務；每秒最多 1 次、不可大量使用、須標示來源、User-Agent 可辨識（見 [routing.openstreetmap.de](https://routing.openstreetmap.de/) 說明） | 請求間隔 ≥ 1.1 秒、逾時 20 秒、偏航重算間隔 ≥ 15 秒；來源列在「設定 → 開源與資料來源」，地圖 (i) 顯示 OSM 標示；網址可在導航設定改成自架 OSRM |
| Geofabrik 區域下載 `https://download.geofabrik.de/`（`index-v1.json` 與 `*-latest.osm.pbf`） | 離線路網 | 免費，請使用者自行節制下載；資料 ODbL | 只在使用者按下後下載、失敗不自動重試；區域清單快取 30 天；挑涵蓋範圍的最小區域；轉換後刪除 PBF |
| 使用者匯入的 `.osm.pbf` | 離線路網 | 使用者負責 | 同樣裁切成選定範圍 |

路線與路網衍生自 OSM，ODbL 要求標示「© OpenStreetMap contributors」：地圖 (i) 與「設定 → 開源與資料來源」都有顯示。

資料存放位置（App 私有）：

| 內容 | 位置 |
|---|---|
| 離線路網（`.nxrg`）與區域清單 `areas.json` | `<ApplicationSupport>/routing/` |
| 下載中的 PBF（轉換後刪除）、Geofabrik 區域清單快取 `region-index.json` | `<ApplicationSupport>/routing/` |
| 導航設定（交通方式、抵達半徑、自動移除、分享、語音、路線來源） | `<ApplicationSupport>/nav/settings.json` |

下載的 PBF 暫時需要與區域等量的空間（台灣約 320 MB）；裁切後的路網通常只有幾 MB 到幾十 MB。單次範圍上限 3°×3°。

#### 6.2 無人機正射圖轉成離線底圖（ROADMAP 1.27）

App 不直接讀 GeoTIFF（GDAL 太大，不適合放進手機 App）；在筆電上轉一次，之後手機與隊友都離線使用。

1. 用無人機拍攝重疊照片，交給 OpenDroneMap／WebODM 或廠商軟體產生正射圖，取得 `odm_orthophoto.tif`（或廠商匯出的 GeoTIFF）。
2. 安裝 GDAL（Windows 可用 OSGeo4W 或 QGIS 內附；macOS `brew install gdal`；Ubuntu `sudo apt install gdal-bin`）。
3. 轉成網路麥卡托 MBTiles 並建立縮小層級：
   ```bash
   gdalwarp -t_srs EPSG:3857 -r bilinear odm_orthophoto.tif ortho_3857.tif
   gdal_translate -of MBTILES -co TILE_FORMAT=JPEG -co QUALITY=85 ortho_3857.tif ortho.mbtiles
   gdaladdo -r average ortho.mbtiles 2 4 8 16 32
   ```
   有透明邊界時可改 `-co TILE_FORMAT=PNG`（檔案較大）。
4. 把 `ortho.mbtiles` 傳到手機（USB、雲端硬碟、快速分享），在檔案 App 選「分享到 NexTAK」，或在 App「底圖」→ 匯入檔案。
5. 要給隊友時，在「底圖」該圖層按匯出圖示存成檔案（只有自己匯入的檔案有此按鈕；從圖源離線下載的區域不提供匯出，轉散布須符合圖源條款），再用任何方式傳送；Android 用串流寫入，檔案大小不限；iOS、Windows 上限 64 MB（IOS-19、WIN-21）。

正射圖包含拍攝區域的高解析影像，分享前確認可以給對方；App 不會自動上傳。

## 7. 相依套件與授權

專案授權為 GPL-3.0-or-later（ADR-014），`services/nextak-room-server/` 為 AGPL-3.0-or-later（ADR-030）。每新增一個相依套件就在此加一列。授權規則（AGENTS.md §4、ADR-014 §4）：

- 寬鬆授權（MIT、BSD、ISC、Zlib、Apache-2.0、MPL-2.0 等）、LGPL、GPL-2.0-or-later、GPL-3.0：可用，免核准。
- **GPL-2.0-only：禁止**（與 GPLv3 不相容）。
- AGPL、閉源或只有二進位的函式庫：需產品負責人核准。
- 「iOS」欄：含第三方 GPL 程式碼、尚未取得 App Store 例外許可的套件填「排除」，並以 cargo feature 或平台條件從 iOS 建置移除（PLATFORM-GAPS IOS-08）。

2026-12-13 以 `cargo metadata` 掃描 Rust 相依樹（含間接相依約 100 個），全部為 MIT、Apache-2.0、Zlib、Unlicense、0BSD、Unicode-3.0 等寬鬆授權，與 GPLv3 相容，iOS 皆可包含。2026-12-15 加入 TAK 連線（rustls、ring、p12-keystore）後重新掃描（約 230 個），新增 ISC 與 `Apache-2.0 AND ISC`（ring），仍全為寬鬆授權。

| 套件 | 層 | 版本 | 授權 | 用途 | 核准 |
|---|---|---|---|---|---|
| quick-xml | Rust | 0.37 | MIT | CoT XML 解析 | 寬鬆授權，免核准 |
| chrono | Rust | 0.4 | MIT OR Apache-2.0 | CoT 時間格式 | 寬鬆授權，免核准 |
| thiserror | Rust | 2 | MIT OR Apache-2.0 | 錯誤型別 | 寬鬆授權，免核准 |
| anyhow | Rust | 1 | MIT OR Apache-2.0 | FFI 錯誤回傳 | 寬鬆授權，免核准 |
| flutter_rust_bridge（Rust、Dart） | Rust／Dart | 2.13.0 | MIT | Flutter ↔ Rust 綁定 | 寬鬆授權，免核准 |
| Cargokit（模板內含原始碼） | 建置工具 | 隨 frb 2.13.0 | MIT（Matej Knopp） | 在原生建置中編譯 Rust | 寬鬆授權，免核准 |
| maplibre_gl | Dart | 0.28.1 | BSD-3-Clause | 地圖、離線區域（Android、iOS；Android 原生 SDK 13.7.1，支援 `mbtiles://`、`pmtiles://`） | 寬鬆授權，免核准 |
| rusqlite（`bundled`，內含 SQLite） | Rust | 0.40 | MIT（SQLite：Public Domain） | MBTiles 讀寫 | 寬鬆授權，免核准 |
| png | Rust | 0.18 | MIT OR Apache-2.0 | 解碼 Terrarium 高程圖磚（通視分析） | 寬鬆授權，免核准 |
| zip（只開 `deflate`） | Rust | 7.x | MIT | ZIP 地圖包、Data Package 解壓 | 寬鬆授權，免核准 |
| tempfile | Rust（僅測試） | 3 | MIT OR Apache-2.0 | 測試用暫存資料夾 | 寬鬆授權，免核准 |
| path_provider | Dart | 2.1.6 | BSD-3-Clause | App 私有資料夾 | 寬鬆授權，免核准 |
| file_picker | Dart | 13.6.3 | MIT | 匯入地圖檔的系統檔案選擇器 | 寬鬆授權，免核准 |
| http | Dart | 1.7.0 | BSD-3-Clause | 點陣圖源離線下載 | 寬鬆授權，免核准 |
| intl、flutter_localizations | Dart | 0.20.3、隨 SDK | BSD-3-Clause | 介面語言（ADR-017） | 寬鬆授權，免核准 |
| material_ui | Dart | 1.13.0 | BSD-3-Clause | Material 元件（Flutter 3.47 起從 SDK 拆出） | 寬鬆授權，免核准 |
| flutter_lints | Dart（開發） | 6.0.0 | BSD-3-Clause | 靜態檢查 | 寬鬆授權，免核准 |
| rustls（`ring` 加密供應器；間接相依 rustls-webpki、untrusted 為 ISC） | Rust（`nextak-net`，App 與 `cot_smoke`） | 0.23 | Apache-2.0 OR ISC OR MIT（ring：Apache-2.0 AND ISC） | TAK Server TLS 雙向憑證連線 | 寬鬆授權，免核准 |
| ring | Rust（`nextak-tak`，直接相依；原本已是 rustls 的間接相依） | 0.17 | Apache-2.0 AND ISC | 演練裁判簽章（Ed25519，ADR-025） | 寬鬆授權，免核准 |
| p12-keystore | Rust（`nextak-net`，App 與 `cot_smoke`） | 0.4 | MIT OR Apache-2.0 | 讀取 TAK 的 `.p12` 憑證（含 RC2／3DES legacy 格式） | 寬鬆授權，免核准 |
| rcgen | Rust（僅測試） | 0.14 | MIT OR Apache-2.0 | 測試時產生假 CA、伺服器與用戶端憑證 | 寬鬆授權，免核准 |
| geolocator | Dart | 14.0.1 | MIT | 自己的位置與定位權限 | 寬鬆授權，免核准 |
| flutter_secure_storage | Dart | 11.2.0 | BSD-3-Clause | 憑證密碼存系統安全儲存區 | 寬鬆授權，免核准 |
| prost、prost-build | Rust（`nextak-mesh`） | 0.14 | Apache-2.0 | Meshtastic protobuf 型別與編解碼 | 寬鬆授權，免核准 |
| protox | Rust（`nextak-mesh` 建置時） | 0.9 | MIT OR Apache-2.0 | 純 Rust 編譯 `.proto`，建置不需 protoc | 寬鬆授權，免核准 |
| zstd（內含 zstd C 函式庫，`cc` 編譯） | Rust（`nextak-mesh`） | 0.13（zstd 1.6.0） | BSD-3-Clause（zstd-sys：BSD-3-Clause AND BSD-2-Clause） | TAK 封包 V2 字典壓縮與解壓 | 寬鬆授權，免核准 |
| base64 | Rust（`nextak-mesh`） | 0.22 | MIT OR Apache-2.0 | 頻道網址 | 寬鬆授權，免核准 |
| universal_ble | Dart | 3.4.2 | BSD-3-Clause | 藍牙低功耗連線 Meshtastic 電台 | 寬鬆授權，免核准 |
| flutter_zxing（內含 zxing-cpp，以 build hook 編譯；帶入 camera 0.12、image_picker 1.2） | Dart | 4.2.0 | MIT（zxing-cpp：Apache-2.0；camera、image_picker：BSD-3-Clause） | 掃描與顯示頻道 QR code（不使用 ML Kit 或 Google Play 服務） | 寬鬆授權，免核准 |
| osmpbf（關閉預設功能，只開 `rust-zlib`） | Rust（`nextak-route`） | 0.3.8 | MIT OR Apache-2.0 | 讀取 OSM PBF 道路資料 | 寬鬆授權，免核准 |
| serde_json | Rust（`nextak-route`） | 1 | MIT OR Apache-2.0 | 解析線上路線回應、區域清單 | 寬鬆授權，免核准 |
| flutter_tts | Dart | 4.2.5 | MIT | 語音導航（系統 TTS） | 寬鬆授權，免核准 |
| image_picker（原本已是 flutter_zxing 的間接相依，改為直接相依） | Dart | 1.2.4 | BSD-3-Clause | 拍照標記：開系統相機或相簿（ROADMAP 1.13） | 寬鬆授權，免核准 |
| tungstenite（只開 `handshake`） | Rust（`nextak-room`） | 0.28 | MIT OR Apache-2.0 | 房間連線的 WebSocket | 寬鬆授權，免核准 |
| webpki-roots | Rust（`nextak-room`） | 1 | CDLA-Permissive-2.0 | 公開 CA 清單，驗證房間伺服器憑證 | 寬鬆授權，免核准 |
| serde | Rust（`nextak-room`、房間伺服器） | 1 | MIT OR Apache-2.0 | JSON 編解碼 | 寬鬆授權，免核准 |
| x25519-dalek（關閉預設功能，開 `static_secrets`、`zeroize`） | Rust（`nextak-room`） | 2 | BSD-3-Clause | 公開場次把邀請包給申請者（ADR-031） | 寬鬆授權，免核准 |
| ring、base64（原本已是相依，`nextak-room` 改為直接使用） | Rust（`nextak-room`） | 0.17、0.22 | Apache-2.0 AND ISC；MIT OR Apache-2.0 | 場次與附件加密（ADR-031） | 寬鬆授權，免核准 |
| axum | Rust（僅房間伺服器） | 0.8 | MIT | HTTP 與 WebSocket 伺服器 | 寬鬆授權，免核准 |
| tokio | Rust（僅房間伺服器） | 1 | MIT | 非同步執行環境 | 寬鬆授權，免核准 |
| futures-util | Rust（僅房間伺服器） | 0.3 | MIT OR Apache-2.0 | WebSocket 收送分流 | 寬鬆授權，免核准 |
| ureq | Rust（僅房間伺服器測試） | 3 | MIT OR Apache-2.0 | 測試管理介面 | 寬鬆授權，免核准 |
| record | Dart | 7.2.0 | BSD-3-Clause | 語音訊息錄音（ROADMAP 2.10） | 寬鬆授權，免核准 |
| audioplayers | Dart | 6.8.1 | MIT | 播放語音訊息（ROADMAP 2.10） | 寬鬆授權，免核准 |

上表所有套件 iOS 皆可包含。2026-12-15 加入 Meshtastic 後重新掃描 Rust 相依樹（約 256 個），新增 BSD-3-Clause、BSD-2-Clause（zstd），仍全為寬鬆授權；唯一的第三方 GPL 內容是 §7.1 的 `.proto` 與字典。

### 7.1 倉庫內的第三方程式碼與資料

放在本倉庫內的第三方程式碼與資料（子模組、資料檔等，不是透過套件管理器引入的），每一項加一列，保留原檔的著作權與授權聲明。

| 來源（倉庫、路徑） | commit 或版本 | 授權 | 放在本倉庫哪裡 | iOS | 用途 | iOS 自有元件 |
|---|---|---|---|---|---|---|
| `meshtastic/protobufs`（`meshtastic/` 下 13 個 `.proto`：mesh、admin、apponly、atak、channel、config、portnums、module_config、telemetry、xmodem、device_ui、connection_status、field_metadata） | `c8508268472f083a155b939e6babc9f7c49f8306`（2026-12-12） | GPL-3.0 | `third_party/meshtastic-protobufs/`（含 LICENSE） | 排除（`nextak-ffi` 只在非 iOS 平台依賴 `nextak-mesh`） | 電台協定與 TAK 封包型別 | 待做 |
| `meshtastic/TAKPacket-SDK` 字典（`dict_non_aircraft.zstd` 512 KB、`dict_aircraft.zstd` 4 KB） | SDK 0.11.3，`8e6e29325ce2e823ef6d77a2c9a2ed4408824b2f` | GPL-3.0 | `third_party/takpacket-sdk/dictionaries/`（含 LICENSE） | 排除 | TAK 封包 V2 壓縮與解壓 | 待做（MESHTASTIC.md §3.2） |
| `meshtastic/TAKPacket-SDK` 測試資料（`testdata/golden`、`testdata/protobuf` 中 6 組） | 同上 | GPL-3.0 | `tests/fixtures/mesh/takpacket-sdk/` | 只用於測試 | V2 解碼一致性測試 | — |

更新方式：從上述倉庫取得新版本，覆蓋對應檔案，更新本表 commit，執行 `cargo test -p nextak-mesh`。

**候選相依（ADR-015，尚未加入；選定後移到上表）**

| 套件 | 層 | 版本 | 授權 | 用途 | 核准 |
|---|---|---|---|---|---|
| LXMF-rs／Fabric（`reticulum-rs`、`lxmf` 等 crate，FreeTAKTeam） | Rust | 0.17.0（main `ea0a2283`，2026-12-14 查證；相容基準為 Python RNS 1.5.2、LXMF 0.9.6，尚未支援 RNS 1.6.2 網路戳記，見 COMMS §11 第 10 點） | EPL-2.0，次要授權 GPL-2.0-or-later（可併入 GPL-3.0） | Reticulum 與 LXMF（首選候選） | 相容授權，免核准；選型待 ROADMAP 2.3.1 |
| Reticulum-rs（Beechat Network Systems） | Rust | 待選型時記錄 | MIT | Reticulum（備選） | 寬鬆授權，免核准 |
| Reticulum、LXMF 官方 Python 實作、Sideband | — | — | Reticulum License／CC BY-NC-SA | — | **不得使用**（與 GPL 不相容，COMMS.md §7.2）；只在測試機做互通對測 |

**候選相依（ADR-018、ADR-020，尚未加入）**

| 套件 | 層 | 版本 | 授權 | 用途 | 核准 |
|---|---|---|---|---|---|
| tokio、axum | Rust（伺服器） | 開工時記錄 | MIT | NexTAK Server 場次中繼 | 寬鬆授權，免核准 |
| OpenMLS | Rust | 開工時記錄 | MIT | MLS 群組金鑰（Phase 5 評估） | 寬鬆授權，免核准 |
| MediaMTX | 伺服器元件（獨立程式） | 開工時記錄 | MIT | 影像中繼 | 寬鬆授權，免核准 |
| Garmin Connect IQ SDK、Mobile SDK | 手錶／Android／iOS | — | Garmin 授權條款（待查） | Garmin 手錶 App | 待 0.9 查核 |

MeshCore 不需要相依套件：Companion 協定依官方文件以 Rust 自行實作。

「iOS 自有元件」依 ADR-014 §2A 填：待做（iOS 欄填「排除」）／進行中／完成（註明模組與一致性測試結果，iOS 欄改「可」）。

### 7.2 發布時的授權義務（第一次對外散布前建立）

GPL 的義務在對外散布 App 時發生（ADR-014 §5）。正式發布流程建立時，必須包含以下步驟，並在本節寫下實際指令：

| 步驟 | 內容 | 狀態 |
|---|---|---|
| 原始碼對應 | 每個對外版本以 git tag 標記完全一致的原始碼；App「關於」頁與商店說明附原始碼連結 | Android：Release workflow 為每個版本建立 tag `v<版本>` 並指向建置的 commit，App「關於與更新」頁附倉庫連結（§4.6，2026-12-16）；商店上架時再補商店說明 |
| App 內授權頁 | 列出 NexTAK GPL 授權與所有第三方授權（Flutter `showLicensePage` ＋ Rust 相依清單，例如以 `cargo about` 產生） | 部分：「關於與更新」頁可開啟 Flutter `showLicensePage`（Dart 套件授權）；NexTAK 本身的 GPL 條款與 Rust 相依清單尚未加入 |
| iOS 建置檢查 | 確認 iOS 建置未包含 §7 與 §7.1 中標記「排除」的程式碼 | 尚未建立 |
| CLA | 外部貢獻者簽署 CLA（ADR-014 §6，待產品負責人確認） | 尚未建立 |
## 8. 測試裝置

| 裝置 | 平台 | 用途 | 狀態 |
|---|---|---|---|
| Android 手機 | Android | 主要開發與驗收 | 待確認型號 |
| iPhone | iOS | 建置與背景量測 | 待確認 |
| Windows PC | Windows | 建置與啟動 | 待確認 |
| Meshtastic 電台 × 2 以上（韌體 2.8.0+，其中 1 台 ESP32） | — | Mesh 互通測試（§5.1） | 待採購（交接文件 §14） |
| MeshCore Companion 電台 × 3（2 台 BLE、1 台 USB） | — | MeshCore 測試（§5.2）；可與 Meshtastic 電台共用硬體，輪流刷韌體 | 待採購 |
| RNode 電台 × 2 以上（其中 1 台支援 BLE）＋ SDR 接收器 1 支 | — | Reticulum 測試與無線電靜默驗證（§5.2） | 待採購 |
| 只裝原生 App 的手機（Meshtastic App、MeshCore App、Columba 或 Sideband） | Android | 可讀文字副本與隔離測試（AC-18） | 待確認 |
| BTECH UV-PRO × 1、一般對講機（UV-5R 等）× 1、Digirig 音源線 × 1 | — | 對講機傳輸測試（§5.3，AC-21）；發射需持業餘執照 | 待採購 |
| TAK 測試機（Linux／macOS，4 核 8 GB） | — | 執行 TAK Server Docker | 待確認 |

## 9. 變更紀錄

| 日期 | 變更 | PR |
|---|---|---|
| 2026-12-13 | 建立文件骨架；加入專有授權 LICENSE | #1 |
| 2026-12-13 | Rust 核心 workspace、Flutter App（MapLibre、flutter_rust_bridge）、GitHub Actions CI、TAK 測試床步驟、`cot_smoke` 工具 | #2 |
| 2026-12-13 | `cot_smoke` 支援 8089 TLS ＋ 用戶端 `.p12`；CI 產出 Windows 版 `cot_smoke.exe`；測試床改用既有 TAK Server | #3 |
| 2026-12-14 | 測試床改用既有 TAK Server（VPS）；記錄開放埠、8090 為 TLS 串流、雲端與隔離環境連不到伺服器需在 Windows 執行 | #3 |
| 2026-12-14 | CI 的 iOS 建置改為只在推送 `main` 與手動執行時跑（macOS runner 容量不足） | #3 |
| 2026-12-14 | 改為 GPL-3.0-or-later 開源（ADR-014）：`LICENSE` 換成 GPLv3 全文、新增 `NOTICE.md`、Cargo `license` 改 `GPL-3.0-or-later`；相依套件授權規則、§7.1 第三方元件表、§7.2 發布義務；測試床可提交 TAK Server 設定 | 本 PR |
| 2026-12-14 | 內建 Meshtastic 設計：新增 §5.1 Meshtastic 測試環境計畫、測試電台需求、Meshtastic 官方 protobuf 與 SDK 的引入方式（只有文件） | 本 PR |
| 2026-12-14 | Mesh 後端三選一設計（ADR-015）：新增 §5.2 MeshCore 與 Reticulum 測試環境計畫、§7 候選相依（Reticulum 只用獨立 Rust 實作）、§8 測試裝置（只有文件） | 本 PR |
| 2026-12-14 | 類比對講機傳輸設計（ADR-016）：新增 §5.3 測試環境計畫（執照、Dire Wolf 側錄）、§8 測試裝置（只有文件） | 本 PR |
| 2026-12-14 | 雲端場次伺服器、訂閱、手錶、網頁指揮所、即時影像設計（ADR-018–020）：§1 狀態列、§5.4 測試環境計畫、§7 候選相依（只有文件） | 本 PR |
| 2026-12-15 | 離線地圖與 ATAK 地圖來源匯入（ADR-021）：新 crate `nextak-mapdata`（rusqlite bundled、zip）、Dart 相依 path_provider、file_picker、http、intl、flutter_localizations；ARB 介面字串（`l10n.yaml`）；§1、§3 C 編譯器與 cargo-expand、§4、§6 圖源條款與資料位置 | 本 PR |
| 2026-12-15 | App 連線 TAK Server（ROADMAP 0.4）：新 crate `nextak-net`（rustls、p12-keystore 由測試工具改為產品相依）、Dart 相依 geolocator、flutter_secure_storage；Android 定位權限、iOS `NSLocationWhenInUseUsageDescription`；§5.5 連線步驟與資料位置 | 本 PR |
| 2026-12-15 | 倉庫改為公開：§2 改為 HTTPS clone、說明公開倉庫的 Actions 免費額度；新增根目錄 `SECURITY.md`（私密漏洞回報） | 本 PR |
| 2026-12-15 | Android 背景連線前景服務（ADR-022）：§4.2 新增前景服務、wake lock、通知權限與省電設定；§5.5、§5.1 限制更新 | 本 PR |
| 2026-12-15 | 導航與分享行程（ADR-023）：新 crate `nextak-route`（osmpbf、serde_json）、Dart 相依 flutter_tts；Android `<queries>` TTS；§6.1 路線資料來源、條款與存放位置；導航中使用前景服務 | 本 PR |
| 2026-12-16 | App 內更新與正式版發佈（ADR-024）：Release workflow（版本號改變時發佈發佈金鑰簽署的 APK 到 GitHub Releases）、release 簽署設定讀 `NEXTAK_KEYSTORE_*`、Android `REQUEST_INSTALL_PACKAGES` 與 FileProvider；§1、§4.2、§4.5、§4.6、§7.2 | 本 PR |
| 2026-12-17 | 介面語言切換（ADR-017，ROADMAP 0.12）：設定頁語言選擇與存檔位置；Android `locales_config.xml`＋`android:localeConfig`、iOS `CFBundleLocalizations`；ARB 鍵一致檢查併入 `flutter test`；無新增相依 | 本 PR |
| 2026-12-17 | 清除本機資料（ROADMAP 1.6）：新增 §5.8；Android MethodChannel `app.nextak/wipe`（`clearApplicationUserData`）；功能資料夾名稱集中於 `AppDataDirs` | 本 PR |
| 2026-12-17 | 過時單位淡化（ROADMAP 1.8）：§5.5 資料存放新增 `ui/display.json`（過期單位保留時間、座標格式）；座標格式與前往座標（ROADMAP 1.9）：nextak-model `coords` 模組、FFI `coord_format`／`coord_parse`，無新相依 | PR #32 |
| 2026-12-17 | 移動軌跡（ROADMAP 1.7）：§5.5 資料存放新增 `tracks/`；GPX 匯出用既有 file_picker 的儲存對話框，無新相依 | 本 PR |
| 2026-12-17 | 距離方位線與追蹤線（ROADMAP 1.10）、電子圍籬（ROADMAP 1.11）：§5.5 資料存放新增 `geofences/`；無新相依 | PR #23 |
| 2026-12-17 | 資料包匯出與匯入（ROADMAP 1.12）：nextak-tak 新增 `datapackage` 模組（用既有 zip 相依）、FFI `datapackage_build`／`datapackage_read`；打包暫存在 App 暫存資料夾、存檔用既有 file_picker；無新相依 | PR #24 |
| 2026-12-17 | 拍照標記（ROADMAP 1.13）：Dart 直接相依 image_picker（§7）；iOS `NSPhotoLibraryUsageDescription`（§4.3）；§5.5 新增 `markers/photos/`；nextak-model `photo` 模組（EXIF GPS）、FFI `photo_gps`，資料包可帶照片附件 | PR #25 |
| 2026-12-17 | 傷患回報（ROADMAP 1.2）：nextak-model `casualty` 模組、FFI `casualty_*`；§5.5 新增 `casualty/`；清除本機資料含 `casualty/`；無新相依 | PR #26 |
| 2026-12-17 | 繪圖與圖形分享（ROADMAP 1.14）：nextak-model `shape`、nextak-tak `shape`、Mesh `DrawnShape`、FFI `shape_*`／`tak_send_shape`／`mesh_shape_packets`；§5.5 新增 `shapes/`；清除本機資料含 `shapes/`；無新相依 | PR #27 |
| 2026-12-17 | 範圍環與靶心（ROADMAP 1.15）：§5.5 新增 `shapes/range_rings.json`（清除本機資料已含 `shapes/`）；純 Dart，無新相依 | PR #30 |
| 2026-12-17 | 敵我框形標記（ROADMAP 1.16）：地圖框形圖示由 App 以 Flutter 繪製後加入 MapLibre（`addImage`），無新相依、無新檔案；換底圖後重畫所有註記 | PR #31 |
| 2026-12-17 | 背景系統通知（ROADMAP 1.17）：§4 新增 `AlertNotifications.kt` 與 MethodChannel `app.nextak/alerts`、三個通知頻道；沿用 `POST_NOTIFICATIONS`，無新權限、無新相依 | PR #31 |
| 2026-12-17 | 路線規劃（ROADMAP 1.18）：§5.5 新增 `routes/plans.json`（清除本機資料含 `routes/`）；FFI `datapackage_build` 多 `routes` 參數、`DataPackageDto.routes`（已重新產生綁定）；無新相依 | PR #32 |
| 2026-12-17 | 行動後檢討回放（ROADMAP 1.21）：§5.5 新增 `aar/`（清除本機資料含 `aar/`）；純 Dart，無新相依 | PR #35 |
| 2026-12-17 | 路線暴露檢查（ROADMAP 1.26）：沿用高程快取，無新相依；FFI `terrain_route_exposure`、`terrain_tiles_for_exposure`（已重新產生綁定） | PR #40 |
| 2026-12-17 | 匯出離線地圖檔與無人機正射圖流程（ROADMAP 1.27）：新增 §6.2 筆電轉檔步驟（GDAL，不放進 App）；無新相依 | PR #41 |
| 2026-12-17 | 橫向版面、自訂工具列與半屏面板（ADR-029）：`ui/display.json` 新增 `toolbar`、`panelOpacity`；工具入口位置改為使用者自訂（預設同 ADR-026）；無新相依 | PR #43 |
| 2026-12-18 | CI：推送 `main` 時只跑 iOS 建置，其他 job 只在 PR 與手動執行時跑（節省 Actions 用量，Mao 2026-12-18） | PR #48 |
| 2026-12-19 | 框選離線下載範圍（ROADMAP 1.37）、路線檢查點指引與沿軌跡返回（ROADMAP 1.38）：無新相依、無設定變更；Windows 依 WIN-04 沒有地圖，兩者都不適用 | PR #48 |
| 2026-12-19 | 視覺基準（ROADMAP 0.16）：主題集中在 `lib/ui/theme.dart`（`NexTakColors`、`NexTakRadius`、`kTabular`）；§6 新增內建底圖 OpenFreeMap Dark；無新相依；版本 0.2.11+2011 | PR #49 |
| 2026-12-19 | ATAK 式版面（ROADMAP 0.17）：`ui/display.json` 新增 `toolbarAtBottom`（預設 false，工具列在右上）；位置資料多讀 geolocator 的速度；無新相依；版本 0.2.12+2012 | PR #50 |
| 2026-12-21 | CI 與 Release 的 Android 建置加上 Gradle init script `tools/ci/maven-mirror.init.gradle`（Maven Central 鏡像排第一，避免 HTTP 429）；§4.5 | 本 PR |
| 2026-12-21 | 一鍵狀態回報（ROADMAP 1.39）：只用既有聊天，無新相依、無設定變更 | 本 PR |
| 2026-12-18 | CI 與 Release 的 `actions/setup-java` 加上 `cache: gradle`；Release 建置 APK 失敗時等 90 秒重試，最多三次（Maven Central 偶爾回 HTTP 429，v0.2.8、v0.2.10 都因此失敗過一次） | PR #47 |
| 2026-12-18 | 地圖圖層開關（ROADMAP 1.36）：`ui/display.json` 新增 `hiddenLayers`（teammates／markers／drawings／routes），無新相依；版本 0.2.10+2010 | PR #46 |
| 2026-12-18 | 長按圓形快捷選單（ROADMAP 1.35）：`lib/ui/radial_menu.dart`，純 Dart，無新相依 | PR #45 |
| 2026-12-18 | 隊友名單（ROADMAP 1.34）：`lib/team/`，純 Dart，無新相依 | PR #45 |
| 2026-12-18 | 全域搜尋（ROADMAP 1.33）：`lib/search/`，純 Dart，無新相依 | PR #45 |
| 2026-12-18 | 地圖跟隨、朝向與比例尺（ROADMAP 1.32）：沿用導航箭頭的 `app.nextak/heading`（`HeadingSource.available` 決定能否進朝向模式），關閉 MapLibre 原生指北針（`compassEnabled: false`），無新相依、無新權限 | PR #44 |
| 2026-12-17 | App 圖示改為自有設計（`tools/app-icon/build.py` 產生，Android 改用自適應圖示 `mipmap-anydpi-v26/ic_launcher.xml`）；介面標示：狀態列連線文字、地圖按鈕短字、「更多」分段；版本 0.2.9+2009 | PR #43 |
| 2026-12-17 | 導航方向箭頭（ROADMAP 1.31）：Android 新增 `HeadingStream.kt`（旋轉向量感測器，EventChannel `app.nextak/heading`，只在箭頭顯示且 App 在前景時開啟，依位置以 GeomagneticField 加上磁偏角換成真北），不需新權限；`nav/settings.json` 新增 `pointer` | PR #42 |
| 2026-12-17 | 「設定 → 開源與資料來源」集中所有資料來源標示與開源授權（`lib/settings/credits_page.dart`），導航、通視、離線道路畫面移除各自的標示；地圖只留 (i)；無新相依 | PR #42 |
| 2026-12-17 | 直升機降落區坡度檢查（ROADMAP 1.29）：沿用高程快取，無新相依；FFI `terrain_tiles_for_hlz`、`terrain_hlz`、`terrain_max_hlz_radius_m`（已重新產生綁定）；版本 0.2.8+2008 | PR #41 |
| 2026-12-17 | 量測工具擴充（ROADMAP 1.28）：沿用高程快取，無新相依；FFI `terrain_tiles_for_points`、`terrain_elevations`（已重新產生綁定） | PR #41 |
| 2026-12-17 | 可視範圍（ROADMAP 1.25）：沿用高程快取，無新相依；FFI `terrain_viewshed`、`terrain_tiles_for_area`（已重新產生綁定）；地圖新增疊圖（MapLibre image source） | PR #39 |
| 2026-12-17 | 地形通視分析（ROADMAP 1.24）：`nextak-mapdata` 新相依 `png`（§7）；§6 新增高程圖源 Terrain Tiles on AWS 與快取位置 `terrain/terrain.mbtiles`（清除本機資料時一定刪除）；FFI 新增 `api/terrain.rs`（已重新產生綁定） | PR #38 |
| 2026-12-22 | 房間伺服器（ADR-030）：§1、§4.0、§4.1、§4.5 CI 加入伺服器檢查、新增 §5.9、§7 新相依；`services/nextak-room-server/` 採 AGPL-3.0-or-later | PR #52 |
| 2026-12-22 | App 掃碼入場（ROADMAP 2.7）：新增 `lib/room/`，FFI 新增 `room_connect` 與房間事件（已重新產生綁定）；資料存 `room/room.json` 與系統安全儲存區；`services/nextak-room-server` 測試相依 `nextak-model`、`nextak-tak`；App 無新相依 | PR #53 |
| 2026-12-22 | 場地大廳與場地管理（ROADMAP 2.8）：新增 `lib/lobby/`，無新相依；使用者自行輸入大廳位址，沒有內建伺服器 | PR #54 |
| 2026-12-23 | 玩家自助場次與房間聊天升級（ROADMAP 2.9、2.10、ADR-031）：伺服器新環境變數（§5.9）；FFI 新增 `api/session.rs` 與聊天事件（已重新產生綁定）；Dart 相依 record、audioplayers，Rust 相依見 §7；Android 新增 `RECORD_AUDIO`、`nextak://join` 與 `app.nextak/device`；iOS 新增 `NSMicrophoneUsageDescription`；資料存 `chat/` | 本 PR |
