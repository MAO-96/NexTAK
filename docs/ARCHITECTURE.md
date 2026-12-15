# NexTAK 系統架構（ARCHITECTURE）

> 狀態：候選架構，尚未完成實機驗證。技術選型的確認狀態見 `docs/DECISIONS.md`。

## 1. 架構原則

- 三平台共用核心；原生功能透過平台適配層實作。
- 通訊協定與 UI 分離。
- 地圖引擎與地圖物件分離。
- 團隊身分與伺服器身分分離。
- 即時狀態與歷史事件分離。
- 公共服務與私人部署維持相容介面。
- 初期避免不必要的微服務複雜度。
- TAK 相容收斂在單一閘道層，NexTAK 自有模型不遷就 CoT（ADR-008）。
- 使用者看得到的文字只存在 Flutter 的 ARB 翻譯檔，Rust 核心只回傳錯誤碼與資料（ADR-017）。

## 2. 分層

```
┌──────────────────────────────────────────────────────────┐
│ Flutter UI（apps/、packages/）                            │
│  地圖畫面 · 工具箱 · 聊天 · 團隊 · 任務 · Exercise · AAR   │
├──────────────────────────────────────────────────────────┤
│ 地圖層：MapLibre ＋ 圖源管理 ＋ 離線下載 ＋ ATAK XML 匯入  │
├──────────────────────────────────────────────────────────┤
│ Rust 核心（core/，經 flutter_rust_bridge 綁定）           │
│  ┌─────────────┐ ┌──────────────┐ ┌───────────────────┐  │
│  │ 領域模型      │ │ 權限與同步    │ │ TAK 相容閘道        │  │
│  │ （事件溯源）  │ │              │ │ CoT XML · TAK v1   │  │
│  └─────────────┘ └──────────────┘ │ Data Package        │  │
│  ┌─────────────┐ ┌──────────────┐ │ Mission API 用戶端  │  │
│  │ SQLite 儲存  │ │ 傳輸管理      │ └───────────────────┘  │
│  └─────────────┘ │ 佇列·去重·切換 │                        │
│                  └──────────────┘                        │
├──────────────────────────────────────────────────────────┤
│ Transport Adapters（adapters/）：只送收位元組＋連線狀態     │
│  TCP/TLS · UDP 多播 · BLE · USB 序列 · 電台 TCP（Mesh 共用）│
├──────────────────────────────────────────────────────────┤
│ 平台適配層：Kotlin（Android）· Swift（iOS）· Win32/WinRT   │
│  BLE · 背景服務 · 定位 · 金鑰儲存（Keystore/Keychain/DPAPI）│
└──────────────────────────────────────────────────────────┘
```

## 3. 技術選型

| 系統層 | 選型 | 狀態 |
|---|---|---|
| 跨平台 UI | Flutter／Dart | 候選（ADR-002） |
| 共用核心 | Rust | 候選（ADR-002） |
| Android 原生整合 | Kotlin | 候選 |
| iOS 原生整合 | Swift | 候選 |
| Windows 整合 | Windows Native APIs | 候選 |
| 本機資料庫 | SQLite | 候選 |
| 地圖引擎（三平台） | MapLibre | 已確認（ADR-003） |
| 預設底圖 | 自架 OSM 向量圖磚（PMTiles）＋戰術樣式 | 已確認方向（ADR-003） |
| 3D 地圖 | 待選型 | — |
| 後端資料庫 | PostgreSQL／PostGIS | 候選 |
| 私有部署 | Docker | 候選 |
| 影片輸出 | 平台原生編碼器或合法授權方案 | 候選 |
| 版本管理 | Git／GitHub | 已採用 |

交接文件原列「線上地圖：Google Maps SDK」，依 ADR-003 改為 MapLibre。

## 4. 核心模組

### 4.1 領域模型與事件溯源（ADR-007，提議）

主要實體：User、Device、Team、Membership、Role、Channel、MapObject、MapLayer、Building、Level、FloorPlan、Message、Attachment、Task、Exercise、ExercisePolicy、ExerciseParticipant、ExerciseEvent、TrackPoint、ReplayBookmark、ExportJob。

所有同步物件具備穩定識別碼、來源、版本、時間。變更以不可變事件寫入，即時狀態由事件推導；AAR 回放、離線補傳、時間誤差提示直接受益。

### 4.2 TAK 相容閘道（ADR-008，提議）

- CoT XML 與 TAK Protocol v1（protobuf）編解碼，支援協定協商。
- 8089 TLS 串流（雙向憑證）、8446 憑證註冊、8443 REST（Mission API／Data Sync）。
- Data Package 匯入匯出。
- CoT ↔ NexTAK 模型雙向映射；未知類型與 detail 原樣保存。
- NexTAK 專屬欄位放在自訂 detail 節點（暫名 `__nextak`）。
- 以實機錄製（去識別化）封包做回歸測試。

### 4.3 傳輸管理與 Transport Adapter

Adapter 只負責「送出／收到位元組＋連線狀態」。上層負責 CoT 編解碼、低頻寬壓縮編碼、離線佇列、重複資料識別、媒介切換（Standard／Smart Backup／Persistent Mesh）。

傳輸管理（新 crate `nextak-transport`，ADR-015，詳見 `docs/COMMS.md` §3）負責通訊模式、路徑選擇（IP 或 Mesh 後端，第一階段單一路徑）、佇列優先等級、去重、頻寬與電量預算，以及可讀文字副本的產生（沿用 `nextak-report` 文字格式）。

目前已實作的 Adapter：`core/nextak-net`（TCP 與 TLS 雙向憑證，TAK Server 串流連線用，ROADMAP 0.4）。TAK Server 工作階段（訊框切分、重連、排隊）在 `nextak-tak::client`，之後移入傳輸管理。

Meshtastic 的三種 Adapter（BLE、USB 序列、TCP 4403）只交出原始位元組；訊框、握手、埠號解析都在核心的 `nextak-mesh`（§4.7）。

### 4.4 地圖層

- MapLibre 顯示向量與點陣圖磚；MBTiles、PMTiles 原生支援。
- ATAK 地圖來源 XML 解析（TMS/XYZ、WMTS、QuadKey、WMS），URL 樣板 `{$z} {$x} {$y} {$q}`。
- 離線下載（ADR-021）：選區域（目前畫面）、縮放層級（畫質）、容量預估、暫停續傳。樣式網址底圖用 MapLibre 原生離線區域；點陣圖源由 App 下載寫成 MBTiles（`core/nextak-mapdata`），可直接分享給 ATAK。
- 匯入：ATAK 地圖來源 XML、點陣 MBTiles／PMTiles、ZIP 地圖包與 Data Package；解析在 Rust `nextak-mapdata`，App 端 `apps/nextak/lib/map/` 只管底圖清單、樣式 JSON 與 UI。
- GeoTIFF、GeoPackage、DTED 透過 GDAL 轉換或專用解析（待驗證）。
- 地圖物件模型不依賴 MapLibre 型別。

### 4.5 室內模式（ADR-011，提議）

**資料模型（Rust 核心，`nextak-model`，不依賴 MapLibre 型別）**

| 實體 | 主要欄位 | 說明 |
|---|---|---|
| Building | id、name、footprint（WGS84 多邊形）、source（osm／user／imdf）、source_ref、levels | 外框存一份自有副本，不依賴圖磚 feature id（圖磚重建後 id 可能改變） |
| Level | id、building_id、ordinal（整數，地面 0、地下負數）、short_name（1F、B1）、elevation_m、height_m（選填） | 排序只看 ordinal，名稱完全自訂 |
| FloorPlan | id、level_id、kind（raster／vector）、asset（檔案雜湊）、transform 或 features、opacity | 一層可有多張 |
| Opening／Connector | 門、出入口；樓梯、電梯、坡道與其連通的 level_id 清單 | 向量平面圖的一部分 |
| IndoorRef | building_id、level_id | 只掛在 MapObject、Task 上的選填欄位，由建立者明確選擇。人員位置與 TrackPoint 不帶樓層（ADR-011） |

全部以事件溯源寫入（ADR-007），可同步、可回放（AAR 能回到「某時刻哪些標記、繪圖、任務在哪一層」；人員不帶樓層，ADR-011）。

**點陣平面圖對齊**

- 圖片或 PDF 頁轉成 PNG 後存為資產（以內容雜湊命名）。PDF 轉圖使用各平台內建 API（Android `PdfRenderer`、iOS PDFKit、Windows `Windows.Data.Pdf`），不新增相依套件。
- 對齊以控制點求轉換：兩點為相似轉換（平移、等比縮放、旋轉），三點以上為最小平方仿射。核心算出圖片四角的經緯度。
- 顯示時用 MapLibre 的 image source（四角座標）＋ raster layer。

**向量平面圖**

- 內部格式採 IMDF 的分類觀念（unit、opening、amenity 等類別），儲存為 GeoJSON ＋ level_id。
- 匯入：IMDF 套件（ZIP 內 venue、building、level、unit、opening 等 GeoJSON）、一般 GeoJSON（以 `level` 屬性分層）。之後可評估 OSM Simple Indoor Tagging。
- 顯示時依目前樓層產生 MapLibre GeoJSON source，配合 `filter` 只顯示目前層。

**進入建築的互動**

1. 底圖的建物圖層以 fill-extrusion 顯示 2.5D（自架 PMTiles 的建物高度欄位）。
2. 縮放 ≥ 17 時點擊，用 `queryRenderedFeatures` 找建物輪廓，比對本機 Building（外框重疊）；找不到時提供「以此輪廓建立建築」。
3. 進入後 UI 狀態為 `IndoorSession { building_id, level_id }`；圖層篩選、物件淡化、樓層徽章都由此狀態推導。這是 UI 狀態，不是同步資料。

**人員位置**

- 不判定、不儲存、不同步人員樓層（不用氣壓計、不提供手動回報）。室內模式中人員以平面位置加精度誤差圈顯示。

**TAK 閘道映射（ADR-008）**

- 送出：有 IndoorRef 的物件（不含人員位置回報），在 `__nextak` detail 加入樓層資訊（欄位草案見 TAK-COMPATIBILITY.md #16）；選擇性把樓層名稱附加到 remarks。
- 收到：解析 `__nextak` 樓層資訊；收到不含樓層資訊的物件 CoT 時，視為「樓層不明」，室內模式中在每一層都顯示並加註，不猜測。
- `point` 的 hae 仍填實際高度（若知道），不拿來編碼樓層。

**分享與離線**

- 匯出：Data Package（`MANIFEST/manifest.xml` ＋ `nextak/indoor/<building_id>/building.json` ＋ 平面圖資產）。
- 相容匯出：每層點陣平面圖輸出 KMZ GroundOverlay，供 ATAK 疊圖。
- 平面圖資產存在 App 資料目錄，與離線圖磚共用容量管理與完整性檢查（雜湊比對）。
### 4.6 傷患回報（ADR-012，提議）

- **模型**（核心，事件溯源）：`Casualty`（uid、位置、後送等級、搬運方式、MIST：機轉清單、傷勢〔部位 × 傷情〕、生命徵象〔值＋時間〕、處置〔項目＋部位＋時間〕、備註）與 `EvacRequest`（uid、接運點、9 行欄位、關聯的 Casualty uid、戰時／平時版本）。
- **縮寫字典**：部位、傷情、處置、機轉的固定版本化清單，中文名稱與標準縮寫一對一；UI 只拿中文名稱與圖示 id。
- **文字格式器與解析器**：核心內獨立模組（暫名 `nextak-report`），產生多行與單行精簡兩種文字並可解析回模型；不依賴 CoT，也供 Meshtastic 路徑使用。長度控制（≤ 200 位元組、超過時的省略與拆分順序）在此模組完成並以單元測試鎖定。
- **TAK 閘道**（`nextak-tak`）：GeoChat 文字直接用格式器輸出；`_medevac_` CoT ↔ `EvacRequest` 映射依實機錄製封包撰寫，完整資料放 `__nextak`。
- **UI**（Flutter）：人形圖以向量路徑繪製（自製，不使用第三方圖庫），各部位是可點區域；圖示集自製。
- **傳輸**：沿用傳輸管理的佇列與送達確認；ACK 是 NexTAK 自有短訊息。

### 4.7 內建 Meshtastic（ADR-013，提議）

詳細設計見 `docs/MESHTASTIC.md`。

- **`nextak-mesh`（新 crate，B 階段）**：序列／TCP 訊框、電台握手、送收與 ACK；節點與頻道（節點資訊、位置、路由回報、選用的一般文字；Meshtastic 頻道分享網址與 QR 的解析與產生）；TAK V1（埠 72）與 V2（埠 78）↔ NexTAK 模型；NexTAK 私有埠 256；電台設定。CoT 類型對照呼叫 `nextak-tak`，NexTAK 模型不依賴 Meshtastic 型別。
- **兩階段**（Mao 2026-12-14）：A 階段（Phase 0.6，Android）直接用官方 TAKPacket-SDK（Kotlin）與官方 protobuf 在平台層測試互通，經 FFI 以 NexTAK 模型交給核心；B 階段（Phase 2）改為 Rust `nextak-mesh` 自有實作，protobuf 由官方 .proto 以 `prost-build` 產生，V2 轉換與壓縮以 Rust 自行實作、字典照用，以 A 階段封包與 SDK 測試資料驗證位元組一致後取代 A（MESHTASTIC.md §3.0）。
- **送出策略**：以 TAK 格式為主（互通對象是 Meshtastic＋外掛或 TAK 模組＋ATAK）；依自己電台韌體選 V1／V2，網路上有 V1 節點時位置與聊天另送 V1；一般 Meshtastic 文字是可讀文字副本選項（ADR-015）。
- **領域模型**：新增 `MeshNode`（節點編號、長短名稱、最後聽到、電量、SNR、跳數、是否 TAK 角色）與 `MeshChannel`（名稱、金鑰參照，金鑰本身存平台金鑰庫）。
- **平台層**：Android 前景服務維持 BLE／USB 連線；iOS 以 AccessorySetupKit 配對；Windows 以 COM 埠為主。

### 4.8 Mesh 後端三選一：MeshCore 與 Reticulum（ADR-015，提議）

詳細設計見 `docs/COMMS.md`。

- **同一時間只載入一個 Mesh 後端**：`nextak-mesh`（Meshtastic）、`nextak-meshcore`、`nextak-rns`，對傳輸管理提供同一組介面（送收 NexTAK 模型物件、收原生使用者文字、節點與聯絡人、連線狀態與鏈路品質）。
- **共用 TAK 編碼**：三個後端的 TAK 資料都用 TAKPacketV2 線上格式（Meshtastic 埠 78、MeshCore 頻道資料封包、Reticulum LXMF 自訂欄位），只維護一套編解碼器；日後跨後端橋接不必轉格式。
- **`nextak-meshcore`**：依 MeshCore 官方公開的 Companion 協定（BLE Nordic UART、USB 序列）以 Rust 實作；頻道、聯絡人、頻道文字與私訊、頻道資料封包（NexTAK data type）、`meshcore://` QR。
- **`nextak-rns`**：包裝獨立的 Rust Reticulum／LXMF 實作（候選 LXMF-rs／Fabric、Reticulum-rs，COMMS.md §7.2）；不使用官方 Python 實作（Reticulum License 與 GPL 不相容）。NexTAK 層負責四類介面（LoRa、區網、遠端 TCP、序列／KISS）的清單與使用順序、LoRa 空中時間試算與法規檢查、每則大小上限、角色選單到 `mode`／轉送設定的對應（手機預設終端、電腦預設中繼或閘道）、設定檔匯入匯出。
- **`nextak-radio`（ADR-016）**：對講機傳輸，不屬 Mesh 後端、可與其同時載入：AX.25、KISS、APRS 編解碼、1200 bps AFSK 軟體數據機（Rust 自寫）、PTT 控制；TAK 資料（TAKPacketV2，可選加密）與 APRS 可讀文字副本分開開關；法規只顯示提示語。Transport Adapter 新增藍牙序列（KISS TNC）與音訊輸入輸出。
- **領域模型**：`MeshNode`、`MeshChannel` 擴充後端欄位；新增 `MeshContact`（原生使用者，含後端、位址、顯示名稱）、`RnsInterfaceProfile`（介面類型、組別、參數；密碼與身分金鑰只存參照）。

### 4.9 介面語言（ADR-017，提議）

- **Flutter**：`flutter_localizations` ＋ `intl`；`apps/nextak/lib/l10n/app_en.arb`（範本）與 `app_zh_Hant.arb`，`flutter gen-l10n` 產生 `AppLocalizations`；`MaterialApp` 設 `supportedLocales: [en, zh-Hant]`，語言選擇（跟隨系統／English／繁體中文）存本機設定，切換時重建 `locale` 立即生效。缺翻譯退回英文；CI 檢查兩份 ARB 鍵一致。
- **Rust 核心**：不產生任何使用者看得到的文字。錯誤以列舉與欄位回傳（經 `nextak-ffi` 轉成 DTO），Flutter 以錯誤碼查 ARB；Rust `Display` 與日誌只用英文給開發者。
- **固定英文的輸出**：`nextak-report`（MIST、9-Line、可讀文字副本、APRS 副本）的送出文字不受介面語言影響。縮寫字典每個項目帶英文與繁中顯示名稱，由 UI 依語言選用。
- **協定資料不翻譯**：CoT type、聊天室 id、Meshtastic、MeshCore、Reticulum 的欄位一律原樣。
- **平台**：Android `locales_config.xml`（個別 App 語言）、iOS Info.plist `CFBundleLocalizations`；Windows 只用 App 內切換。

### 4.10 導航與路線分享（ADR-023）

- `core/nextak-route`：OSM PBF 兩階段讀取（先道路、再用到的節點），裁切到選定範圍後建成 `.nxrg` 路網檔（雙向有向邊、各方向的車速、步行與圓環旗標、0.01° 格網索引）；A* 依時間計算；逐步指示；導航追蹤（抵達、偏航）；線上路線（OSRM 格式）回應解析；路線簡化；Geofabrik 區域挑選。錯誤只回傳錯誤碼。不依賴 MapLibre 或 CoT。
- 共用模型 `nextak-model::SharedRoute`（擁有者、交通方式、點列、ETA、剩餘距離、過期時間）；CoT `b-m-r` 與刪除只在 `nextak-tak::route`；Mesh V2 路線在 `nextak-mesh::tak`。
- App `lib/nav/`：路線來源選擇（離線優先，否則線上）、導航狀態機、語音、經 `RouteSharer` 介面同時交給 TAK 與 Mesh 控制器分享（各自控制更新頻率與點數）；地圖只收到點列與顏色。

## 5. 伺服器端（Phase 2 之後）

NexTAK Server 三種模式（同一支程式，官方雲端與自架相同）：

1. 獨立伺服器，並提供 TAK 相容端點（8089／8443／8446），ATAK、iTAK 可直接連線。
2. 「既有 TAK Server ＋ NexTAK 附加服務」，讓已有 TAK Server 的單位只加裝不替換。
3. **場次中繼**（ADR-018，提議，`docs/CLOUD.md` §7）：官方雲端 NexTAK Cloud 與自架都用。只轉送端對端加密的密文、暫存離線成員的密文與附件、管理場次狀態與人數、計量用量；不解析內容。用戶端以 `nextak-cloud` 傳輸接入傳輸管理（§4.3），加解密在 Rust 核心；陣營隔離以每陣營一把金鑰實作。每個場次選「NexTAK 加密場次」（只轉密文）或「TAK 相容場次」（伺服器以模式 1 的 TAK 相容端點處理，ATAK、iTAK、WinTAK 匯入 Data Package 加入，伺服器讀得到內容）。不做與其他 TAK Server 的聯邦（Mao 2026-12-14）。計費模組只在官方雲端啟用，方案與額度只存在伺服器（ADR-019）。

附加元件：影像中繼（候選 MediaMTX，RTSP、RTMP、SRT、WebRTC、HLS 互轉，ADR-020）；網頁指揮所靜態網頁（Flutter Web＋Rust WASM 候選）。

授權：伺服器是否改 AGPL 延後決定（ADR-014 §1）。官方雲端地區：日本。

## 5A. 手錶與車機（ADR-020，提議）

手錶以平台原生 App 實作（Wear OS：Kotlin＋Compose，經 Wearable Data Layer；Apple Watch：SwiftUI，經 WatchConnectivity；Garmin：Connect IQ），不跑 Rust 核心；手機 App 把隊友、標記、訊息整理成精簡資料推給手錶，手錶回傳求救、快速訊息與（獨立 GPS 模式下的）位置，由手機核心寫入事件。車機（Android Auto、CarPlay）延後評估。見 `docs/WATCH-WEB-VIDEO.md`。

## 6. 擴充（長期）

NexTAK SDK 取代 ATAK 外掛執行環境（ADR-004，2026-12-14 開源後重評維持：Flutter ＋ Rust 無法載入依賴 ATAK Java API 的 APK）。SDK 以 Rust／WASM 或宣告式擴充為主，以符合 iOS 規範（待驗證）。

含第三方 GPL 元件的模組可由 cargo feature 排除，iOS 建置不包含（ADR-014 §3、PLATFORM-GAPS IOS-08）；TAK 閘道獨立模組（ADR-008）就是這個切分點。
