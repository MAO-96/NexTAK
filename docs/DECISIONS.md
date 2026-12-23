# 架構決策紀錄（DECISIONS）

每項重要技術或產品決策一筆 ADR。狀態：**Proposed**（提議，待產品負責人確認）／**Accepted**（已確認）／**Superseded**（已被取代，註明取代者）／**Rejected**。

Accepted 決策只能由產品負責人（Mao）確認。AI 代理只能新增 Proposed。

| ADR | 標題 | 狀態 | 日期 |
|---|---|---|---|
| 001 | Android 為主要平台，其他平台缺口須記錄 | Accepted | 2026-12-13 |
| 002 | 技術棧：Flutter ＋ Rust 核心 | Proposed | 2026-12-13 |
| 003 | 地圖：MapLibre ＋ 開源圖資，相容 ATAK 地圖來源 | Accepted | 2026-12-13 |
| 004 | 不執行原始 ATAK 外掛，改以原生功能重做 | Accepted（2026-12-14 依 ADR-014 重評，維持） | 2026-12-13 |
| 005 | 閉源期間的 TAK 實作方式 | Superseded（ADR-014） | 2026-12-13 |
| 006 | 設置文件與建置變更同步 | Accepted | 2026-12-13 |
| 007 | 資料層採事件溯源 | Proposed | 2026-12-13 |
| 008 | TAK 相容集中在獨立閘道模組 | Proposed | 2026-12-13 |
| 009 | 倉庫採專有授權（All rights reserved） | Superseded（ADR-014） | 2026-12-13 |
| 010 | Phase 0 原型的建置與套件選擇 | Proposed | 2026-12-13 |
| 011 | 室內模式與多樓層平面圖 | Proposed | 2026-12-14 |
| 012 | 傷患回報（MIST、9-Line）以自有模型為主、標準文字為共通輸出 | Proposed | 2026-12-14 |
| 013 | 內建 Meshtastic，不依賴 Meshtastic App 或 ATAK 外掛 | Proposed | 2026-12-14 |
| 014 | 全專案改為 GPL-3.0-or-later 開源 | Accepted（開源由 Mao 決定；細項待確認） | 2026-12-14 |
| 015 | Mesh 後端三選一（Meshtastic、MeshCore、Reticulum）、可讀文字副本、Reticulum 多實體層設定 | Proposed | 2026-12-14 |
| 016 | 類比對講機傳輸（KISS TNC、音訊數據機、APRS） | Proposed | 2026-12-14 |
| 017 | 介面可切換英文與繁體中文（i18n） | Proposed | 2026-12-14 |
| 018 | 可選的內建雲端場次伺服器（NexTAK Cloud），每場次選端對端加密或 TAK 相容，不做聯邦 | Proposed | 2026-12-14 |
| 019 | 訂閱方案：只對官方雲端資源收費，組織者付費 | Proposed | 2026-12-14 |
| 020 | 手錶、網頁指揮所、即時影像 | Proposed | 2026-12-14 |
| 024 | Android App 內更新：GitHub Releases ＋ 固定發佈金鑰 | Accepted（Mao 2026-12-16 同意實作） | 2026-12-16 |

---

## ADR-001：Android 為主要平台，其他平台缺口須記錄

- 狀態：Accepted（Mao，2026-12-13）
- 背景：交接文件原規劃三平台從 Phase 0 同步開發、功能一致。iOS 背景 Mesh 與多播、Windows BLE 等平台限制使完全一致成本極高。
- 決策：Android 為主要平台與基準實作，功能先在 Android 達到驗收。iOS 與 Windows 共用核心、必須可建置啟動，可接受小幅功能缺漏，但每項缺口都記錄在 `docs/PLATFORM-GAPS.md`。
- 影響：取代交接文件 §9「三平台同步」中「功能同步」的部分；三平台仍從 Phase 0 起建置。

## ADR-002：技術棧 Flutter ＋ Rust 核心

- 狀態：Proposed
- 背景：交接文件 §7 建議 Flutter／Dart UI、Rust 共用核心、各平台原生整合，尚未實機驗證。
- 提議：UI 用 Flutter；核心（模型、儲存、TAK 閘道、傳輸管理）用 Rust，以 flutter_rust_bridge 綁定；平台原生功能（BLE、背景服務、Keystore／Keychain／DPAPI）用 Kotlin、Swift、Windows API。
- 驗證條件：Phase 0 在三平台完成 Flutter ＋ Rust 建置與啟動（AC-01），Android 上 Rust 核心連線 TAK Server。驗證通過後改為 Accepted。

## ADR-003：地圖採 MapLibre ＋ 開源圖資，相容 ATAK 地圖來源

- 狀態：Accepted（Mao，2026-12-13）
- 背景：交接文件預設 Google Hybrid。Google Maps Platform 條款 3.2.3 禁止預先下載、快取及與非 Google 地圖同畫面使用；Windows 也沒有 Google Maps 原生 SDK。
- 決策：
  - 地圖引擎三平台統一用 MapLibre。
  - 預設底圖用開源圖資（OpenStreetMap 資料或戰術風格開源樣式），不需要 Google。
  - 必須能匯入與 ATAK 相同的地圖來源與圖資包（ATAK 地圖來源 XML、MBTiles、KMZ、GeoTIFF、GeoPackage 等）。
  - 使用者可在 App 內選擇區域與縮放層級（畫質）離線下載。
- 限制：`tile.openstreetmap.org` 官方政策禁止離線下載與預抓，因此可離線的 OSM 底圖必須自架（例如從 OSM 資料產生 PMTiles），並標示「© OpenStreetMap contributors」。
- 影響：PRD 地圖章節以此為準；Google 若日後保留，只作線上可選模式，且不與自有圖層同畫面。

## ADR-004：不執行原始 ATAK 外掛，改以原生功能重做

- 狀態：Accepted（Mao，2026-12-13）
- 背景：ATAK 外掛是在 ATAK 程序內、依賴 ATAK Java API 執行的 APK，正式版需 TAK Product Center 簽章；iOS 與 Windows 無法執行。交接文件 §6.1 不得繞過簽章與授權限制。
- 決策：產品目標移除「原始外掛直接執行」與「相容橋接層」；改為建立「熱門外掛功能原生重做」清單，以及長期的 NexTAK SDK。外掛相容研究移出 Phase 0。
- 影響：取代交接文件 §6.1 的四級相容分類；TAK ICU 類影音外掛改為原生重做研究案例。
- 重評（2026-12-14，ADR-014 改為開源後）：**維持**。開源只解決「能不能看、能不能用 GPL 程式碼」，不解決「能不能載入外掛」：
  - ATAK 外掛是針對 ATAK Java API（MapView、MapItem、偏好設定、圖層、工具列等數百個類別）編譯的 Android APK，執行時由 ATAK 以 class loader 載入到 ATAK 程序內。NexTAK 是 Flutter ＋ Rust，要載入外掛就得在 Android 上重做整套 ATAK Java API 與其行為，等於再寫一個 ATAK；iOS、Windows 仍完全不能執行 APK。
  - 另一條路是直接以 ATAK-CIV 為底分支出 NexTAK Android，但會放棄 Flutter ＋ Rust 三平台共用核心（ADR-002），也拿不到 iOS、Windows，與 ADR-001 的方向衝突，不採用。
  - 許多熱門外掛本身是閉源或另有授權。

## ADR-005：閉源期間的 TAK 實作方式

- 狀態：Superseded（2026-12-14，由 ADR-014 取代；原 Accepted，Mao，2026-12-13）
- 內容：NexTAK 原規劃為閉源時，TAK 相容功能只依公開協定、公開文件與實機封包實作。改為 GPL 開源後由 ADR-014 取代。
- 不變的原則：TAK 互通靠公開的資料格式與網路協定（CoT、TAK Protocol、TLS 連線、REST API）；每項結果以官方 TAK Server 5.x 與 ATAK 實機錄製做回歸測試，記入 TAK-COMPATIBILITY.md。

## ADR-006：設置文件與建置變更同步

- 狀態：Accepted（Mao，2026-12-13）
- 決策：任何建置或設定變更，同一個 PR 內必須更新 `docs/SETUP.md` 與 `docs/PLATFORM-GAPS.md`。寫入 AGENTS.md §2，作為 PR 審查第一個檢查項。

## ADR-007：資料層採事件溯源

- 狀態：Proposed
- 背景：AAR 回放、離線補傳、時間誤差提示、離線權限撤銷都需要完整歷史。
- 提議：所有同步物件的變更以不可變事件存入 SQLite（伺服器端 PostgreSQL ＋ PostGIS），即時狀態由事件推導。每個事件帶穩定識別碼、來源裝置、版本與時間。
- 驗證條件：Phase 1 以 AC-09（重建指定時間狀態）與 AC-13（離線同步）驗證。

## ADR-008：TAK 相容集中在獨立閘道模組

- 狀態：Proposed
- 提議：CoT XML、TAK Protocol v1、Data Package、Mission API 用戶端集中在 `core/` 一個 Rust crate；其他模組只用 NexTAK 自有模型。NexTAK 專屬欄位放在 CoT 自訂 detail 節點（暫名 `__nextak`），TAK 客戶端可忽略。
- 待驗證：TAK Server 是否保留並轉送未知 detail 節點。→ 2026-12-14 以 `cot_smoke` 實測 TAK Server 5.7：巢狀 `__nextak` 與中文逐字保留（TAK-COMPATIBILITY #15，PR #3）。

## ADR-009：倉庫採專有授權

- 狀態：Superseded（2026-12-14，由 ADR-014 取代；原 Accepted，Mao 交由開發方決定，2026-12-13）
- 決策：根目錄 `LICENSE` 為專有授權（All rights reserved），NexTAK 為閉源商業軟體。
- 影響：不得引入會要求公開原始碼的授權（GPL、AGPL 等）程式碼或相依套件，除非另有決策；著作權人名稱待公司或個人主體確定後更新。

## ADR-010：Phase 0 原型的建置與套件選擇

- 狀態：Proposed
- 背景：ADR-002（Flutter ＋ Rust）需要實際的專案結構與套件才能驗證。
- 提議：
  - Rust workspace 放在 `core/`，分為 `nextak-model`、`nextak-tak`、`nextak-ffi` 三個 crate；Flutter 只透過 `nextak-ffi` 看到自有模型的 DTO，CoT 不外露（AGENTS.md §7）。
  - Flutter ↔ Rust 用 flutter_rust_bridge 2.13.0 與其內建的 Cargokit，讓 `flutter build` 自動編譯 Rust，不需另外的建置腳本。產生的綁定程式碼提交進倉庫，一般開發者不必安裝 codegen。
  - 地圖套件用 maplibre_gl（BSD-3-Clause，社群維護、版本最新）。它不支援 Windows，缺口記為 WIN-04。
  - Phase 0 暫用 OpenFreeMap 公開樣式作線上底圖，只供瀏覽，不批次下載；Phase 0.5 換成自架 PMTiles（ADR-003）。（2026-12-15 更新：OpenFreeMap 條款允許限量離線下載，改為依 ADR-021 直接使用，自架延後。）
  - CI 用 GitHub Actions，每個 PR 跑 Rust 測試、Flutter 測試與三平台建置。（2026-12-14 起 iOS 建置因 macOS runner 容量不足改為只在推送 `main` 與手動執行時跑，見 SETUP §4.5、PR #3。）
- 驗證條件：CI 三平台建置通過，Android 實機能啟動並完成 CoT 往返（integration_test）。
- 替代方案：Windows 地圖改用 WebView 或 MapLibre Native 綁定，於 Phase 0.7 決定。

## ADR-011：室內模式與多樓層平面圖

- 狀態：Proposed（功能方向由 Mao 於 2026-12-14 提出並同意設計；技術做法待確認）
- 背景：Mao 希望像遊戲地圖一樣，放大後可進入建築物，並自訂多個樓層平面圖。TAK 生態系沒有樓層概念，CoT 也沒有標準樓層欄位。
- 提議：
  - 建築、樓層、平面圖是 NexTAK 自有模型（Building、Level、FloorPlan），放在 Rust 核心，事件溯源，不依賴 MapLibre 型別（AGENTS.md §7）。
  - 平面圖兩種來源：點陣（PNG、JPG、PDF 轉圖，兩點或三點控制點對齊，以 MapLibre image source 顯示）與向量（IMDF 分類觀念的 GeoJSON，可匯入 IMDF 套件與 GeoJSON）。
  - 建築外觀用 MapLibre fill-extrusion 2.5D 顯示，不等 3D 引擎選型。
  - 樓層以 ordinal 整數排序、名稱自訂。
  - 人員不標示樓層（自動與手動都不做）：氣壓計常差一層、室內 GPS 不準、攻堅時無暇手動回報，錯誤樓層比沒有更危險（Mao 2026-12-14 決定）。樓層只用在建立者明確指定的標記、繪圖、任務上。
  - TAK 互通：物件樓層放在 `__nextak` 自訂 detail，可選附加到 remarks；`hae` 不拿來編碼樓層。原版 ATAK 只顯示平面位置，記錄於 TAK-COMPATIBILITY.md。
  - 分享：Data Package 傳完整建築資料；另提供每層 KMZ GroundOverlay 匯出給 ATAK。
  - PDF 轉圖用各平台內建 API，不新增相依套件。
- 替代方案：
  - 把樓層編進 `hae`：ATAK 會顯示錯誤高度，且與真實高度衝突，不採用。
  - 只支援 IMDF：多數使用者手上只有圖片或 PDF 平面圖，門檻太高，不採用。
  - 等 3D 引擎再做：會延後到 Phase 4，2.5D 已足夠操作，不採用。
  - 以氣壓計自動推估人員樓層：常差一層，攻堅時誤讀風險高於沒有資訊，不採用。
  - 手動回報人員樓層（含小隊長代設、快速鍵、時效標示）：攻堅時沒有餘力操作，資料很快過時，不採用。
- 驗證條件：AC-15 在 Android 通過；TAK-COMPATIBILITY.md #15、#16 實測。
- 影響：PRD §3.11、ARCHITECTURE §4.5、ROADMAP Phase 1（1.1 室內模式）、TEST-PLAN AC-15、PLATFORM-GAPS WIN-05。
## ADR-012：傷患回報（MIST、9-Line）以自有模型為主、標準文字為共通輸出

- 狀態：Accepted（功能方向由 Mao 於 2026-12-14 提出；2026-12-17 依 Mao「自行安排並持續開發」實作第一版，見 CASUALTY-REPORT.md 狀態列）
- 背景：現場填 9-Line 與 MIST 費時易錯。Mao 看到以圖示點選受傷部位與傷情、送出格式化標準文字的做法，希望 NexTAK 也有。收件人可能是 NexTAK、ATAK，或只用 Meshtastic 的人；Mesh 單封包約 200 位元組。
- 提議：
  - Casualty（含 MIST）與 EvacRequest（9-Line）是 NexTAK 自有模型，放在 Rust 核心，事件溯源（ADR-007）。
  - 共通輸出是英文標準縮寫文字，有多行（網路、聊天）與單行精簡（Mesh，每則 ≤ 200 位元組）兩種；同一套文法也是機器格式，NexTAK 可解析回結構化資料。格式化與解析放在核心，三平台共用。
  - TAK 互通分兩步：先送 GeoChat 文字（沿用已實測通過的群組聊天）；ATAK 的 MEDEVAC CoT 標記（detail 內 `_medevac_`）依實機錄製實作，實機錄製驗證前不上線。NexTAK 專屬完整資料放 `__nextak`。
  - Mesh 不送 CoT，只送精簡文字，讓一般 Meshtastic 使用者也能讀。（ADR-013 提議修正：Mesh 上改以 TAK GeoChat 送精簡文字、9-Line 另以 V2 CASEVAC 送出；一般 Meshtastic 文字改為選用。）
  - 不自動判定後送等級；生命徵象數值選填；不設姓名欄位。
  - 第 8 行代碼 A–E 不變，UI 顯示在地化名稱（我方軍人、我方平民、他方軍人、他方平民、戰俘或被拘留者），「我方」由團隊設定。
  - 時間一律帶軍用時區字母（如 `1430Z`、`2230H`），傳出時區可設定；收件端換成自己的顯示設定。
  - 輸出文字不加演習標示（如 `EX`）；演習只記在模型的所屬 Exercise，供保存政策與 AAR 使用。
  - 以上輸出語言、第 8 行、時間、不加演習標示四點由 Mao 於 2026-12-14 決定。
- 替代方案：
  - 只做 ATAK MEDEVAC CoT：非 TAK 使用者與 Meshtastic 使用者看不到，且 CoT 細節須先實測，不採用。
  - 輸出中文或中英對照：Mesh 長度約增為 2–3 倍，外部後送單位看不懂；收件端 NexTAK 本來就會以中文顯示，不採用（Mao 2026-12-14 決定）。
  - Mesh 傳二進位壓縮格式：更省頻寬，但一般 Meshtastic 使用者無法閱讀，不採用。
  - 依傷勢自動建議後送等級：判斷錯誤的後果嚴重，交由人決定，不採用。
- 驗證條件：AC-16 在 Android 通過；TAK-COMPATIBILITY.md #17–#19 實測。
- 影響：PRD §3.12、`docs/CASUALTY-REPORT.md`、ARCHITECTURE §4.6、ROADMAP 1.2 與 2.x、TEST-PLAN AC-16、SECURITY §2。

## ADR-013：內建 Meshtastic，不依賴 Meshtastic App 或 ATAK 外掛

- 狀態：Proposed（方向由 Mao 於 2026-12-14 提出；技術做法待確認）
- 背景：Mao 希望 Mesh 功能直接內建，不靠外掛。互通目標（Mao 2026-12-14 修正）是「Meshtastic 電台＋外掛（或 App 2.8 的 TAK 功能）＋ATAK」這個組合；不需要和 Meshtastic App 本身的聊天互通，但要能掃 Meshtastic 頻道 QR code 加入對方頻道。Meshtastic 舊 ATAK 外掛已停用，App 2.8 改為手機上的本機 TAK 伺服器，韌體 2.8 加入 TAK 模組與 V2 封包（埠 78，zstd 字典壓縮）。Meshtastic 韌體、App、protobuf 定義、TAKPacket-SDK（含字典）與官方函式庫全部為 GPL-3.0（2026-12-14 查證）。Mao 同日決定 NexTAK 改為開源（授權見 ADR-014），因此可直接使用這些成果。
- 提議：
  - NexTAK 直接當 Meshtastic 電台的用戶端，經 BLE、USB 序列、TCP（埠 4403）連線；新 crate `nextak-mesh` 放在 Rust 核心，Transport Adapter 只送收位元組。
  - 互通以 TAK 封包為主：V2（埠 78）給 Meshtastic App 2.8／韌體 2.8 的 ATAK 使用者（位置、聊天、標記、圖形、路線、9-Line、緊急、任務）；V1（埠 72）給舊外掛與韌體 2.7 以下（位置、聊天）；NexTAK 之間額外資料走私有埠 256。一般 Meshtastic 文字（埠 1）只作選用。
  - 依自己電台韌體版本選 V1 或 V2，兩者都接收；網路上有 V1 節點時位置與聊天另送 V1。
  - 支援掃描、讀取或貼上 Meshtastic 頻道分享網址（`https://meshtastic.org/e/#…`，內含頻道組與 LoRa 設定）加入頻道，也能產生同格式 QR。
  - NexTAK 內提供最小電台設定（區域、頻道與頻道網址匯入、名稱、角色、TAK 模組隊伍顏色與職務、廣播間隔），使用者不必裝 Meshtastic App。
  - 兩階段（Mao 2026-12-14）：A 階段直接用官方 TAKPacket-SDK（Kotlin）、官方 protobuf 與字典在 Android 測試互通；B 階段在 Rust 核心寫 `nextak-mesh` 自有實作（protobuf 由官方 .proto 產生、V2 以 Rust 自行實作、字典照用），以 A 階段實機封包與 SDK 測試資料驗證位元組一致後取代 A。前提是 NexTAK 授權與 GPL-3.0 相容（ADR-014）。
  - 聊天與精簡文字內容每則 ≤ 200 位元組（沿用 ADR-012）；V2 每則 ≤ 225 位元組，超過先去 remarks，再不行則不送並提示。
- 待決事項：
  1. V2 壓縮字典（唯一無法自行替換的部分，Mao 2026-12-14）：A 階段直接內附；App Store 版改為首次使用時下載或由團隊 Data Package 發放字典，沒有字典時送出改用未壓縮 `0xFF`（官方測試範例 92% 放得下）。Mao 2026-12-14 決定暫不聯絡 Meshtastic 申請寬鬆授權或 App Store 例外（草稿保留，MESHTASTIC.md §3.2、附錄 A）。
  2. iOS App Store 與 GPL：B 階段後 iOS 版只剩字典一個 Meshtastic GPL 檔案，依第 1 點處理（IOS-08，隨 ADR-014）。
  3. V1、V2 雙送是否造成 ATAK 重複顯示，依 Phase 0.6 實測決定。
- 替代方案：
  - 繼續靠 Meshtastic App ＋ 其本機 TAK 伺服器，NexTAK 以 TAK 用戶端連上：要多裝一個 App，iOS 與 Windows 行為不同，且 NexTAK 專屬資料（樓層、傷患結構）無法經過，不採用（Mao 2026-12-14 要內建）。
  - 以一般 Meshtastic 資料（文字、航點）為主：ATAK 端看不到，不符合互通目標；Mao 2026-12-14 明確表示不需要和 Meshtastic App 本身互通，改為選用。
- 2026-12-14 更新（ADR-015）：Mao 決定三種 Mesh 後端擇一使用，並把和原生 Meshtastic App 互傳改為使用者選項：設定裡可逐項開啟「可讀文字副本」（一般文字埠 1），預設關閉；TAK 資料本身就是隔離層。
- 驗證條件：AC-04 與 AC-17 在 Android 通過；TAK-COMPATIBILITY #20–#24 實測。
- 影響：`docs/MESHTASTIC.md`、PRD §3.6、ARCHITECTURE §4.3 與 §4.7、TAK-COMPATIBILITY #20–#24、ROADMAP 0.6、TEST-PLAN AC-04 與 AC-17、PLATFORM-GAPS IOS-07 與 WIN-01、SECURITY、SETUP §7 與 §8。取代 ADR-004 中「Meshtastic 走 ATAK 外掛」的隱含做法（ADR-004 本身不變）；修正 ADR-012 的 Mesh 送出路徑（見上）。

## ADR-014：全專案改為 GPL-3.0-or-later 開源

- 狀態：Accepted（開源由 Mao 於 2026-12-14 決定，套用整個專案）。以下標「待確認」的細項仍為 Proposed，需 Mao 確認；正式公開發布前請懂軟體授權的律師審閱一次。
- 取代：ADR-005、ADR-009（專有授權）。
- 背景：Mesh 互通需要的 Meshtastic protobufs、TAKPacket-SDK（含 V2 zstd 字典）都是 GPLv3（2026-12-14 查各倉庫 LICENSE 確認；Meshtastic 為 GPL-3.0-only）。改為 GPL 相容授權後可直接把它們當相依套件使用，互通更有保障；開源也讓使用單位能自行審查與建置。

### 1. 授權選擇

- **整個倉庫採 GPL-3.0-or-later**（`apps/`、`core/`、`adapters/`、`packages/`、`services/`、`tools/`、文件）。`LICENSE` 為 GPLv3 全文，著作權與商標聲明在 `NOTICE.md`，Rust crate 的 `license` 欄位為 `GPL-3.0-or-later`。
- 為什麼是 GPLv3：使用 GPLv3 元件的作品必須以 GPLv3 散布；GPL-2.0-only 與 GPLv3 不相容。
- 為什麼是「or-later」：與 GPL-3.0-only 的元件結合時整體仍以 GPLv3 散布，沒有衝突；將來若相依元件改用新版 GPL，也不用回頭改授權。由於貢獻者要簽 CLA（§6），著作權人仍保有日後調整授權的能力。
- 為什麼現在不用 AGPL：AGPL 主要影響伺服器。NexTAK Server 尚未開工，App 與核心用 AGPL 沒有額外好處。房間伺服器（`services/nextak-room-server/`）開工時已決定採 AGPL-3.0-or-later（ADR-030）；GPLv3 §13 允許兩者結合。

### 2. 開源後的做法

- 直接使用 TAK Protocol 的 `.proto`（takproto）、Meshtastic protobufs、TAKPacket-SDK 與 V2 zstd 字典作為相依元件（細節見 ADR-013 與 `docs/MESHTASTIC.md`）。
- 測試床可以把 TAK Server 的設定範本、腳本與 Docker 設定提交進倉庫（憑證與金鑰仍禁止提交，SECURITY.md §1）。
- 第三方元件保留原著作權與授權聲明，在 `docs/SETUP.md` §7 記錄版本、授權與位置，並放在可辨識的獨立模組，以便 iOS 版本依 §3 處理。
- TAK 相容項目一律以實機錄製為準（TAK-COMPATIBILITY.md 的「實測」欄）。

### 2A. iOS 的自有元件（Mao 2026-12-14 決定）

- 含第三方 GPL 元件的 Mesh 與 TAK 功能，先在 Android 與 Windows 提供並實機驗證。
- iOS 版以 NexTAK 自有元件提供同樣功能，並以 Android 版的輸出與公開測試資料做位元組一致性與互通回歸測試（ROADMAP 0.11）。
- 規則：每一項第三方 GPL 元件在 `docs/SETUP.md` §7.1 記錄，「iOS」欄填「排除（待自有元件）」；iOS 自有元件完成後改填取代它的模組與驗證結果。
- 例外：本身就是互通標準的資料（例如 V2 zstd 字典）無法另做而保持相容。App Store 版改為首次使用時下載字典，沒有字典時送未壓縮封包（Mao 2026-12-14，見 ADR-013 與 MESHTASTIC.md §3.2），並記入 IOS-08。

### 3. Apple App Store 衝突與因應

- 問題：App Store 使用條款對下載的 App 加了 GPL 不允許的額外限制（裝置數量、DRM 等）。GPL 程式碼的任何一位著作權人都可以要求下架。
- NexTAK 自有程式碼：著作權人可以依 GPLv3 §7 加上「允許經 App Store 散布」的額外許可。**待確認**：Mao 同意後，把例外條文寫入 `NOTICE.md`；這需要所有貢獻者的著作權都可由 NexTAK 授權（§6 CLA）。
- 第三方 GPL 元件：NexTAK 無法替別人加例外，所以 iOS 版不包含，改用 NexTAK 自有元件或以 cargo feature 排除該功能（§2A）。
- iOS 版本與 Android 的功能差異記錄為 PLATFORM-GAPS IOS-08，依 §2A 逐項補齊。
- 其他上架管道：Google Play 與 GPL 沒有衝突；Windows 以 MSIX 或安裝檔直接散布沒有衝突，上架 Microsoft Store 前另行確認條款。

### 4. 第三方授權相容

| 授權 | 可否使用 | 備註 |
|---|---|---|
| MIT、BSD、ISC、Zlib、0BSD、Unlicense、Unicode-3.0、Apache-2.0、MPL-2.0、LGPL | 可，免核准 | Apache-2.0 只與 GPLv3 相容，所以 NexTAK 不能選 GPLv2 |
| GPL-2.0-or-later、GPL-3.0、GPL-3.0-or-later | 可，免核准 | 記錄在 SETUP.md §7 |
| AGPL-3.0 | 需 Mao 核准 | 會讓該部分帶有網路服務公開原始碼義務 |
| GPL-2.0-only | **不可** | 與 GPLv3 不相容 |
| 閉源 SDK、只有二進位的函式庫 | 需 Mao 核准 | 只有作業系統元件（GPL 的「系統程式庫」例外）可以；其他會使散布違反 GPL |
| 圖資、字型、圖示（ODbL、CC BY、CC BY-SA 等） | 依各自條款 | 屬資料或素材，與程式授權分開判斷 |

### 5. 散布義務

- 每一個對外散布的 App 版本，都要有對應的原始碼可取得：以 git tag 標記與該版本完全一致的原始碼，並在 App 的「關於」頁與商店說明附上原始碼連結。
- App 內提供授權頁，列出 NexTAK 的 GPL 授權與所有第三方授權（Flutter `showLicensePage` 加上 Rust 相依套件清單）。
- 給客戶的客製版本同樣是 GPL：客戶有權取得原始碼並再散布。

### 6. 外部貢獻

- 待確認：外部貢獻者須簽 CLA（授權 NexTAK 著作權人以任何授權再授權其貢獻），而不只是 DCO。這樣 §3 的 App Store 例外與授權調整才可行。

### 7. 商業模式

開源不影響收費，收入來源為：

- 在 Google Play（及 App Store）販售或訂閱官方建置版本；GPL 允許收費，他人自行編譯不受限制。
- 代管服務：NexTAK Server 雲端代管、公共連線服務、加密備份。
- 政府、軍警、搜救單位的導入、客製開發與系統整合。
- 教育訓練、技術支援與長期支援（LTS）版本。
- 與 Mesh 電台等硬體搭配銷售（預先設定、配對好的套組）。

NexTAK 商標（衍生版本不得使用 NexTAK 名稱與標誌，`NOTICE.md`）、官方建置的簽署與更新管道、服務品質是主要保護。商標註冊列在 ROADMAP 0.9。

### 8. 替代方案

- 維持閉源（ADR-009）：Mesh 互通元件無法直接使用，速度較慢。Mao 選擇開源，不採用。
- GPL-3.0-only：日後若要相容新版 GPL 需再改授權，不採用。
- 全專案 AGPL-3.0：見 §1，伺服器開工時再評估。
- MIT、Apache-2.0 等寬鬆授權：不能使用 GPL 元件，不採用。

### 9. 影響

- `LICENSE`、`NOTICE.md`、`README.md`、`AGENTS.md` §4、`core/Cargo.toml` 與 crate 說明、`core/README.md`、`services/testbed/README.md`。
- ADR-004 重評後維持；ADR-013（Meshtastic）直接使用 Meshtastic protobufs、TAKPacket-SDK 與 V2 字典。
- PRD §1、§9、§10；ROADMAP 0.9 與風險登錄；TAK-COMPATIBILITY；CASUALTY-REPORT §5.2；SECURITY §3、§4；PLATFORM-GAPS IOS-08；SETUP §2、§5、§7、§9。
- ADR-003、ADR-007、ADR-008 不受影響；ADR-008 的 TAK 閘道獨立模組也是 §3 iOS 排除第三方元件的切分點。

## ADR-015：Mesh 後端三選一、可讀文字副本、Reticulum 多實體層設定

- 狀態：Proposed（方向由 Mao 於 2026-12-14 提出；技術做法待確認）
- 背景：交接文件 3.5 規劃 Meshtastic、MeshCore、Reticulum 各以獨立 Transport Adapter 接入，並有一般、智慧備援、持續 Mesh 三種模式，但沒有細部設計。Mao 2026-12-14 提出：三種 Mesh 擇一分開用；Meshtastic、MeshCore 讓既有原生使用者可以互傳，TAK 資料原生 App 看不懂，正好當隔離層，在設定裡選擇是否另送人看得懂的文字；Reticulum 再加上通訊鏈路的自由選擇（排序、封包大小、SF、CR 等），讓使用者依自己的硬體直覺地組出離網、多實體層網路。
- 查證（2026-12-14）：同一塊 LoRa 板一次只能刷 Meshtastic、MeshCore Companion 或 RNode 其中一種韌體。MeshCore 韌體 MIT，Companion 協定公開，有可登記的頻道資料封包（≤ 165 位元組）。Reticulum 官方實作與 LXMF 改用 Reticulum License（MIT 加「不得用於蓄意傷害人類的系統」與「不得用於 AI 訓練資料」兩條限制），與 GPL-3.0 不相容；官方 App Sideband 為 CC BY-NC-SA；有獨立 Rust 實作 LXMF-rs／Fabric（EPL-2.0，GPL 次要授權）與 Reticulum-rs（MIT）。
- 提議：
  1. **Mesh 後端三選一**：同一時間只啟用 Meshtastic、MeshCore、Reticulum 其中之一（或關閉）；團隊 Data Package 可帶建議後端與頻道設定。
  2. **可讀文字副本**：每個後端的設定可逐項開啟聊天、標記、傷患回報、緊急求救、位置的文字副本，讓原生使用者看得懂；預設全部關閉（「隔離」）。文字固定英文縮寫（沿用 ADR-012）。原生使用者的文字一律接收，但不自動上圖。NexTAK 之間以內容雜湊去重。UI 一律稱「可讀文字副本」，不稱「明文」，因為它仍經過頻道或端對端加密。
  3. **共用 TAK 編碼**：三個後端的 TAK 資料都用 TAKPacketV2 線上格式；MeshCore 走頻道資料封包（開發期 data type `0xFF00`，發布前登記），Reticulum 走 LXMF 自訂欄位。
  4. **Reticulum 多實體層設定**（Mao 2026-12-14 補充：直接做成進階設定）：App 只管四類介面：LoRa（RNode，藍牙或 USB）、區網（自動探索或 UDP；光纖、網路線、Wi-Fi、HaLow 等由外部硬體轉成 IP）、遠端 TCP、序列／KISS；多實體層混用靠 Reticulum 跨介面選路。三平台同一套設定邏輯：手機預設角色為終端，Windows 電腦預設為中繼或閘道（可同時接多台 RNode 與有線網路）。主要／備援／只收不發三組拖拉排序（NexTAK 控制介面啟停，有選路偏好時再對應）；LoRa 全部欄位（頻率、BW、SF、CR、功率）直接顯示並即時試算空中時間，預設組合只是輔助按鈕；每則資料上限依介面速率分級（Reticulum MTU 500 不改）；角色選單對應中繼與介面模式；網段名稱與密碼（IFAC）；無線電靜默總開關；設定檔匯入匯出。全隊設定一致靠「通訊設定 QR」：建立後任何成員都能分享，不分主從（Mao 2026-12-15）。
  5. **Reticulum 實作與授權**：不用官方 Python 實作；A 階段包裝獨立 Rust 實作（首選 LXMF-rs／Fabric）；不打包官方 Python 實作（AGENTS.md §4）。
  6. **通訊模式**：智慧備援為預設；Reticulum 內部自己跨介面選路，對傳輸管理而言仍是一個 Mesh 後端；第一階段單一路徑。
- 替代方案：
  - 三種後端同時啟用並自動橋接：複雜度與電量難以預測，團隊也很難知道訊息實際走哪裡；改列後續研究。
  - 一律另送可讀文字（不設開關）：失去隔離層，空中時間加倍，不採用。
  - Reticulum 直接嵌入官方 Python 實作（例如 Chaquopy）：授權與 GPL 不相容，且「傷害人類」條款對戰術 App 有法律不確定性，不採用。
  - Reticulum 只開放原始參數（直接顯示設定檔欄位）：違背「讓一般人直覺使用」的目標；保留為進階頁。
- 已決定（Mao 2026-12-15，照建議）：Reticulum 先採 LXMF-rs／Fabric，實測不合用再換 Reticulum-rs；律師意見延到正式發布含 Reticulum 的版本前（併 ROADMAP 0.9）；MeshCore 開發期用 `0xFF00`，對外發布前申請正式編號；全隊設定靠通訊設定 QR，任何成員都能分享。
- 已決定（Mao 2026-12-14）：RNS 1.6.2 網路戳記不等 LXMF-rs，由 NexTAK 自行實作（ROADMAP 2.3.1a）；NexTAK 的 Reticulum 自有程式一律以「功能等於或優於原版、可與官方 Reticulum／Sideband 互通」為驗收標準（TEST-PLAN AC-23）。
- 待決事項：見 `docs/COMMS.md` §11（Rust 實作選擇、律師意見、MeshCore data type 登記、Reticulum 團隊分送方式、Sideband 位置格式、跨後端橋接、LoRa 預設值）。
- 驗證條件：AC-18、AC-19、AC-20 在 Android 通過；TAK-COMPATIBILITY #25–#27 實測。
- 影響：新增 `docs/COMMS.md`；修正 ADR-013 與 `docs/MESHTASTIC.md`（原生 Meshtastic App 互通改為可讀文字副本選項）；PRD §3.5、§3.6；ARCHITECTURE §4.3、新增 §4.8；TAK-COMPATIBILITY #25–#27 與差異表；ROADMAP 0.6.6、Phase 2（2.1–2.3）、風險登錄；TEST-PLAN AC-18–AC-20；PLATFORM-GAPS IOS-09、IOS-10、WIN-01；SECURITY；SETUP §5.2、§7、§8；AGENTS.md §4。

## ADR-016：類比對講機傳輸（KISS TNC、音訊數據機、APRS）

- 狀態：Proposed（方向由 Mao 於 2026-12-14 同意；技術做法待確認）
- 背景：Mao 想起 TAK 有可接寶鋒（Baofeng）對講機的外掛。查證（2026-12-14）：BTECH UV-PRO、UV-50PRO 內建藍牙 KISS TNC，BTECH 有官方 ATAK 外掛；TAK 產品中心的 HAMMER 外掛以軟體音訊數據機經語音通道傳 TAK 資料，搭配 Digirig 等音源線可接一般對講機；aprscot（Apache-2.0）把 APRS 轉成 CoT。台灣業餘無線電須持執照、不得加密、非列舉數據碼須報備。Mao 2026-12-14 定下原則：NexTAK 是國內外通用的 App，任何設定都不依特定國家法規設限，力求功能完整，只顯示提示語。
- 提議：
  1. 新增獨立的對講機傳輸（新 crate `nextak-radio`：AX.25、KISS、APRS 編解碼、1200 bps AFSK 軟體數據機），**不是 Mesh 後端**，可和任一 Mesh 後端同時啟用。
  2. 兩種硬體走同一套 1200 bps AFSK AX.25：內建 TNC 的對講機以藍牙 KISS 連線；一般對講機以音源線接 NexTAK 內建數據機，VOX 或序列埠 PTT。
  3. **兩層設定，全部可自由開關**：TAK 資料（TAKPacketV2，預設開）、加密 TAK 資料（團隊金鑰，預設關）、APRS 可讀文字副本（位置、緊急求救、傷患回報預設開；聊天、標記預設關；傷患回報超過 67 字元拆成多則）。
  4. **法規只做提示語、不設限**（Mao 2026-12-14）：首次啟用、呼號、加密、TAK 資料、頻率與功率旁顯示提示語，提醒自行遵守當地法規與取得執照；不鎖加密、不鎖二進位、不強制呼號格式。Reticulum 也可以把對講機當 KISS 介面使用，旁邊顯示加密提示語。
  5. 智慧備援順序：網路 → Mesh → 對講機；對講機預設只承載緊急求救、傷患回報、位置。
  6. 收到的 APRS 位置、訊息、物件轉成 NexTAK 模型顯示。
  7. 與 ATAK＋BTECH 外掛、ATAK＋Hammer 的互通：實機錄製後再決定是否列為驗收項目。
- 替代方案：
  - 做成第四種 Mesh 後端（四選一）：對講機與 LoRa 電台不搶硬體，用途互補（隊內 Mesh、對外 APRS），強制擇一沒有好處，不採用。
  - 依國家法規鎖定功能（例如業餘模式禁止加密與二進位）：NexTAK 是國內外通用的 App，各國規定不同，使用者也可能持有專用頻率執照；Mao 2026-12-14 決定只顯示提示語，不採用。
  - 只支援內建 TNC 的對講機：多數人手上是一般 UV-5R，音訊數據機門檻低，兩者共用同一套協定，成本不高，不採用。
- 驗證條件：AC-21 在 Android 通過；TAK-COMPATIBILITY #28–#30 實測。
- 影響：`docs/COMMS.md` §8、§9、§10、§11；PRD §3.5；ARCHITECTURE §4.8；TAK-COMPATIBILITY #28–#30；ROADMAP 2.4；TEST-PLAN AC-21；PLATFORM-GAPS IOS-11；SECURITY；SETUP §5.3、§8。

## ADR-017：介面可切換英文與繁體中文（i18n）

- 狀態：Proposed（需求由 Mao 於 2026-12-14 提出：「這整個 APP 系統上都要可以切換英文／繁體中文」；技術做法待確認）
- 實作進度（2026-12-17）：第 1–3 點已依本提議實作（ROADMAP 0.12）；設定頁位於主畫面「更多」→「設定」（ADR-026 起；原為右上齒輪），「關於與更新」移入設定頁。Android 13 以上與 iOS 的系統「App 語言」設定也可用，App 內「跟隨系統」跟著它。
- 背景：NexTAK 是國內外通用的 App（Mao 2026-12-14），使用者與合作單位不一定看得懂中文。目前原型的介面字串直接寫在 Dart 與 Rust 程式碼裡，越晚改越貴。
- 提議：
  1. **語言**：英文（`en`）與繁體中文（`zh-Hant`，台灣用語）兩種，三平台同一套。預設跟隨系統語言：系統為繁體中文時用 `zh-Hant`，其他一律英文。設定頁可隨時切換「跟隨系統／English／繁體中文」，切換後立即生效、不需重開 App，選擇存在本機。
  2. **Flutter 做法**：用官方 `flutter_localizations` 與 `intl`，字串放在 `apps/nextak/lib/l10n/` 的 ARB 檔（`app_en.arb` 為範本、`app_zh_Hant.arb`），以 `flutter gen-l10n` 產生 `AppLocalizations`。日期、時間、數字、單位用 `intl` 依語言格式化。缺翻譯時退回英文，CI 檢查兩個 ARB 的鍵一致。
  3. **Rust 核心不輸出任何使用者看得到的文字**：錯誤與狀態一律回傳錯誤碼或列舉（例如 `CotError::MissingAttribute { name }`），由 Flutter 依目前語言轉成文字；Rust 的 `Display` 與日誌訊息只給開發者看，用英文。
  4. **使用者內容不翻譯**：呼號、聊天內容、標記名稱、樓層名稱等使用者輸入的資料原樣顯示。
  5. **與既有設計的關係**：
     - MIST、9-Line 送出的文字固定為英文標準縮寫，與介面語言無關（ADR-012）；只有接收端 NexTAK 的顯示文字（解析後的欄位名稱、第 8 行在地化名稱、時間換算）依介面語言顯示。縮寫字典因此要有英文與繁中兩種顯示名稱。
     - 可讀文字副本（ADR-015）與 APRS 副本（ADR-016）的送出內容固定英文縮寫，不隨介面語言改變，以免同一隊伍收到兩種語言。
     - 法規提示語（COMMS.md §8.5）與所有警告、確認對話框都要有中英兩版。
     - TAK 互通字串（CoT type、`__chat` 聊天室 id 等）是協定資料，不翻譯；ATAK 依手機語言顯示的聊天室名稱只當顯示名稱用（TAK-COMPATIBILITY #9）。
  6. **系統整合**：Android 13 起的「個別 App 語言」需 `locales_config.xml`；iOS 需在 Info.plist 宣告 `CFBundleLocalizations`（en、zh-Hant），系統設定才會出現 App 語言選項；Windows 只用 App 內切換。實作時依 AGENTS.md §2 更新 SETUP。
- 原型中寫死、需改為 ARB 的字串（2026-12-14 盤點）：
  - `apps/nextak/lib/home_page.dart`：「CoT 測試」、「CoT 往返成功」、「錯誤：…」、「解碼結果與原始資料不一致」。
  - `apps/nextak/lib/map/nextak_map.dart`：「此平台尚未支援地圖（見 docs/PLATFORM-GAPS.md WIN-04）。其他功能仍可使用。」
  - `core/nextak-tak/src/error.rs`、`cot.rs`：`CotError` 的中文錯誤訊息，改為英文開發者訊息加錯誤碼，UI 文字移到 ARB。
- 替代方案：
  - 只做中文：不符合國內外通用的方向，不採用。
  - 字串放在 Rust 核心統一管理：Flutter 的 `intl` 已處理複數、日期與即時切換，Rust 再做一套會重複，不採用。
  - 加入簡體中文或其他語言：架構支援，目前不做，之後依需求新增 ARB。
- 驗證條件：AC-22 在 Android 通過；iOS、Windows 同步。
- 影響：PRD §3.13、ARCHITECTURE §1 與 §4.9、ROADMAP 0.12、TEST-PLAN AC-22、CASUALTY-REPORT、COMMS.md §8.5、AGENTS.md §7、SETUP（實作時）。

## ADR-018：可選的內建雲端場次伺服器（NexTAK Cloud）

- 狀態：Proposed（需求由 Mao 於 2026-12-14 提出：可選內建伺服器，讓一般用戶可以直接使用。同日討論後 Mao 決定：場次三狀態、陣營隔離要主辦方視角、雲端放日本、TAK 整合採下列第 5 點、不做聯邦）
- 背景：一般使用者不會架 TAK Server，需要「掃 QR 即加入」的官方雲端場次來降低門檻。NexTAK 目前的連線方式（區網、Mesh、對講機、自己的 TAK Server）對一般使用者仍偏難；PRD §2 早已列出 NexTAK Cloud 與「公共服務」部署方式，但沒有設計。
- 提議（細節見 `docs/CLOUD.md`）：
  1. 官方代管的雲端場次伺服器，**可選**；所有既有連線方式照舊且永遠免費。
  2. 組織者建立場次，隊員掃 QR 或點連結加入，不需帳號；只有組織者需要帳號。場次有待命、進行中、已結束三種狀態（已結束時強制停止所有位置分享並封存供 AAR）；可分小隊與陣營，陣營隔離以每陣營一把金鑰實作，HQ 看全部；可要求成員分享位置、可設只有管理員能發言的頻道。
  3. 端對端加密預設開啟：場次金鑰經 QR 或連結 `#` 片段發送，不經伺服器；移除成員時輪替金鑰；之後評估 MLS（RFC 9420）。
  4. 雲端是傳輸管理中的一種傳輸（`nextak-cloud`），可與 Mesh 智慧備援並用。
  5. TAK 整合（Mao 2026-12-14）：NexTAK 必須能加入一般 TAK Server（輸入伺服器資訊、匯入憑證）並與 ATAK 離網互通；官方雲端本身相容 TAK Server 協定，ATAK、iTAK、WinTAK 匯入 Data Package 即可加入場次；每個場次選「NexTAK 加密場次」（端對端，只有 NexTAK）或「TAK 相容場次」（TLS，伺服器讀得到）；不做伺服器聯邦。定位是以更友善的操作逐步取代部分 TAK 使用，ATAK 能加入是推廣入口。
  6. 官方雲端與自架使用同一支開源房間伺服器；自架無人數方案限制（2026-12-22 由 ADR-030 修訂範圍）。
  7. 房間伺服器採 AGPL-3.0-or-later（ADR-030）。
  8. 官方雲端地區：日本。
- 替代方案：
  - 不做雲端，只靠自架：門檻高，一般使用者無法使用，不採用。
  - 成員裝置當 TAK 橋接：要有人一直開著橋接，ATAK 使用者也進不了 NexTAK 場次，不採用。
  - 和其他 TAK Server 聯邦：NexTAK 要取代部分 TAK 使用，聯邦意義不大；需要時 NexTAK 使用者直接加入對方 TAK Server，不採用。
  - 所有場次都端對端加密：ATAK 無法加入，不採用；改為每場次選擇。
  - 只用第三方 TAK 代管服務：無法提供 QR 加入與端對端加密的體驗，不採用。
- 驗證條件：AC-24、AC-25 在 Android 通過。
- 影響：PRD §1.3、§3.14；ARCHITECTURE §5；COMMS 傳輸清單（實作時）；SECURITY；ROADMAP 2.5、2.6、方向表與風險；TEST-PLAN AC-24、AC-25；TAK-COMPATIBILITY #13、#31；PLATFORM-GAPS；SETUP §5.4（計畫）。

## ADR-019：訂閱方案只對官方雲端資源收費，組織者付費

- 狀態：Proposed（Mao 2026-12-14 要求研究用戶訂閱；同日決定付費方式等功能都做好後再決定，以下只是研究方向。已確認：陣營隔離不列為付費功能）
- 背景：NexTAK 是 GPL 開源（ADR-014），收入來自官方建置、代管、客製、訓練、硬體（ADR-014 §7）。雲端資源有持續成本，需要可持續的收費方式，同時不能傷害開源與一般使用者的免費使用。
- 提議（細節見 `docs/CLOUD.md` §9）：
  1. 付費內容只限官方雲端提供的資源：場次人數、同時場次數、保存期限、影像中繼流量、雲端 AAR、網頁指揮所代管、客服。App 內所有功能對所有人開放，不在用戶端做付費鎖。
  2. 離線、區網、Mesh、對講機、自己的 TAK Server、自架 NexTAK Server 永遠免費、無人數限制。
  3. 方案：免費（≤ 12 人）、Pro 月訂閱依人數級距、7 天場次通行證、公益方案、組織方案。價格待 Mao 在功能完成後決定。
  4. 只有組織者付費，隊員免費加入。
  5. 付款以網頁為主，App 內購買依 Google Play、App Store 當時規則。
- 理由：GPL 程式碼的付費鎖可被自行編譯移除，也會傷害開源社群信任；雲端資源有實際成本，收費合理且無法被 fork 拿走。
- 替代方案：
  - App 買斷或 App 內付費解鎖功能：與 GPL 開源衝突（可被移除），不採用；Google Play 販售官方建置仍可另行評估（ADR-014 §7）。
  - 完全免費、靠捐款：無法支撐雲端營運成本，不採用。
- 影響：PRD §3.14、§9、§10；ROADMAP 3.2；PLATFORM-GAPS IOS-12；SETUP §5.4（計畫）。

## ADR-020：手錶、網頁指揮所、即時影像

- 狀態：Proposed（Mao 2026-12-14 要求加入規劃）
- 背景：現場人員常戴手錶、後方指揮所需要免安裝的大螢幕，無人機與手機畫面也需要回傳。PRD §3.10 已有影音需求，但沒有手錶與網頁指揮所。
- 提議（細節見 `docs/WATCH-WEB-VIDEO.md`）：
  1. 手錶：Wear OS 優先（Kotlin＋Compose 原生，經 Data Layer 連手機），再做 Apple Watch（SwiftUI）與 Garmin（Connect IQ）；功能為隊友雷達與方位、導航到標記、緊急求救、快速訊息、震動提醒、夜間紅光模式、手錶獨立 GPS 模式。手錶不跑 Rust 核心。
  2. 網頁指揮所：優先評估 Flutter Web＋Rust WASM 重用 App 程式碼，失敗時改 TypeScript＋MapLibre GL JS；只連雲端或自架 NexTAK Server，不能接 TAK Server 或 Mesh。
  3. 即時影像：手機相機以 WebRTC（WHIP／WHEP）經影像中繼（候選 MediaMTX）；影像來源不設限（Mao 2026-12-14），但無人機畫面要整合在同一個 App、不分開做（Mao 2026-12-14）：NexTAK 內建 RTMP 接收端，DJI Fly／Pilot 在區網內直接推流到 NexTAK（不需網路），再分享給全隊、可轉送雲端；遙控器 HDMI 輸出接擷取卡為補充；無人機位置用飛手手機位置或手動釘選；不用 DJI SDK；RTSP、RTMP、SRT、HLS 來源皆可；同時送出 TAK 影音 CoT 讓 ATAK 播放。影像經中繼不是端對端加密，UI 明示。
  4. 車機（Android Auto 優先、CarPlay）：需平台導航類核准，延後到 Phase 5 評估。
- 替代方案：
  - 手錶用 Flutter：Wear OS 勉強可行，Apple Watch 與 Garmin 不支援，不採用。
  - 網頁指揮所不做、只用 Windows App：失去免安裝優勢，不採用；Windows App 仍可當指揮所。
  - DJI Mobile SDK：可拿到無人機位置，但閉源，與 GPL 不相容，只能另做配套 App；Mao 決定不分開做，不採用。
- 驗證條件：AC-26、AC-27、AC-28。
- 影響：PRD §3.10、§3.15、§3.16；ARCHITECTURE §5、§5A；ROADMAP Phase 3、4、5；TEST-PLAN AC-26–AC-28；TAK-COMPATIBILITY #12、#32；PLATFORM-GAPS IOS-12、WIN-06、WIN-07、WIN-08、WEB 節；SETUP §7 候選相依。

## ADR-021：離線地圖與 ATAK 地圖來源匯入的實作方式

- 狀態：Accepted（實作；Mao 2026-12-15 同意開始寫程式，從 Phase 0.5 地圖開始）。Android 實機驗證（AC-02）通過後再標示完成。
- 背景：ADR-003 要求匯入與 ATAK 相同的地圖來源與圖資包，並能自選區域與畫質離線下載；ADR-010 原本預定 Phase 0.5 自架 PMTiles 才能離線。2026-12-15 查證 OpenFreeMap 條款已明文允許離線下載（使用者發起、每次 ≤ 3,000 張圖磚且 ≤ 50 MB、≤ 4 條連線、可辨識的 User-Agent）。
- 決策：
  1. **兩種下載引擎**：樣式網址底圖（OpenFreeMap 向量）用 MapLibre 原生離線區域，斷網時 MapLibre 自動使用；點陣圖源（ATAK 地圖來源 XML）由 NexTAK 自己下載並寫成 **MBTiles**，下載結果就是一個可分享給 ATAK 的離線圖資檔。原因：MapLibre 離線區域必須從網路取得樣式，無法用 App 內產生的點陣樣式。
  2. **自選區域與畫質**：區域＝使用者移動地圖後的目前畫面；畫質＝縮放層級，提供低（z12）、中（z14）、高（z16）、最高（圖源上限，最多 z20）四個快速選項與自訂範圍滑桿，下載前即時顯示圖磚數與容量估計。
  3. **上限與禁止清單**：OpenFreeMap 單次 3,000 張（下載前擋）且 50 MB（下載中超過自動暫停）、4 條連線；其他點陣圖源單次 100,000 張、4 條連線，並提示使用者自行確認圖源條款；`tile.openstreetmap.org` 與 Google 網域一律禁止離線下載（AGENTS.md §4）。
  4. **暫停續傳**：MapLibre 區域用其原生暫停／續傳；點陣下載每批先查 MBTiles 已有圖磚，只抓缺的，App 被關掉後也能續傳；404／204 視為沒有圖磚，其他錯誤重試後記為失敗，續傳時再試。
  5. **匯入**：ATAK `customMapSource`（XYZ、TMS `invertYCoordinate`、WMTS 樣板、QuadKey、`serverParts`）與 `customWmsMapSource`（EPSG:3857）；點陣 MBTiles、PMTiles；ZIP 地圖包與 ATAK Data Package（取出其中的 XML、MBTiles、PMTiles，略過其他檔）。解析與 SQLite、ZIP 處理放在 Rust `core/nextak-mapdata`（依公開格式自行撰寫，iOS 可包含）；錯誤只回傳錯誤碼，介面文字在 ARB（ADR-017）。
  6. **暫不自架 PMTiles**：在 OpenFreeMap 上限內足以完成 Phase 0.5；需要更大範圍或戰術樣式時再評估自架（有伺服器費用）。
- 尚未支援（之後依需求排入）：向量 MBTiles／PMTiles（需搭配樣式、字型、圖示）、EPSG:4326 方格圖源（MapLibre 只有 Web Mercator 方格）、`customMultiLayerMapSource`、KMZ、GeoTIFF、GeoPackage、DTED、在地圖上拖拉框選範圍、下載完成的完整性檢查報表。
- 替代方案：
  - 全部用 MapLibre 離線區域：點陣 XML 圖源沒有網路樣式網址，無法下載，不採用。
  - 全部由 NexTAK 自行下載：OpenFreeMap 向量圖還需要樣式、字型、圖示一起離線，重做 MapLibre 已有的功能，不採用。
  - 立即自架 PMTiles：有持續伺服器成本，OpenFreeMap 條款已允許，延後。
- 驗證條件：AC-02 在 Android 實機通過（下載 OpenFreeMap 區域與 ATAK XML 圖源區域→飛航模式→平移、縮放、標記）；TAK-COMPATIBILITY M1、M3、M4、M5 實測。
- 影響：ADR-010 的「Phase 0.5 換成自架 PMTiles」改為依本 ADR 延後；SETUP §1、§3、§4、§6、§7；PLATFORM-GAPS IOS-13、WIN-09；ARCHITECTURE §4.4；ROADMAP 0.5；TEST-PLAN AC-02；TAK-COMPATIBILITY M1、M3–M5。

## ADR-022：Android 背景連線使用前景服務

- 狀態：Accepted（實作，2026-12-15）。Android 實機驗證（背景、鎖屏 30 分鐘持續回報與收訊）通過後標示完成。
- 背景：2026-12-15 實機測試，App 進入背景後不再收發位置與訊息。Android 會凍結或回收沒有前景服務的背景程序，背景定位也受限制。
- 決策：
  1. TAK Server 或 Meshtastic 電台連線中（含重連中）時，啟動一個前景服務 `LinkService` 並顯示常駐通知；全部中斷時停止。連線、協定與計時器仍在 Flutter／Rust 端執行，服務只負責讓程序不被凍結。
  2. 服務類型：`location`（有定位權限時，背景持續定位而不需要 `ACCESS_BACKGROUND_LOCATION`）＋`connectedDevice`（電台連線且有藍牙權限時）。不用 `dataSync`（Android 15 起每日 6 小時上限）、`specialUse`（需上架審查說明）。
  3. 持有 partial wake lock，鎖屏時 10 秒回報計時器照常執行；耗電以實機量測後再決定是否提供回報間隔設定。
  4. 從最近使用的 App 滑掉時一併停止（Flutter 引擎已結束，服務留著沒有作用）；程序被系統回收後不自動重啟。
- 替代方案：
  - 另開背景 Flutter 引擎在服務中執行連線：可在 App 被滑掉後繼續，但連線狀態要在兩個引擎間同步，複雜度高，先不採用。
  - 只用 geolocator 內建的定位前景服務：無法涵蓋只連電台、未開定位的情況，且兩個連線各自開定位串流時行為不明確，不採用。
- 影響：SETUP §4.2、§5.1、§5.5；PLATFORM-GAPS IOS-05、WIN-12；ROADMAP 0.4、0.6.2。

## ADR-023：導航（開車、步行）與分享行程給隊友

- 狀態：Accepted（實作，2026-12-15，Mao 同意開始寫程式）。Android 實機驗證（AC-29）通過後標示完成。
- 背景：Mao 要求類似一般手機導航的逐步導航，開車與步行都要，斷網也能規劃路線；行程分享給隊友，隊友看到路線、即時進度與預計抵達時間，ATAK 也看得懂；抵達後路線自動從所有隊友地圖上消失（距離可設定）。不使用需付費的路線 API，也不增加伺服器費用。
- 決策：
  1. **路線引擎自行撰寫（Rust `core/nextak-route`）**：OpenStreetMap 道路資料轉成 NexTAK 自有的精簡路網檔（`.nxrg`，壓縮鄰接表＋0.01° 格網索引），以 A* 依行駛時間計算最快路線；開車依道路等級、`maxspeed`、單行道、圓環，步行依人行可通行道路（排除私人道路、高速公路）。產生逐步指示（出發、左右轉、直行、圓環、上下匝道、匯入、岔路、抵達），介面文字在 ARB（ADR-017）。iOS 可包含（無第三方 GPL）。
  2. **離線路網**：使用者在「導航 → 離線道路資料」選目前畫面範圍（最大 3°×3°），App 從 Geofabrik 下載涵蓋該範圍的最小 OSM 區域 PBF，裁切成選定範圍後轉成路網檔，刪除 PBF；也可匯入自己準備的 `.osm.pbf`。Geofabrik 下載量大（例如台灣約 320 MB），只在使用者按下後下載、不自動重試，提示用 Wi-Fi。
  3. **線上路線**：沒有離線路網時，改用 FOSSGIS 公益路線服務（`routing.openstreetmap.de`，OSRM 相容，開車與步行各一個端點）。依其條款：每秒最多 1 次（App 至少間隔 1.1 秒）、標示「© OpenStreetMap contributors」與服務來源、送出可辨識的 User-Agent；偏航重算最少間隔 15 秒。網址可在設定改成自架 OSRM。設定可選「只用離線」。
  4. **導航**：路線預覽後開始；畫面上方顯示下一個動作與距離，下方顯示剩餘距離、時間與預計抵達時間；語音提示（系統 TTS，開車在 1 km、300 m、60 m，步行在 100 m、25 m）；連續 3 次定位偏離路線（門檻＝max(40 m, 定位精度×1.5)）時重算；進入抵達半徑（20／50／100／200 m，預設 50 m）即抵達。導航中算背景連線的一部分（ADR-022 前景服務）。
  5. **分享給隊友**：路線以 CoT 路線 `b-m-r`（起點、終點、檢查點連結，`link_attr` 標示 Driving／Walking）送出，`remarks` 帶「ETA 13:42Z, 3.2 km left」讓 ATAK 也看得到進度，另以 `__nextak_nav` 帶機器可讀的進度。TAK Server：最多 100 點、每 30 秒更新。Mesh（TAK 封包 V2 路線）：最多 17 點、壓縮後超過 225 位元組時再簡化、每 5 分鐘更新、重算後最快 60 秒更新；只有 V1 的網路不送路線。過期時間＝剩餘時間×2，介於 15 分鐘到 12 小時。
  6. **抵達自動移除**：抵達或手動結束時送刪除（`t-x-d-d`＋`__forcedelete`，Mesh 送兩次），所有隊友地圖上的路線消失；可在設定關閉自動移除（只停止更新，路線到過期時間自然消失）。
- 尚未支援：地址或地名搜尋（目前在地圖長按選目的地）、轉彎限制、即時路況、多個途經點、騎乘與大眾運輸、離線路網的自動更新、接收 ATAK 建立的路線後導航。
- 替代方案：
  - 付費路線 API（Google、Mapbox 等）：有用量費用且離線不可用，不採用。
  - 在手機上嵌入既有路線引擎（如 Valhalla、GraphHopper）：體積大、需要另外的資料建置工具鏈，且部分授權或平台支援不合，不採用；之後若需要轉彎限制等進階功能再評估。
  - Overpass API 取道路資料：服務條款不鼓勵一般使用者 App 大量查詢，不採用。
  - 自架路線伺服器：有持續伺服器成本，延後。
- 驗證條件：AC-29 在 Android 實機通過；TAK-COMPATIBILITY #35、#36 實測。
- 影響：SETUP §1、§4.0、§4.2、§6、§7；PLATFORM-GAPS IOS-14、WIN-13；ARCHITECTURE §4.10；ROADMAP 1.3；TEST-PLAN AC-29；TAK-COMPATIBILITY #35、#36。

## ADR-024：Android App 內更新：GitHub Releases ＋ 固定發佈金鑰

- 狀態：Accepted（實作，2026-12-16，Mao 同意開始寫程式）。Android 實機從一版更新到下一版（AC-30）通過後標示完成。
- 背景：測試者原本要從 GitHub Actions 下載 debug APK 手動安裝，每次 CI 的 debug 金鑰都不同，常需解除安裝重裝。Mao 希望 App 能自己檢查新版、一鍵下載安裝。
- 決策：
  1. **發佈管道：GitHub Releases**（公開倉庫，不需另外的伺服器與費用）。`pubspec.yaml` 版本號改變並合併進 `main` 時，Release workflow 建置、簽署、建立 tag `v<版本>` 與 Release（SETUP §4.6）。只看正式版，不看 draft、prerelease。
  2. **固定發佈金鑰**：PKCS12、別名 `nextak`，只存在 GitHub Secrets 與產品負責人的離線備份。Android 只接受相同簽章的更新，所以金鑰就是更新的信任根。
  3. **versionCode 由版本號推算**（主×1,000,000＋次×1,000＋修），保證新版永遠比較大；workflow 拒絕不大於最新 Release 的版本。
  4. **App 端驗證**：下載大小、SHA-256（GitHub 摘要或 `.sha256` 附檔，兩者都沒有就不安裝）、套件名稱、versionCode、簽章憑證都必須相符，才交給系統安裝程式（`ACTION_VIEW`＋FileProvider，`REQUEST_INSTALL_PACKAGES`）。系統安裝程式會再驗一次簽章；App 先檢查是為了在簽章不同時顯示看得懂的說明。
  5. **檢查時機**：啟動時檢查一次（可在「關於與更新」關閉），離線或失敗不提示；也可手動檢查。不在背景定時檢查、不自動下載（使用者常在行動網路或離線環境）。
- 替代方案：
  - Google Play 內部測試或 Firebase App Distribution：需要 Google 帳號與上架設定，測試者也要加入名單；之後上架 Play 時可並行，不取代本方案。
  - 自架更新伺服器：有持續成本，GitHub Releases 已足夠。
  - PackageInstaller Session API：可做到更少點擊，但仍需使用者確認，程式較複雜；目前用 `ACTION_VIEW` 即可。
- 尚未支援：差量更新、強制更新、多 ABI（目前只有 arm64）、測試頻道（prerelease）切換。
- 影響：SETUP §1、§4.2、§4.5、§4.6、§7.2；PLATFORM-GAPS IOS-15、WIN-14；TEST-PLAN AC-30。

## ADR-025：演練「倒地與救援」

- 狀態：Accepted（實作，2026-12-17，Mao 提出並確認規則）。Android 實機通過 AC-31 後標示完成。
- 背景：訓練與演習時常有「倒地、等隊友救援、多久後恢復」的規則，靠口頭與自律容易作弊。Mao 希望倒地可由隊員自己或場上裁判標記，倒地後顯示 QR code 給前來救援的隊友掃描，恢復時間全場統一。
- 決策：
  1. **角色**：建立演練的裝置是裁判，產生 Ed25519 金鑰，私鑰只留在裁判裝置；加入演練的 QR code 帶演練代碼、救援時間、陣亡時間與裁判公鑰。
  2. **狀態**：可行動 → 倒地 → 救援中 → 可行動；倒地超過陣亡時間（可設為不限時）→ 陣亡，只有裁判能恢復。倒地者自己不能恢復。狀態存在本機，重開 App 不清除。
  3. **救援**：倒地時產生新的倒地代碼，只放在倒地者畫面的 QR code，不廣播；救援者掃描後送出「救援」事件，倒地者核對代碼後進入救援中，時間到恢復。代碼用過即失效。不檢查距離（Mao 決定）。
  4. **裁判判定**（倒地、陣亡、恢復）以裁判私鑰簽章，接收端以公鑰驗證並拒絕比上一次舊的判定（防重播）。
  5. **傳送**：同一段精簡文字 `<__nextak><ex …/></__nextak>`，經 TAK Server 為 CoT 類型 `t-x-nx-ex`，經 Mesh 為 TAK V2 原始 detail（含簽章仍在 225 位元組內）。各裝置狀態改變時廣播，非可行動時每 60 秒重送，連線恢復時也重送。離線 Mesh 與 TAK Server 都支援。
- 替代方案：
  - 由伺服器判定：最能防作弊，但離線 Mesh 時無法使用；之後雲端場次（ADR-018）可加上伺服器端紀錄。
  - 檢查救援者與倒地者距離：Mao 決定不需要（GPS 誤差與室內情境會誤判）。
- 限制：開源 App 可被修改，沒有伺服器時無法完全防止作弊；ATAK 看不到倒地狀態；Meshtastic V1 網路不送；尚未與 PRD §4 的完整演習管理（權限、AAR）整合。
- 影響：PRD §4.4；ROADMAP 1.4；SETUP §5.6、§7；TAK-COMPATIBILITY #38；TEST-PLAN AC-31；PLATFORM-GAPS WIN-15。

## ADR-026：主畫面版面與操作邏輯（地圖優先、底部操作列）

- 狀態：Accepted（實作，2026-12-17，Mao 要求大幅改善排版與操作感）。Android 實機通過 AC-32 後標示完成。
- 背景：0.2.2 的主畫面把所有功能做成上方標題列的圖示（TAK、Mesh、聊天、導航、演練、底圖、離線地圖、版本、設定），手機寬度放不下，圖示意義也不直覺；CoT 編解碼測試按鈕（開發用）佔著主畫面最顯眼的位置。
- 決策：
  1. **整面地圖**：主畫面不再有標題列，地圖延伸到狀態列下方。
  2. **上方狀態列**：一條浮動膠囊，顯示自己的呼號、隊伍色，以及 TAK、Mesh、演練狀態（綠＝正常、黃＝連線中或需設定、灰＝未連線、紅＝倒地）。點一下打開「連線」面板。導航中時導航面板在狀態列上方。
  3. **底部操作列**（拇指單手可及）：連線、聊天（未讀數）、中央大按鈕「標記」（在畫面中央準星處放標記）、導航、更多。功能增加時放進「更多」，操作列不再加格，避免再次放不下。（2026-12-17 由 ADR-029 修訂：操作列改為使用者自訂，最多 5 個常駐工具。）
  4. **地圖按鈕**在右下：圖層（底圖）、定位到我。主要觸控區一律至少 56×56 邏輯像素，戴手套也按得到。
  5. **就地操作**：長按地圖＝在該點放標記或導航；點標記＝編輯、導航、刪除。導航面板另提供「到準星位置」「到我的標記」。
  6. **設定集中**：「更多」→「設定」分組為連線、地圖、語言、關於與更新、開發者工具；CoT 測試與核心版本移到開發者工具。
  7. **本機定位**：主畫面自己取得定位（不需任何連線），沒有連線時也畫出自己的位置；第一次定位時地圖移到自己的位置。
  8. **深色戰術主題**：單一主題檔 `lib/ui/theme.dart`（低亮度底色、橄欖綠主色、狀態色固定），各頁不自訂顏色。
- 替代方案：
  - 標準 Material 底部導覽列切換多個分頁：地圖會被其他分頁蓋掉，不符合地圖優先。
  - 側邊抽屜選單：要伸到畫面左上角，單手不便，且功能藏得太深。
- 限制：Windows 尚無地圖引擎（WIN-04），主畫面同樣版面但地圖區為說明文字；尚未提供橫向（平板、車載）專用版面。
- 影響：SETUP §5（各功能入口位置）；TEST-PLAN AC-32；ROADMAP 0.13。

## ADR-027：緊急求救（與 ATAK 相容的警報）

- 狀態：Accepted（實作，2026-12-17，依 Mao「對照補齊缺少的功能」排入）。Android 實機通過 AC-33 後標示完成。
- 背景：受傷、遭遇敵情或走散時，隊員需要一個動作就讓全隊（含只用 ATAK 的隊友）看到自己的位置與狀況。TAK 生態已有一組公開的警報 CoT 類型，ATAK 收到會顯示警報並在地圖標示。
- 決策：
  1. **種類**：911（受傷或需要協助，`b-a-o-tbl`）、接觸敵情（`b-a-o-opn`）、全員集合（Ring The Bell，`b-a-o-pan`）；接收端另認得電子圍籬（`b-a-g`）與自訂（`b-a-o-c`）。取消為 `b-a-o-can`。
  2. **格式**：警報 uid 為「發出者 uid＋`-9-1-1`」，取消沿用；detail 帶 `link`（發出者 uid、`relation="p-p"`）、`contact callsign="<呼號>-Alert"`、`emergency type="911 Alert"`（取消時 `cancel="true"`）。依公開協定與實機錄製的 ATAK 行為。
  3. **發出**：「更多」→「緊急求救」，長按按鈕才送出（防誤觸）。啟動後每 30 秒以目前位置（連線回報的位置，否則手機最後定位）重送，連線恢復時立刻補送，重開 App 仍持續，直到自己取消；取消共送兩次，沒有連線時等連上再送。Mesh 不是 TAK V2 網路而沒有送出時，頁面提示。Mesh 封包內呼號超過 40 位元組時截短，確保放得進一個封包。狀態列顯示紅色「緊急」膠囊。
  4. **接收**：TAK Server 與 Mesh（TAK V2 `EmergencyAlert`）都收；地圖畫紅色大圓點，畫面上方顯示紅色橫幅（點一下移到位置），並震動提醒（同一警報重送不重複震動）；收到後 2 分鐘沒有再收到（以本機收到時間計，不受對方 stale 長短與時鐘誤差影響）或收到取消時移除；在本機關閉的警報，同種類重送不再顯示與震動，對方改種類時再顯示。自己發出的忽略。對方沒有定位（0,0）時只列在清單、不畫在地圖。
  5. **傳送路徑**：已連線的 TAK Server 與 Meshtastic 電台同時送；都沒連線時在頁面提示「沒有連線」。
- 替代方案：
  - 自訂 NexTAK 類型：ATAK 隊友看不到，不採用。
  - 點一下就送出：口袋誤觸風險高；改用長按。
- 限制：App 在背景時（Android 前景服務維持連線）收到警報不會跳系統通知或震動，要回到 App 才看得到；尚無警報音；Meshtastic V1 網路不送；尚未實測 ATAK 對 NexTAK 警報的顯示。
- 影響：PRD §3.17；ROADMAP 1.5；SETUP §5.7；TAK-COMPATIBILITY #39、#40；TEST-PLAN AC-33；PLATFORM-GAPS WIN-16（iOS 依 IOS-05、IOS-08）。

## ADR-028：演練任務模式（目標 QR code 與計分）

- 狀態：Accepted（實作，2026-12-17，Mao 提出、授權自行延伸設計）。Android 實機通過 AC-34 後標示完成。
- 背景：延伸 ADR-025 倒地與救援。訓練時常有「限時找到機密資料」「抓到目標人物」這類任務，需要客觀判定誰在時限內完成，同樣用掃實體 QR code 判定。
- 決策：
  1. **目標**：裁判在演練中新增目標（名稱最多 30 位元組 UTF-8、分數 1–999）。App 產生目標代碼，裁判以演練的 Ed25519 私鑰簽「演練代碼、目標代碼、名稱、分數、目標代碼」。QR code 為 `nextak-obj:<演練>:<目標>:<名稱 base64url>:<分數>:<代碼>:<簽章>`，可印出、截圖或直接用裁判手機顯示。抓人任務把 QR code 交給被抓的人帶著。
  2. **任務時間**：裁判按「開始任務」選時限，送出簽章的任務事件（`a="ms"`，`w` 開始、`d` 結束）；「結束任務」送出結束時間為現在的事件。開始新任務時清除得分。裁判每 60 秒與連線恢復時重送，讓晚加入的人也知道。沒有開始任務時不限時。
  3. **取得由裁判確認**：隊員掃描後先在本機驗證 QR code 的裁判簽章、自己可行動、在任務時間內、目標尚未歸屬，再送出申請（`a="cl"`）。申請不含目標代碼，只帶證明 `SHA-256(目標代碼|掃描者|時間)` 前 8 位元組，旁人看到申請也無法改成自己的名字。裁判裝置用自己保存的目標代碼核對證明，並以裁判自己的時鐘檢查任務時間、以已知狀態檢查申請者可行動，第一個合格的申請得到簽章的歸屬確認（`a="aw"`，`k` 得分者、`p` 分數），名稱另以簽章的目標公布（`a="ob"`，`n` 名稱、`p` 分數）送出；只公布已歸屬的目標，未找到的目標名稱不外流。得分只算歸屬確認，所有裝置一致。申請沒收到確認時每 15 秒重送（最多 10 分鐘）；裁判每 10 秒輪流重送一則歸屬確認、連線恢復時全部重送，晚加入的人也能補齊。本場開始前的申請與確認不套用（晚加入者先收到的本場確認保留）。從清單移除的目標，印出的 QR code 仍會確認。裁判自己掃描時直接確認。重送的事件 CoT 時間用送出當下，不會一到 TAK Server 就過期。
  4. **傳送**：沿用 ADR-025 的 `t-x-nx-ex` 與 Mesh V2 原始 detail。Mesh 上省略封包 uid 與外層 `<__nextak>`（接收端只找 `<ex …/>`，與 0.2.2 相容），名稱與歸屬分成兩則，確保含裁判簽章的事件都放得進一個封包（測試用不易壓縮的真實長度驗證）。這同時修正了 ADR-025 裁判判定在真實簽章下超過 Mesh 封包上限的問題。
- 替代方案：
  - 每次取得都要裁判線上確認：離線分散的場地不可行。
  - 各裝置自行依掃描時間判定最早者：時間由掃描者手機提供、可被冒用與時鐘誤差影響，各裝置結果可能不一致，不採用。
- 限制：裁判裝置必須在線（TAK Server 或 Mesh）才會確認，申請最多等 10 分鐘；拿到 QR code 照片的人也能取得（實體保管由裁判負責）；得分只依個人，隊伍加總待之後與隊伍資料整合；QR code 列印需先截圖。
- 影響：PRD §4.5；ROADMAP 1.4.1；SETUP §5.6；TAK-COMPATIBILITY #38；TEST-PLAN AC-34；PLATFORM-GAPS WIN-15。

## ADR-029：橫向版面、自訂工具列與半屏面板

- 狀態：Accepted（實作，2026-12-17，Mao 要求並提供 ATAK 橫向截圖參考）。Android 實機通過 AC-61 後標示完成。修訂 ADR-026 第 3 點。
- 背景：手機橫拿時底部操作列吃掉本來就不多的高度；常用工具因人而異（偵察、醫護、指揮各不同），固定的操作列不夠用；聊天開成全螢幕會看不到地圖。
- 決策：
  1. **工具清單**：所有功能是同一份工具清單（`HomePage._tools`，每個工具有穩定 id）。使用者在「更多」→「自訂工具列」選哪些常駐（最多 5 個、可拖曳排序），其他收在「更多」。設定存於 `ui/display.json` 的 `toolbar`；預設為連線、聊天、標記、導航。新功能預設不常駐。
  2. **直式**：底部操作列＝常駐工具＋「更多」；「標記」常駐時仍畫成大圓鈕。
  3. **手機橫拿**（高度小於 480 dp）：沒有底部列；常駐工具與「更多」排在右上角，每個都有圖示與短名稱；狀態列與導航卡只佔左半。平板橫放高度夠，維持直式版面。
  4. **半屏面板**：聊天與（橫式時的）「更多」開在疊在地圖上的面板：橫式在右側約 4 成寬，直式在下方約一半高。面板內有自己的頁面堆疊（聊天列表 → 對話），返回鍵先回上一頁再關面板；同一個按鈕再按一次關閉。面板右上可調背景透明度（40%–100%，文字不變淡，存於 `panelOpacity`）、改全螢幕、關閉。
- 替代方案：
  - 照抄 ATAK 只用右上工具列＋漢堡選單：直式時拇指搆不到右上角，所以直式保留底部列。
  - 面板整體半透明（含文字）：戶外強光下文字更難讀，只讓背景透明。
- 限制：平板與車載的專用版面尚未設計；面板寬高固定比例，還不能拖曳調整。
- 影響：ROADMAP 0.14；TEST-PLAN AC-61；SETUP §9。
- 修訂（2026-12-19，Mao：「UI 跟 ATAK 很像，但質感更好更直覺」，ROADMAP 0.17）：
  - 直式也把工具列放在右上（ATAK 位置），最右是「更多」（三條線）；「自訂工具列」可改回底部（單手），橫式一律右上。
  - 左上永遠顯示指北針（地圖轉動時指針跟著轉，按下轉回北朝上）；左側是定位跟隨與縮放 ＋／－（ATAK 位置，戴手套比雙指縮放可靠）；右下只留圖層與 3D。
  - 底部固定一條自身資訊列：呼號、隊伍色、連線狀態（點開連線面板）、自己的座標（依座標格式設定；沒有定位時紅字「無 GPS 定位」，點一下定位）、高度、方位（朝向模式時）、速度、精度。取代原本左上的狀態列。
  - 比 ATAK 更直覺的地方：工具列每格有短字、狀態用文字加顏色、資訊列在窄螢幕自動分兩行、點自身座標直接回到自己位置。

## ADR-030：房間伺服器與伺服器授權

- 狀態：授權切分 Accepted（Mao 2026-12-22 決定）；技術設計 Proposed。
- 背景：雲端場次（ADR-018）需要一個能控管入場、分陣營並隔離資料的伺服器。ADR-014 §1 與 ADR-018 第 7 點把「伺服器是否改 AGPL」留到開工時決定。
- 決策：
  1. **授權**：房間伺服器以 AGPL-3.0-or-later 開源，任何人可自行架設；改了拿去對外營運，也要公開修改。App、核心與其餘部分維持 GPL-3.0-or-later（GPLv3 §13 允許兩者結合）。
  2. **範圍**：官方服務的場地目錄與發碼管理是另外開發的服務，不開源也不在本倉庫，只透過公開文件記載的管理介面使用房間伺服器。自架者可用同一介面接自己的入場流程，房間功能完全相同。本點修訂 ADR-018 第 6 點與 CLOUD.md 原則 4。
  3. **兩個介面分開監聽**：玩家介面對外，管理介面只在內部，設定錯誤時不會把管理功能一起公開。
  4. **不解析內容**：伺服器依身分與收件範圍分送不透明字串，之後端對端加密可沿用。
  5. **換邊以 `epoch` 區隔**，待送佇列整個清空，避免網路延遲造成跨陣營洩漏。
  6. **傳輸**：WebSocket，經反向代理走 TLS 443，較容易通過行動網路與場地 Wi-Fi。
  7. **儲存**：先用 SQLite 單檔，位置與訊息不寫入磁碟；需要多台主機時再評估 PostgreSQL。
- 替代方案：
  - 直接用 TAK Server 串流協定：既有連線可重用，但每人要發憑證，也無法表達換邊與待分配；留給 TAK 相容場次（ROADMAP 2.6）。
  - 房間伺服器直接內建入場碼：會把某一種入場方式綁進核心，改由上層決定。
- 限制：這種房間不是端對端加密，伺服器營運者讀得到轉送中的內容；ADR-018 的端對端加密場次仍待實作。
- 影響：ROOM-SERVER.md；CLOUD.md；AGENTS §4；SECURITY §2；SETUP §5.9、§7；ROADMAP 2.7；TEST-PLAN AC-73；NOTICE；README。

## ADR-031：玩家自助場次與端對端加密

- 狀態：Accepted（Mao 2026-12-23 核准範圍與預設值）；實機驗證後標示完成。
- 背景：房間（ADR-030）要由場地或架設者建立。一般玩家也需要自己開一場、把連結傳給隊友，而且不必信任伺服器營運者。
- 決策：
  1. **沿用房間伺服器**，自助場次是只有一個陣營的房間，另開 `/v1/play/*` 介面，由架設者決定是否開啟。
  2. **預設端對端加密**，256 位元金鑰放在連結的 `#` 片段。加解密在 Rust 核心，使用 AES-256-GCM（每位成員各用一把以 HKDF 導出的金鑰）與 X25519。
  3. **開場與加入都不需要帳號**；公開到大廳才需要登入。預設不公開，公開後由開場者逐一同意。
  4. **待命不分享位置**，App 與伺服器兩邊都擋。
  5. **附件以密文存在伺服器磁碟**，場次結束或閒置 7 天後連同場次刪除。測試期間每場上限 40 人。
  6. **聊天功能只在房間提供**。一般 TAK Server 與 Mesh 沒有對應格式，不在那些連線上送出其他用戶端看不懂的內容。
- 替代方案：
  - 每位成員各自的金鑰與 MLS：可在移除成員後輪替，但複雜度高，留待之後評估（CLOUD.md §5）。
  - App Links（`https` 直接開 App）：需要固定網域，自架者無法使用，先用網頁轉到 `nextak://`。
- 限制：見 ROOM-SERVER.md §8.5。
- 影響：ROOM-SERVER.md §3、§4、§8；CLOUD.md §5；SECURITY §2；SETUP §5.5、§5.9、§7；TAK-COMPATIBILITY #44；ROADMAP 2.9、2.10；TEST-PLAN AC-75、AC-76；PLATFORM-GAPS IOS-24、WIN-25。
