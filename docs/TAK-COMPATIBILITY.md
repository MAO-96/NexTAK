# TAK 相容性矩陣（TAK-COMPATIBILITY）

逐項追蹤 TAK 功能與協定、NexTAK 實作方式、平台限制與實測結果。初版來自 2026-12-13 可行性研究報告。

## 欄位說明

- **依據**：已查證（有公開文件或實機錄製）／推論（依社群實作或舊版本推得，須實測）。
- **平台**：可／受限／不可／—（不適用），以預期為準，實測後改寫並填日期。
- **實測**：未測／通過（日期、對測對象與版本）／失敗（說明）。只有實測通過才能標示完成。
- 對測基準：官方 TAK Server 5.x、ATAK-CIV（第一輪）；iTAK、WinTAK（第二輪）。

## 1. 協定與伺服器層

| # | 功能／協定 | TAK 做法 | NexTAK 實作方式 | Android | iOS | Windows | 難度 | 依據 | 階段 | 實測 |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | CoT XML 事件 | `<event>` 含 uid、type、time、start、stale、point、detail | Rust 解析／產生，未知 detail 原樣透傳（`core/nextak-tak`，單元測試以合成資料通過） | 可 | 可 | 可 | 低 | 已查證 | P0 | 通過（2026-12-14，官方 TAK Server ＋ ATAK-CIV，位置 CoT 雙向；見 §4） |
| 2 | TAK Protocol v1（protobuf） | 一封包一個 TakMessage；Mesh 標頭 `0xBF 0x01 0xBF`，串流標頭 `0xBF` ＋ varint 長度 | 以 TAK Protocol 的 `.proto` 定義（GPLv3，列入 NOTICE.md）用 prost 產生 Rust 程式碼，保留 XML 退回；iOS 依 IOS-08 改用自有定義 | 可 | 可 | 可 | 低 | 已查證（takproto） | P0 | 未測 |
| 3 | 協定協商 | 伺服器送 TakControl，客戶端以 `t-x-takp-q`／`t-x-takp-r` 切換 | 先以 XML 連線，收到協商後升級 | 可 | 可 | 可 | 低 | 已觀察：伺服器連線後送出 `t-x-takp-v`（支援版本公告）；不回應時維持 XML 可正常收發 | P0 | 部分（2026-12-14 收到並解碼公告；尚未實作升級到 protobuf） |
| 4 | Mesh SA（區網多播） | UDP 多播，常見 239.2.3.1:6969、聊天 224.10.10.1:17012 | UDP 多播 Transport Adapter | 可 | 受限（IOS-02） | 可 | 中 | 推論 | P2 | 未測 |
| 5 | 伺服器串流連線 | 8089 TLS 雙向憑證；8090 QUIC 選用 | rustls ＋ 客戶端憑證（`core/nextak-net`，App 已實作：匯入使用者 `.p12` 與 truststore `.p12`／PEM，可關閉伺服器名稱比對但仍驗證 CA）；QUIC 延後 | 可 | 可 | 可 | 中 | 已查證；實測發現 8090 也可設定成 TLS 串流（非 QUIC） | P0 | 通過（2026-12-14，`cot_smoke` 以 TLS 1.3 ＋ 用戶端 `.p12` 連 8089 與 8090；伺服器名稱比對開啟亦通過） |
| 6 | 憑證自動註冊 | 8446 以帳密換發客戶端憑證；或匯入 enrollment Data Package | CSR 流程，私鑰存 Keystore／Keychain／DPAPI；App 目前只能匯入現成 `.p12`，資料包要求註冊時提示使用者 | 可 | 可 | 可 | 中 | 埠號已查證，API 路徑推論 | P0 | 未測 |
| 7 | Data Package | ZIP ＋ `MANIFEST/manifest.xml`，含 CoT、檔案、設定、憑證 | 匯入匯出；設定類 `.pref` 白名單。連線資料包已實作：讀 `.pref` 的 `connectString0`、`caLocation`／`certificateLocation`、密碼（含 `0` 後綴），依檔名找出包內憑證（`nextak-tak::package`，合成資料單元測試） | 可 | 可 | 可 | 中 | 推論 | P1 | 未測 |
| 8 | Mission API／Data Sync | 8443 REST（Marti API）：訂閱、變更紀錄、檔案、封存 | 先做訂閱與讀寫，再做封存與權限 | 可 | 可 | 可 | 中高 | 功能已查證，細節須實測 | P2 | 未測 |
| 9 | GeoChat | `b-t-f` 類 CoT，含 chatroom、送達／已讀 | 映射到 NexTAK `ChatMessage`（`nextak-tak::chat`）；App 支援所有聊天室與私訊，隊伍聊天室尚未支援；送達／已讀回條已處理（ROADMAP 1.23：私訊收到回送達、開啟對話回已讀，`__chatreceipt` 欄位沿用原訊息 `__chat`，event uid 為原訊息 messageId，另加 `<marti><dest>` 只送原發送者；Meshtastic V2 用 `receipt_type`／`receipt_for_uid`） | 可 | 可 | 可 | 低 | 推論；已觀察 uid 格式 `GeoChat.<發送者 uid>.<聊天室>.<訊息 uuid>`，聊天室「All Chat Rooms」 | P0 | 通過（2026-12-14 群組聊天雙向：ATAK 顯示 NexTAK 訊息；NexTAK 正確讀出 ATAK 訊息文字。注意 `chatroom` 是隨手機語言變的顯示名稱（例如「所有聊天室」），判斷聊天室要用 `id`；私訊未測） |
| 34 | 自己位置（PLI）顯示為使用者 | `a-f-G-U-C`，detail 含 `takv`、`contact`（`endpoint`）、`uid Droid`、`precisionlocation`、`__group`（隊伍色、角色）、`track`（方向、速度）；有 `__group` 時 ATAK 畫成隊伍色使用者並列入聯絡人 | `nextak-tak::mapping::position_to_cot_with`：隊伍色與職務由使用者在 TAK Server 頁選擇（14 色、8 種職務，預設 Cyan／Team Member，2026-12-17），接收時解析對方 `__group` 並以隊伍色畫在地圖上；方向與速度由前後兩次送出的位置推算；Mesh V1、V2 封包同樣帶隊伍、角色（Meshtastic TAK 模組編號）、`takv`、endpoint | 可 | 可 | 可 | 低 | 推論（2026-12-15 實機觀察：只有 `contact` 時 ATAK 顯示為一般移動標記）；欄位有單元測試 | P0 | 未測（待 ATAK 確認列入聯絡人、可私訊） |
| 35 | 路線分享與移除（ADR-023） | 路線 `b-m-r`：`link` 依序帶起點 `b-m-p-w`、檢查點 `b-m-p-c`、終點 `b-m-p-w`，`link_attr` 帶 method（Driving／Walking）、`remarks`；刪除 `t-x-d-d`＋`link relation="none" type="b-m-r"`＋`__forcedelete` | `nextak-tak::route`：送出最多 100 點、每 30 秒更新，`remarks` 為「ETA 13:42Z, 3.2 km left」，`__nextak_nav` 帶 ETA、剩餘距離、交通方式；收到他人 `b-m-r` 畫在地圖上；抵達送刪除 | 可 | 可 | 可（無地圖，WIN-13） | 中 | 推論 | P1 | 主機測試通過（2026-12-15，本機 TCP 端對端）；ATAK 未測 |
| 36 | Mesh 上的路線（ADR-023） | TAK 封包 V2 路線（點列、連結名稱、方法、remarks）；刪除以 raw detail | `nextak-mesh::tak`：最多 17 點、超過 225 位元組再簡化、每 5 分鐘更新；刪除送兩次；V1 網路不送 | 可 | 不可（IOS-08） | 可 | 中 | 推論 | P1 | 主機測試通過（2026-12-15，往返編解碼）；實機未測 |
| 37 | 放標記、修改、刪除 | 點標記 `a-f-G`／`a-h-G`／`a-n-G`／`a-u-G`，`how="h-g-i-g-o"`，detail 帶 `contact callsign`、`remarks`、`archive`、`link relation="p-p"`（建立者）；修改沿用 uid；刪除 `t-x-d-d`＋`__forcedelete`。接收 ATAK 的 `a-*` 與 `b-m-p-*`（spot、航點）並顯示備註 | `nextak-tak::marker`、`nextak-mesh::tak::marker_to_v2`（V2 `Marker` 2525 符號、備註 ≤ 200 位元組）；App 存在 `markers/markers.json`，連上時補送；有效期限 7 天 | 可 | 可（Mesh 依 IOS-08 不含） | 可（無地圖，WIN-04） | 中 | 推論；格式與 #10 實測的 `cot_smoke --marker` 相同 | P0 | 主機測試通過（2026-12-17，本機 TCP 端對端、V2 往返）；ATAK 未測 |
| 38 | 演練倒地與救援、任務模式事件（ADR-025、ADR-028） | 無對應功能；TAK Server 需轉送 NexTAK 自訂類型 | CoT `t-x-nx-ex`、座標 0,0、stale 2 分鐘，detail `<__nextak><ex …/></__nextak>`（任務模式另有 `a="ms"` 任務時間（`d` 結束時間）、`a="cl"` 申請、`a="aw"` 裁判確認歸屬（`k` 得分者、`p` 分數）、`a="ob"` 目標名稱（`n`、`p`））；CoT 時間為送出當下，事件時間在 `w`；Mesh 為 V2 原始 detail，只放 `<ex …/>`、封包 uid 為 `ex`（≤ 225 位元組，以真實簽章長度驗證）；ATAK 應忽略此類型 | 可 | 可（Mesh 依 IOS-08 不含） | 可 | 低 | 推論：TAK Server 依群組轉送任意類型、ATAK 不顯示 `t-x` 未知類型，待實測 | P1 | 主機測試通過（2026-12-17，CoT 與 V2 往返、簽章驗證）；TAK Server 轉送與 ATAK 行為未測 |
| 39 | 緊急求救警報（ADR-027） | `b-a-o-tbl`（911）、`b-a-o-opn`（接觸敵情）、`b-a-o-pan`（Ring The Bell）、`b-a-g`（電子圍籬）、`b-a-o-c`（自訂）；uid `<發出者>-9-1-1`；detail `link`（發出者、`p-p`）、`contact callsign="<呼號>-Alert"`、`emergency type="911 Alert"`；取消 `b-a-o-can`＋`emergency cancel="true"` | `nextak-tak::emergency`：送出與解析上述格式，每 30 秒重送、取消補送兩次；接收時以 `link` 或 uid 取得發出者，忽略自己 | 可 | 可 | 可（無地圖，WIN-16） | 高 | 依公開協定與實機錄製 | P0 | 主機測試通過（2026-12-17，CoT 往返、ATAK 格式解析、本機 TCP）；ATAK 未測 |
| 42 | 資料包（ROADMAP 1.12、1.13、1.18） | ZIP：`MANIFEST/manifest.xml`（`MissionPackageManifest` version 2，`uid`、`name` 參數，每個內容檔一個 `Content`，標記附 `uid` 參數）＋每個標記、繪圖圖形與路線一個 `.cot`（路線為 `b-m-r`，格式同 #35）（完整 CoT event；圖形見 #43）＋照片附件（`Content` 的 `uid` 參數指向所屬標記） | `nextak-tak::datapackage`：打包點標記與其照片；讀取時只收指向已匯入標記的 JPEG／PNG 附件（單檔 20 MB 內）；讀取接受任何路徑的 `.cot`（不要求 manifest），只取點標記（`a-*`、`b-m-p-*`，略過帶 contact endpoint 的人員位置）、圖形與路線（`b-m-r`，存為規劃路線），其他檔案計入「略過」；stale 改為匯入時起算 | 可 | 可 | 可（無地圖，WIN-04） | 中 | 依公開協定與實機錄製 | P2 | 主機測試通過（2026-12-17）；ATAK 未測 |
| 43 | 繪圖圖形（ROADMAP 1.14） | 線與多邊形 `u-d-f`（每個頂點一個 `<link point="lat,lon"/>`，封閉多邊形最後重複第一點）、矩形 `u-d-r`（四角）、圓形 `u-d-c-c`（event point 為圓心，`<shape><ellipse major minor angle/>` 公尺，附 KML 樣式）；`strokeColor`、`strokeWeight`、`fillColor`（有號 ARGB；封閉圖形一律帶，不填色時透明度為 0；折線不帶）、`contact callsign`、`remarks`、`creator`、`archive`、`labels_on`；修改以同一 uid 重送，刪除用 `t-x-d-d` 帶原類型 | `nextak-tak::shape`；`u-d-f` 有 `fillColor` 且首尾相同才視為多邊形；收到時也接受 `u-d-p`（多邊形），橢圓以平均半徑當圓；手繪 `u-d-f-m`（子線段以 uid 參照）尚不支援；Mesh：TAK 封包 V2 `DrawnShape`（頂點為相對錨點的差值，經度差正規化到 ±180°，最多 32 個；多邊形以封閉的 Freeform 加 StrokeAndFill 送出） | 可 | 可（Mesh 不可，IOS-08） | 可 | 中 | 推論（依公開協定與實機錄製的繪圖格式整理，待 ATAK 實機確認圓形與填色顯示） | P1 | 主機測試通過（2026-12-17，CoT 與 V2 往返）；ATAK 實機未測（AC-44） |
| 44 | 房間聊天的延伸內容（ROADMAP 2.10，ADR-031） | 回覆與附件：GeoChat 另加 `<__nextak chat="JSON">`；表情、置頂、限制發言：自訂型別 `t-x-nx-chat`；群組：`__chat` 以群組代碼為 `id`，`chatgrp` 列出成員 uid | 只在房間內使用；不經一般 TAK Server 與 Mesh 送出 | 可 | 可 | 可 | 低 | NexTAK 自訂 | P2 | 未測（2026-12-23 主機測試通過） |
| 41 | 電子圍籬警報（ROADMAP 1.11） | `b-a-g` 單次警報，uid `<發出者>-geofence-<圍籬 id>-<毫秒時間>`（每次觸發不同），stale 2 分鐘，位置為觸發點 | 與 #39 同一組送出與解析；不重送、不送取消，由 stale 自動消失；圍籬形狀不分享 | 可 | 可 | 可（無地圖，WIN-04） | 中 | 依公開協定與實機錄製 | P2 | 主機測試通過（2026-12-17）；ATAK 未測 |
| 40 | Mesh 上的緊急求救（ADR-027） | TAK 封包 V2 `EmergencyAlert`（type、authoring_uid、cancel_reference_uid） | `nextak-mesh::tak::emergency_to_v2`／`emergency_from_v2`；V1 網路不送 | 可 | 不可（IOS-08） | 可 | 中 | 推論 | P0 | 主機測試通過（2026-12-17，V2 往返）；實機未測 |
| 10 | 標記、圖形、路線 | `u-d-*`、`b-m-r` 等 CoT 類型，樣式在 detail | 雙向映射表，未知類型原樣保存 | 可 | 可 | 可 | 中 | 推論；已觀察 ATAK 點標記為 `a-n-G`，移動後以相同 uid 重送 | P0–P1 | 通過（2026-12-14 雙向新增、移動；ATAK 直接刪除只在本機生效；NexTAK 送出 `t-x-d-d` ＋ `__forcedelete` 時 ATAK 會移除標記） |
| 11 | MIL-STD-2525 符號 | CoT type 對應 2525 SIDC | 開源 2525 繪製庫（授權待確認） | 可 | 可 | 可 | 中 | 推論 | P1 | 未測 |
| 12 | 影音 | Video alias（RTSP、RTMP、SRT、HLS） | 各平台原生播放器，先 RTSP／HLS | 可 | 可 | 可 | 中高 | 推論 | P4 | 未測 |
| 13 | Federation | 9001 Federation v2（9000 舊版） | 不做（Mao 2026-12-14：NexTAK 使用者直接加入對方 TAK Server，不做伺服器聯邦） | — | — | — | 高 | 埠號已查證 | — | — |
| 14 | ATAK 原始外掛 | APK 載入 ATAK 程序，呼叫 ATAK Java API，正式版需 TPC 簽章 | 不執行，原生重做（ADR-004） | 不建議 | 不可 | 不可 | 極高 | 已查證 | — | — |
| 15 | NexTAK 自訂 detail 保留 | — | 自訂 `__nextak` detail 經 TAK Server 轉送後是否保留 | 可 | 可 | 可 | 低 | 已實測 | P0 | 通過（2026-12-14，TAK Server 5.7，巢狀結構與中文逐字保留） |
| 16 | 室內樓層（ADR-011） | 無標準樓層欄位；`point` 只有 lat、lon、hae | 在 `__nextak` 下加 `<indoor building="建築 id" level="樓層 id" ordinal="2" name="3F"/>`，只用在標記、繪圖、任務；人員位置回報不帶樓層；可選把「[3F]」附加到 remarks。依賴 #15 的保留結果 | 可 | 可 | 受限（WIN-04） | 低 | 推論 | P1 | 未測 |
| 17 | MEDEVAC 9-Line 標記（ADR-012） | 地圖標記 CoT，detail 內 `_medevac_` 元素；公開文件列出屬性名 `title`、`casevac`、`freq`、`urgent`、`priority`、`routine`、`equipment_none`、`litter`、`security`、`hlz_marking`、`terrain_none`、`zone_prot_selection`、`medline_remarks`（[FreeTAKServer 文件](https://babeloff.github.io/FreeTAKServer-User-Docs/About/architecture/cot_domain)）；CoT type 與屬性值格式無可靠公開文件 | 以 ATAK 建立範例並經 TAK Server 錄製驗證，寫 `_medevac_` ↔ EvacRequest 映射；NexTAK 完整資料放 `__nextak`；驗證前不上線 | 可 | 可 | 可 | 中 | 元素與屬性名已查證，其餘推論 | P1 | 未測 |
| 18 | MEDEVAC 內的傷患明細（MIST） | 是否與如何內嵌在 `_medevac_` 中無公開文件 | 以實機錄製確認；若 ATAK 不支援，MIST 只走 GeoChat 文字與 `__nextak` | 可 | 可 | 可 | 中 | 推論 | P1 | 未測 |
| 19 | 傷患回報純文字（GeoChat、Meshtastic） | — | 9-Line 與 MIST 以英文標準縮寫文字送出（CASUALTY-REPORT.md §4）；GeoChat 沿用群組聊天；Meshtastic 單行每則 ≤ 200 位元組，實際上限依韌體實測 | 可 | 可 | 可 | 低 | GeoChat 文字互通已實測，長度上限待測 | P1／P2 | 主機測試通過（2026-12-17，`nextak-model::casualty` 產生與解析、App 經 TAK 聊天與 Mesh 聊天送出）；ATAK 顯示未測 |
| 20 | Meshtastic 頻道 QR 與節點（ADR-013） | 頻道分享網址 `https://meshtastic.org/e/#…`（URL-safe Base64 的頻道組＋LoRa 設定），也做成 QR；節點資訊埠 4、位置埠 3 | `nextak-mesh` 以官方 protobuf 解析與產生頻道網址（取代或加入）；節點清單用來判斷 TAK 節點與韌體版本；一般文字埠 1 選用。不以 Meshtastic App 聊天互通為目標（Mao 2026-12-14） | 可 | 可（BLE、TCP） | 可（USB、TCP；BLE 見 WIN-01） | 中 | 埠號與 Client API 已查證；解析與產生已有單元測試（2026-12-15） | P0 | 未測（待以 Meshtastic App 產生的 QR 實測） |
| 21 | Mesh 上的 TAK V2（埠 78） | Meshtastic 韌體 2.8 TAK 模組；1 位元組旗標（字典 ID）＋zstd 字典壓縮 protobuf，`0xFF` 為未壓縮；支援 PLI、GeoChat、圖形、標記、路線、CASEVAC、緊急、任務、刪除；上限 237 位元組（Meshtastic iOS 用 225） | A 階段直接用 TAKPacket-SDK（Kotlin）；B 階段以 Rust 自行實作、字典照用，以 A 階段封包與 SDK 測試資料驗證位元組一致；送出 ≤ 225 位元組，超過去 remarks，再超過則不送並提示 | 可 | 可 | 可 | 中 | 線上格式已查證；`nextak-mesh` 解碼 SDK 6 組測試資料與 SDK protobuf 一致（2026-12-15） | P0 | 未測（實機） |
| 22 | Mesh 上的 TAK V1（埠 72） | 韌體 2.7 以下；未壓縮 protobuf，只有 PLI 與 GeoChat | 官方 protobuf 產生型別；自己電台韌體 < 2.8 時送 V1；V1、V2 都接收 | 可 | 可 | 可 | 低 | 已查證（公開文件）；收送有單元測試（2026-12-15） | P0 | 未測（實機） |
| 23 | ATAK 經 Meshtastic App 2.8 本機 TAK 伺服器 | App 在手機開 `127.0.0.1:8089` 雙向 TLS，ATAK 匯入 Data Package 連上；App 把 CoT 轉成 V1／V2 | NexTAK 不經過對方 App，直接在 Mesh 上與其互通（#21、#22）；對測對象：Mao 的 ATAK 手機＋Meshtastic App 2.8＋韌體 2.8 電台 | 可 | 可 | 可 | 中 | 已查證（Meshtastic 文件） | P0 | 未測 |
| 24 | 9-Line 經 Mesh 給 ATAK | V2 CASEVAC 類（`b-r-f-h-c`），含後送等級、人數、裝備與地形旗標、HLZ 標示、安全狀況、頻率 | `EvacRequest` ↔ V2 CASEVAC；同時以 GeoChat 送精簡文字（#19） | 可 | 可 | 可 | 中 | 欄位範圍已查證，ATAK 顯示待測 | P1 | 未測 |
| 25 | 可讀文字副本：Meshtastic 原生 App（ADR-015） | 非 TAK；Meshtastic 一般文字埠 1 | 聊天、`[MARK]`、`[SOS]`、傷患單行精簡文字以埠 1 送出，逐項開關，預設關閉；收到的文字一律顯示（COMMS.md §4） | 可 | 可 | 可 | 低 | 已查證（Meshtastic 文字埠） | P0.6 | 未測 |
| 26 | MeshCore 原生 App 互通（ADR-015） | 非 TAK；Companion 協定頻道文字（≤ 133 字元）、私訊、頻道 QR `meshcore://channel/add` | `nextak-meshcore`；TAK 資料走頻道資料封包（NexTAK data type，≤ 165 位元組，TAKPacketV2 格式），可讀文字副本走頻道文字 | 可 | 受限（IOS-09） | 可 | 中 | 已查證（MeshCore 官方協定文件，2026-12-14） | P2 | 未測 |
| 27 | Reticulum 原生 App 互通：Sideband、Columba（ADR-015） | 非 TAK；LXMF 訊息本文與欄位；位置遙測欄位 `0x02` | `nextak-rns`（Rust 獨立實作）；TAK 資料放 LXMF 自訂欄位 `0xFB`／`0xFC`，可讀文字副本放本文；位置遙測相容性待實測 | 可 | 受限（IOS-10） | 可 | 高 | 推論（欄位編號已查證；Rust 實作互通性須實測） | P2 | 未測 |
| 28 | ATAK＋BTECH 外掛經 UV-PRO（ADR-016） | BTECH 官方 ATAK 外掛，經對講機內建藍牙 KISS TNC 傳資料 | 線上格式待讀外掛資料與實機錄製；確認前 NexTAK 只以 APRS 格式與其互通（若外掛也收發 APRS） | 可 | 待實測（IOS-11） | 可 | 中 | 推論 | P2 | 未測 |
| 29 | ATAK＋Hammer 外掛（ADR-016） | TAK 產品中心發布的音訊數據機外掛，經語音通道傳 TAK 資料 | 實機錄製確認調變與封包格式後評估相容（法規提示見 COMMS.md §8.5） | 可 | 受限（只能 VOX） | 可 | 高 | 推論 | P2 | 未測 |
| 30 | APRS 雙向（ADR-016） | 非 TAK；1200 bps AFSK AX.25，APRS 位置、訊息（≤ 67 字元）、物件；aprscot 把 APRS 轉成 CoT | `nextak-radio` APRS 編解碼；APRS 站台顯示為地圖聯絡人；傷患回報拆多則訊息；APRS 副本為明文、帶呼號 | 可 | 受限（IOS-11） | 可 | 中 | 已查證（APRS 公開規格、aprscot Apache-2.0） | P2 | 未測 |
| 31 | ATAK、iTAK、WinTAK 加入 NexTAK 雲端場次（ADR-018） | 用戶端連 TAK Server（8089 TLS、8446 註冊），匯入 Data Package | NexTAK Server 的 TAK 相容場次提供 TAK Server 協定端點並產生 Data Package；與 NexTAK 加密場次分開 | 可 | 可 | 可 | 中高 | 推論 | P2 | 未測 |
| 32 | 即時影像分享給 ATAK（ADR-020） | ATAK 影音 CoT（串流網址＋位置）；ATAK 播放 RTSP、RTMP、SRT、HLS | NexTAK 直播時同時送影音 CoT，網址指向影像中繼的 RTSP 或 SRT；CoT 格式依實機錄製 | 可 | 可 | 可 | 中 | 推論 | P4 | 未測 |
| 33 | TAK ICU、OpenTAK ICU 推播與影像清單（ADR-020） | 手機以 RTSP、RTMP、SRT 推到影像伺服器並送影像 CoT；ATAK 影像清單（Video Feed）與 Data Package 內的影像設定 | 內建接收端或中繼收推流；解析影像 CoT 與影像清單並點擊播放；以實機錄製為準 | 可 | 可 | 可 | 中 | 推論 | P4 | 未測 |

## 2. 地圖來源與圖資

| # | 項目 | ATAK 做法 | NexTAK 對應 | 依據 | 階段 | 實測 |
|---|---|---|---|---|---|---|
| M1 | 線上地圖來源 XML | `customMapSource`（TMS/XYZ、WMTS、QuadKey）與 `customWmsMapSource`；欄位 name、minZoom、maxZoom、tileType、url（`{$z} {$x} {$y} {$q}`），放在 `ATAK/imagery/` | 直接解析同一份 XML，原檔匯入即可用（`nextak-mapdata`：XYZ、TMS、QuadKey、`serverParts`、WMS EPSG:3857；EPSG:4326 與多層來源尚不支援，ADR-021） | 已查證 | P0 | 主機單元測試通過（2026-12-15）；實機未測 |
| M2 | GRG 疊加圖 | 檔名 `grg_` 開頭放 `ATAK/grg/` | 圖層管理中的疊加圖層 | 已查證 | P1 | 未測 |
| M3 | 自選區域離線下載 | 選區域與縮放層級批次下載，或瀏覽時快取 | 同流程，加容量預估、暫停續傳；ATAK 圖源下載結果為 MBTiles（ATAK 可直接載入） | 流程已查證，ATAK 快取格式未查證 | P0 | 主機測試通過（2026-12-15）；實機未測 |
| M4 | 離線圖資檔 | MBTiles、GeoTIFF、KMZ、GeoPackage、DTED | MapLibre 原生 MBTiles、PMTiles（目前只支援點陣）；其餘經 GDAL 或專用解析 | 推論 | P0–P1 | 未測 |
| M5 | Data Package 散布圖源 | 地圖 XML 放進 Data Package 分享 | 匯入 ZIP／Data Package 時自動安裝其中的 XML、MBTiles、PMTiles | 推論 | P1 | 主機測試通過（2026-12-15）；以 ATAK 匯出的 Data Package 實測未做 |
| M6 | 室內平面圖分享 | ATAK 無室內樓層功能；可匯入 KMZ 疊圖（GroundOverlay） | NexTAK 之間用 Data Package 傳完整建築與樓層；給 ATAK 另匯出每層 KMZ 疊圖（ATAK 端無樓層切換，只能逐層開關疊圖） | 推論 | P1 | 未測 |

## 3. 功能覆蓋分類

| 功能 | 與 TAK 關係 | 覆蓋判斷 |
|---|---|---|
| 位置、標記、圖形、路線、聊天 | TAK 核心 | 完整覆蓋 |
| 資料套件、附件 | TAK 核心 | 覆蓋（大型附件不走 Mesh） |
| 任務管理 | TAK 有 Mission，無任務狀態機 | 超越 |
| 團隊、角色、邀請 | TAK 以憑證＋群組管理 | 超越，需雙軌映射 |
| Exercise、ENDEX | TAK 無 | 全新（對 TAK 端以 Mission 投影） |
| AAR、純軌跡、MP4 | TAK Server 有歷史 CoT，回放有限 | 全新／超越 |
| Meshtastic | 舊 ATAK 外掛已停用；Meshtastic App 2.8 以本機 TAK 伺服器橋接 ATAK、韌體 2.8 TAK 模組（V2 封包） | 覆蓋並原生化：NexTAK 直接連電台，不需 Meshtastic App 或外掛，與「Meshtastic＋外掛或 TAK 模組＋ATAK」互通，可掃頻道 QR 加入（ADR-013，#20–#24） |
| MeshCore、Reticulum | TAK 無（FreeTAKTeam R3AKT 在做 Reticulum 上的 TAK 應用，尚無公開標準） | 全新：Mesh 後端三選一，TAK 資料以 TAKPacketV2 格式只在 NexTAK 之間；與原生 App 以可讀文字副本互通（ADR-015、COMMS.md） |
| MEDEVAC／9-Line、MIST | ATAK 有 MEDEVAC 工具 | 覆蓋並超越（圖示點選填寫、Mesh 精簡文字、非 TAK 使用者可讀） |
| 影音、攝影機方向 | video alias 與感測器 CoT | 覆蓋 |
| 3D 地圖、Street View | ATAK 有 3D 地形；Street View 屬 Google | 部分 |
| 室內模式、多樓層平面圖 | TAK 無樓層概念 | 全新（原版 ATAK 只看到平面位置，見 #16、M6） |
| ATAK 外掛生態 | ATAK 獨有 | 不覆蓋（SDK 與原生重做替代） |

### 室內樓層互通的已知限制

- 原版 ATAK、iTAK、WinTAK 會忽略 `__nextak`，把標記畫在平面位置，不分樓層；同一建築不同樓層的標記會疊在一起。
- 官方 TAK Server 5.7 轉送時會逐字保留 `__nextak`（#15，2026-12-14 實測通過，PR #3），NexTAK 之間經 TAK Server 可保有樓層資訊。其他伺服器實作（OpenTAKServer、FreeTAKServer）與舊版 TAK Server 未測；若會丟棄自訂 detail，只剩 remarks 文字。直連、Mesh 與 NexTAK Server 不受影響。
- NexTAK 收到沒有樓層資訊的標記（來自 ATAK 等），在室內模式中標示為「樓層不明」。
- 人員位置本來就不帶樓層（ADR-011），NexTAK 與 ATAK 看到的一樣。

### Mesh 互通的已知限制（ADR-013）

- 只用 Meshtastic App、沒有 ATAK 的人看不到 NexTAK 的 TAK 資料（天然隔離層）；需要時可在 Meshtastic 設定開啟「可讀文字副本」（COMMS.md §4，ADR-015）。
- 對方電台韌體 2.7 以下（V1）時，ATAK 只看得到位置與聊天。
- 沒有 V2 字典時（例如 iOS App Store 版尚未下載字典），NexTAK 送出改用未壓縮 `0xFF`（官方測試範例 92% 放得進 225 位元組），但收不到 ATAK 的壓縮封包（MESHTASTIC.md §3.2）。
- NexTAK 的 V2 編解碼先用 TAKPacket-SDK，B 階段換成自有 Rust 版；SDK 更新（新類型、新字典 ID）後需跟進，跟進前新類型會記為「無法解讀的 TAK 資料」。
- 樓層（#16）在 Mesh 上只在 NexTAK 之間經私有埠傳遞；ATAK 透過 Mesh 看到的與經 TAK Server 相同（平面位置）。

## 4. 實測紀錄

| 日期 | 項目 # | 對測對象與版本 | 平台／裝置 | 結果 | 備註 |
|---|---|---|---|---|---|
| 2026-12-14 | 5 | 官方 TAK Server 5.7-RELEASE-43（產品負責人的 DigitalOcean VPS；版本取自 `t-x-takp-v` 的 `TakServerVersionInfo`），8090 SSL 串流 | `cot_smoke`（Windows x64，PR #3 CI 版） | 通過 | TLS 1.3（TLS13_AES_256_GCM_SHA384），用戶端 `.p12`（RC2 legacy）＋ truststore `.p12`；`--no-verify-hostname`；60 秒無錯誤、無斷線 |
| 2026-12-14 | 5 | 同上，8089 SSL 串流 | `cot_smoke`（Windows x64） | 通過 | 同上，30 秒 |
| 2026-12-14 | 1 | NexTAK → TAK Server → ATAK-CIV（版本待確認） | `cot_smoke` → Android 手機 | 通過 | 位置 CoT（`a-f-G-U-C`）每 5 秒；ATAK 地圖出現呼號 `NEXTAK-SMOKE`（產品負責人目視確認） |
| 2026-12-14 | 1 | ATAK-CIV → TAK Server → NexTAK | Android 手機 → `cot_smoke` | 通過 | 8090 收 5 筆、8089 收 3 筆 ATAK 位置（`a-f-G-U-C`），uid、呼號、座標正確解碼 |
| 2026-12-14 | 3 | TAK Server 協定版本公告 | `cot_smoke` | 部分 | 每次連線收到 1 筆 `t-x-takp-v`，可解碼；未回應協商時伺服器維持 XML |

| 2026-12-14 | 5 | 同上，8090，**開啟伺服器名稱比對** | `cot_smoke`（Windows x64） | 通過 | 伺服器憑證 SAN 只有 IP（含 公網 IP 與三個區網 IP），無網域；故意用錯名稱會被拒絕（`NotValidForNameContext`）。伺服器換 IP 或改用網域須重發伺服器憑證；到期 2028-12-11 |
| 2026-12-14 | 10 | ATAK-CIV → TAK Server → NexTAK，點標記 | Android 手機 → `cot_smoke` | 部分 | 新增、移動都收到 `a-n-G`（同一 uid，座標更新）；刪除後未收到 `t-x-d-d`：產品負責人確認 ATAK 直接刪除本來就只刪自己手機上的標記，不通知他人，屬預期行為。NexTAK 對他人標記應同樣只做本機刪除，其他人端靠 stale 過期 |
| 2026-12-14 | 9 | ATAK-CIV → TAK Server → NexTAK，GeoChat 對所有人 | Android 手機 → `cot_smoke` | 部分 | 收到 `b-t-f`，可解碼；`cot_smoke` 尚未顯示訊息文字，內容正確性未驗證 |

| 2026-12-14 | 9 | NexTAK → TAK Server → ATAK-CIV，GeoChat 到 All Chat Rooms | `cot_smoke --chat` → Android 手機 | 通過 | ATAK 聊天室出現「nextak test from NexTAK」，發送者 NEXTAK-SMOKE（產品負責人目視確認）。格式為實驗性，依公開說明撰寫 |
| 2026-12-14 | 10 | NexTAK → ATAK-CIV，標記新增、移動、刪除 | `cot_smoke --marker` → Android 手機 | 通過 | `a-n-G` 出現、60 秒後同 uid 移動、120 秒後 `t-x-d-d`（`link` ＋ `__forcedelete`）使 ATAK 移除標記。表示「刪除時通知所有人」可做成 NexTAK 選項 |
| 2026-12-14 | 3 | 伺服器版本 | `cot_smoke --raw` | 資訊 | `t-x-takp-v` 內含 `TakProtocolSupport version="1"` 與 `TakServerVersionInfo serverVersion="5.7-RELEASE-43-HEAD" apiVersion="3"` |

| 2026-12-14 | 9 | ATAK-CIV → NexTAK，GeoChat 文字 | Android 手機 → `cot_smoke --raw` | 通過 | `remarks` 讀出「reply from atak」與原始資料一致；`chatroom="所有聊天室"`（UTF-8 正常）、`id="All Chat Rooms"`。去識別化樣本存為 `tests/fixtures/atak/geochat-all-chat-rooms.sanitized.cot.xml` 並納入單元測試 |

| 2026-12-14 | 9 | NexTAK → ATAK-CIV，私訊（中文內文） | `cot_smoke --chat --dm` → Android 手機 | 通過 | ATAK 在私訊視窗顯示「NexTAK 中文私訊測試」，中文正常。格式：`__chat` 的 `id`／`chatgrp uid1`／`remarks to` 為對方 uid，`chatroom` 為對方呼號，另加 `<marti><dest callsign>`。同憑證的第三條連線未收到此私訊，伺服器看來只轉給收件人 |
| 2026-12-14 | 9 | ATAK-CIV → NexTAK，私訊回覆 | Android 手機 → `cot_smoke` | 失敗 | 兩輪共 3 則私訊回覆，送出端與第三條接收連線都沒收到；同時段的 All Chat Rooms 公開訊息「公開測試」兩端都收到且中文正確。推測原因：NexTAK 位置事件的 `<contact>` 缺 `endpoint`（一般為 `*:-1:stcp`），ATAK 不知道如何投遞私訊。已在核心 `position_to_cot` 補上，待重測；另一可能是測試工具每次啟動換 uid |
| 2026-12-14 | 9 | ATAK-CIV → NexTAK，私訊回覆（重測） | Android 手機 → `cot_smoke --uid NEXTAK-SMOKE-FIXED` | 通過 | 位置 `<contact>` 補上 `endpoint="*:-1:stcp"` 並固定 uid 後收到「收到 中文回覆3」，中文正常；第三條連線未收到（私訊雙向都只送收件人）。同時改了兩項，未單獨驗證何者關鍵，兩者都保留。另收到送達回條 `b-t-f-d` 與已讀回條 `b-t-f-r`（detail 為 `__chatreceipt`，欄位同 `__chat`，event uid 與 messageId 為原訊息 messageId），可做「已送達／已讀」。此封包 `start`（手機時間）比 `time`（伺服器時間）早約 12 秒；送達回條時間早於訊息送出，判斷為手機時鐘慢約 12 秒（23:29 時尚無此偏差）。過期與排序判斷須容忍裝置時鐘誤差。樣本存為 `tests/fixtures/atak/geochat-direct.sanitized.cot.xml` |
| 2026-12-14 | 1 | stale 過期 | `cot_smoke --stale 30` 停止後 → ATAK | 通過 | 23:17:47 停止，ATAK 上 NEXTAK-SMOKE 約 23:18 變灰（約 30 秒，符合 stale） |
| 2026-12-14 | 15 | `__nextak` 自訂 detail 經 TAK Server 轉送 | `cot_smoke --marker --nextak-detail` → 伺服器 → 另一條 `cot_smoke --listen-only` | 通過 | 巢狀 `<__nextak v="1"><indoor .../><probe>保留測試 &amp; ok</probe></__nextak>` 新增與移動兩次皆逐字保留（含中文與實體字元） |

尚未測試：NexTAK App 本身連線（2026-12-15 已實作，主機以本機假伺服器測試通過；Android 實機對 TAK Server 與 ATAK 待測，步驟見 SETUP §5.5）、TAK Protocol v1（protobuf）升級、Data Package、Mission API。

測試憑證：產品負責人決定（2026-12-14）NexTAK 測試長期沿用其個人 ATAK 憑證，不另發專用憑證；手機與 NexTAK 可同時以同一憑證連線。撤銷該憑證會讓兩者同時斷線。
