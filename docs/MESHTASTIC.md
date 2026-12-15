# 內建 Meshtastic 設計（MESHTASTIC）

> 狀態：第一版程式碼（2026-12-15，ROADMAP 0.6）：Rust `core/nextak-mesh`＋App BLE 連線，Android 實機待驗證。實作與本文件設計的差異：協定、頻道網址與 TAK V1／V2 轉換直接寫在 Rust 核心（官方 `.proto` 產生型別、官方字典），不另經 Android Kotlin 平台層；BLE 由 Flutter（universal_ble）處理，核心只收送位元組。使用步驟與目前限制見 SETUP.md §5.1。
> Mesh 後端三選一、可讀文字副本、與網路備援的整合見 `docs/COMMS.md`（ADR-015）。
> 需求來源：Mao，2026-12-14：「MESH 不要用外掛，我們直接把它功能整合進去」；修正後的互通目標：「要讓它設定可以跟正常 MESHTASTIC＋PLUGIN＋ATAK 的這個組合通，不用可以通 MESHTASTIC 這個 APP，但因為一般人都適用 MESHTASTIC 頻道設定，所以我們也要可以掃 QR CODE 加入他們的頻道」。

## 1. 目標

1. **不必另外安裝任何東西**：NexTAK 直接連 Meshtastic 電台（BLE、USB 序列埠、Wi-Fi／TCP），自己收發位置、標記、聊天、傷患回報。使用者不需要 Meshtastic App，也不需要 ATAK 或 ATAK 外掛。
2. **和「Meshtastic 電台＋外掛（或 App 2.8 的 TAK 功能）＋ATAK」這個組合互通**（主要目標）：對方用舊版 ATAK 外掛，或用 Meshtastic App 2.8 內建的本機 TAK 伺服器讓 ATAK 走 Mesh 時，NexTAK 送出的位置、聊天、標記、9-Line，ATAK 都看得到，反之亦然。
3. **掃 Meshtastic 頻道 QR code 加入同一頻道**：一般人都用 Meshtastic 的頻道分享網址或 QR 設定頻道，NexTAK 要能直接掃描或貼上，把自己的電台設成同一頻道（名稱、金鑰、LoRa 參數），也能產生同格式的 QR 給別人。
4. **和只用 Meshtastic App 的人互傳是使用者選項**（Mao 2026-12-14 第二次調整，ADR-015）：TAK 資料原生 App 看不懂，等於天然的隔離層；使用者可在 Meshtastic 設定裡逐項開啟「可讀文字副本」（聊天、標記、傷患回報、緊急求救），另送一則一般文字讓原生使用者看得懂，預設關閉（COMMS.md §4）。原生使用者在頻道打的字 NexTAK 一律接收顯示。電台照預設行為廣播的節點資訊與位置，對方 App 自然看得到。
5. **使用 Meshtastic 官方元件**：NexTAK 以 GPL-3.0-or-later 開源（ADR-014），直接使用 Meshtastic 的 protobuf 定義、TAKPacket-SDK 與 V2 壓縮字典（皆 GPL-3.0）作為相依元件，互通風險大幅下降。

不做：在 NexTAK 內執行 Meshtastic App 或 ATAK 外掛（ADR-004）；Mesh 上傳大型附件、照片、影音。

## 2. 背景：Meshtastic 2.8 的 TAK 做法（2026-12-14 查證）

- 舊的「Meshtastic ATAK 外掛」已停用：它依賴 Meshtastic Android App 的跨程序 AIDL 介面，App 2.8.0 已移除該介面，外掛無法再用。
- 取代方式：Meshtastic App 2.8 在手機上跑一個**本機 TAK 伺服器**（`127.0.0.1:8089`，雙向 TLS），ATAK 匯入 App 匯出的 Data Package 後連上它；App 再把 CoT 轉成 Mesh 封包。
- 韌體 2.8.0 起有 **TAK 模組**：電台角色設為 `TAK` 或 `TAK_TRACKER` 即啟用，可設定隊伍顏色與職務（Team Member、Team Lead、HQ、Sniper、Medic、Forward Observer、RTO、K9）。電台長名稱即呼號。
- Mesh 上的 TAK 封包有兩代：

| 版本 | Meshtastic 埠號 | 內容 | 支援類型 | 對方條件 |
|---|---|---|---|---|
| V1 | 72（`ATAK_PLUGIN`） | 未壓縮 protobuf | 只有位置（PLI）與 GeoChat | 韌體 2.7 以下，或混合網路 |
| V2 | 78（`ATAK_PLUGIN_V2`） | 1 位元組旗標＋以預訓練 zstd 字典壓縮的 protobuf；旗標 `0xFF` 表示未壓縮 | 位置、GeoChat、圖形、標記、路線、CASEVAC（9-Line）、緊急求救、任務、刪除 | 韌體 2.8.0 以上 |
| （舊）ATAK Forwarder | 257 | zlib 壓縮的 CoT XML | 其他類型（Apple 之間） | 舊版，不支援 |

- V2 字典兩份：ID `0x00` 一般（約 512 KB）、ID `0x01` 航空器（4 KB）。所有節點必須用同一組字典。V2 線上封包上限 237 位元組；Meshtastic iOS App 實際以 225 位元組為上限。
- 一般 Meshtastic App 只顯示文字（埠 1）、節點資訊（埠 4）、位置（埠 3）、航點（埠 8）等通用資料；TAK 埠的封包它不顯示。
- 來源：[Meshtastic Android TAK 整合](https://meshtastic.org/docs/software/android/user/tak/)、[Meshtastic Apple TAK 協定](https://meshtastic.org/docs/software/apple/developer/tak-protocol/)、[TAKPacket-SDK 線上格式](https://github.com/meshtastic/TAKPacket-SDK/blob/main/WIRE_FORMAT.md)、[Client API](https://meshtastic.org/docs/development/device/client-api/)。

## 3. 授權與使用方式

NexTAK 以 GPL-3.0-or-later 開源（ADR-014），可直接使用 Meshtastic 的 GPL-3.0 元件。

### 3.0 兩階段做法（Mao 2026-12-14）

| 階段 | 做法 | 目的 | 平台 |
|---|---|---|---|
| **A：直接用官方程式碼測試**（Phase 0.6） | 直接套用 Meshtastic 官方成果：Android 平台層用 TAKPacket-SDK 的 Kotlin 版與官方 Kotlin protobuf 套件做 CoT ↔ V1／V2 轉換與壓縮；連線層優先試 `meshtastic` Rust crate，不合用就在 Kotlin 平台層實作。結果經 FFI 交給 Rust 核心轉成 NexTAK 模型 | 最快驗證互通（AC-04、AC-17），先確定功能與使用流程，並錄下實機封包當之後的比對基準 | 只做 Android |
| **B：NexTAK 自己的優化版本**（Phase 2） | 依 A 階段的實測結果，在 Rust 核心寫 `nextak-mesh`：protobuf 由官方 .proto 產生，V2 轉換與壓縮以 Rust 自行實作，字典照用；針對 NexTAK 需求優化（頻寬排程、去重、V1／V2 雙送策略、私有埠 256、省電） | 三平台共用同一份核心，不再依賴各平台的 SDK 版本 | Android、iOS、Windows |

B 階段的驗收：與 A 階段在同一批實機封包與 SDK 共用測試資料上輸出完全一致（位元組比對），之後才能拿掉 A 階段的程式碼。

### 3.0.1 授權盤點（2026-12-14 以 GitHub LICENSE 檔與套件登記資料查證）

| 項目 | 授權 | A 階段 | B 階段 |
|---|---|---|---|
| `meshtastic/protobufs`（.proto 定義） | GPL-3.0 | 用官方 Kotlin 套件 | Android 版：submodule 鎖版放 `third_party/meshtastic-protobufs/`，`prost-build` 產生 Rust 型別。App Store 版：依相同欄位編號與型別自行撰寫 Rust 型別（線上格式相容，不含 GPL 檔案），以 Android 版輸出做位元組比對 |
| TAKPacket-SDK（CoT ↔ TAKPacketV2 轉換、壓縮、字典、測試資料；有 Kotlin、Swift、Python、TypeScript、C#，沒有 Rust） | GPL-3.0 | Kotlin 版直接當相依套件 | 以 Rust 自行實作，以 SDK 共用測試資料（51 個 CoT 範例與 golden 位元組檔）驗證 |
| V2 zstd 字典（一般 512 KB、航空器 4 KB） | GPL-3.0（隨 SDK） | 隨 Kotlin SDK | 以 submodule 取得，編進 App 資源 |
| `meshtastic` Rust crate（0.1.9） | GPL-3.0 | 評估作為連線層 | 依評估結果沿用或自行實作 |
| zstd | Rust `zstd` crate MIT／Apache-2.0 | — | 新增相依時記入 SETUP.md §7 |
| 「Meshtastic®」商標 | Meshtastic LLC 註冊商標 | 開源不影響商標：對外寫「相容 Meshtastic 電台」，不用其標誌，不暗示官方合作 | 同左 |

### 3.1 要注意的事

- **iOS App Store 與 GPL**：App Store 的使用條款與 GPL 的散布條件被普遍認為有衝突（自由軟體基金會的立場；VLC 曾因此下架）。NexTAK 若在 iOS 版本內含 Meshtastic 的 GPL 程式碼，著作權人可主張不得上架。Meshtastic 自己的 iOS App 能上架是因為他們是著作權人。對策由授權 ADR 一併處理，選項包括向 Meshtastic 取得 App Store 例外許可，或 iOS 改用 TestFlight／企業部署。PLATFORM-GAPS IOS-08 由授權 ADR（ADR-014）的 PR 建立。iOS 版仍須向 Meshtastic LLC 申請 **App Store 例外許可**（不是一般授權）。
- **著作權聲明**：第三方檔案保留原著作權與授權標頭，`THIRD_PARTY_NOTICES` 列出 Meshtastic 各元件與版本。
- **版本追蹤**：submodule 鎖定 protobufs 與 SDK 的版本；Meshtastic 發新版時跑一致性測試再升級。

### 3.2 V2 壓縮字典：無法自行替換的部分

**問題本質**：V2 壓縮封包只能用與對方**完全相同**的字典解壓。我們可以自己寫程式（B 階段），但字典本身的位元組不能改，自己重新訓練出來的字典也不會相同。字典隨 TAKPacket-SDK 以 GPL-3.0 釋出（約 512 KB＋4 KB）。在 Android（GPL 開源、Google Play）這不是問題；問題在 iOS App Store（GPL 與 App Store 條款衝突，見 §3.1），以及 B 階段之後若想讓 NexTAK 不依賴任何第三方 GPL 檔案。

**一個關鍵事實**：送出不需要字典。V2 規格允許旗標 `0xFF`（未壓縮），官方接收端必須接受（TAK_TRACKER 韌體就是這樣送）。以 SDK 的 52 個官方測試範例計算，未壓縮的 protobuf 有 48 個（92%）放得進 225 位元組，中位數 127 位元組（壓縮後 94）；放不下的 4 個是航空器、語音聊天設定、手繪線、iTAK 路線。**接收**ATAK 送來的壓縮封包才一定要字典。

| # | 做法 | 能解決什麼 | 限制與風險 | 評估 |
|---|---|---|---|---|
| 1 | **請 Meshtastic 把字典改成寬鬆授權**（CC0 或 MIT），在 TAKPacket-SDK 的字典資料夾加獨立 LICENSE | 一次解決所有平台與 App Store 問題 | 要對方同意。Meshtastic 倉庫採 CLA，Meshtastic LLC 有權另行授權。理由充分：字典是協定的一部分，寬鬆授權能讓 iTAK、WinTAK、TAK Server 外掛、OpenTAKServer 等所有 TAK 生態都能互通，對 Meshtastic 有利 | **首選**，成本低，越早提越好 |
| 2 | **請 Meshtastic 給 App Store 例外許可**（只針對字典或所有 NexTAK 用到的 GPL 檔案） | iOS 可上架 | 一樣要對方同意，且只解決 App Store | 與 1 一起提，作為次選 |
| 3 | **App 不內附字典，首次使用時下載**：從 Meshtastic 官方 GitHub 發布頁下載到裝置，或由使用者從 Data Package／檔案匯入；NexTAK 程式只把它當資料檔讀取 | App Store 版的安裝檔不含任何 GPL 檔案，NexTAK 本身不散布字典 | 需要一次連網或匯入（可在出任務前完成，與離線圖資同一流程）；Apple 允許下載資料（非程式碼）；團隊管理者可把字典放進團隊 Data Package 一次發給所有人。法律上仍建議律師確認 | **技術上的保底方案**，不依賴對方同意 |
| 4 | **送出用 `0xFF` 未壓縮** | 沒有字典時，ATAK 仍收得到 NexTAK 的位置、聊天、標記、9-Line | 多佔約 35% 空中時間；約 8% 的大型物件放不下，改為 GeoChat 文字說明；收不到 ATAK 的壓縮封包 | 作為「尚未取得字典」時的降級模式 |
| 5 | **NexTAK 之間用自己訓練的字典**：以 NexTAK 自己的資料訓練，走私有埠 256（不使用 V2 保留的字典 ID 0x02–0x3E，以免與官方未來版本衝突） | NexTAK 之間完全自有、可針對 NexTAK 資料優化 | 對 ATAK 沒有幫助 | B 階段的優化項目，與字典問題無關但值得做 |
| 6 | **法律主張：字典不受著作權保護或適用互通例外** | 理論上可直接內附 | 字典由 zstd 演算法從範例資料自動產生，美國著作權要求人類創作（Feist 案；Thaler v. Perlmutter 案 2025 年 D.C. 巡迴法院維持此原則，已上訴至最高法院 25-449）；為了互通而必須逐位元組相同的功能性資料，有 Lexmark v. Static Control（2004）的先例（為互通必須完全相同的資料不受保護）、Sega v. Accolade（1992）、Google v. Oracle（2021）的合理使用；歐盟有軟體指令 2009/24/EC 第 6 條互通例外，以及 SAS Institute v. World Programming（C-406/10，2012）認定資料檔格式本身不受保護。但字典內含訓練資料的片段，且沒有直接判例；屬律師意見範圍 | **不單獨依賴**，只作為談判與風險評估的背景；正式上架前請律師確認 |
| 7 | **從 ATAK 端下手**：讓對方改送 V1 或未壓縮 | — | 舊外掛（V1）本來就不壓縮，可直接互通；但 Meshtastic App 2.8 依電台韌體自動選 V2，且壓縮後較小就一定壓縮，無法要求對方改送 | 不可行（除非 Meshtastic 增加「不壓縮」選項，可與 1 一起提） |

**建議組合**：

1. **現在（A 階段，Android）**：直接內附官方字典，照 GPL 使用，不受影響。
2. **暫不聯絡 Meshtastic**（Mao 2026-12-14 決定）。做法 1＋2 的草稿保留在附錄 A，日後需要時再由 Mao 決定是否送出。
3. **App Store 版**：採做法 3（App Store 版不內附字典，首次使用時下載或由團隊 Data Package 發放），沒有字典時自動進入做法 4 的降級模式，UI 顯示「尚未安裝 Meshtastic 壓縮字典：可送出，但收不到 ATAK 的標記與路線」。
4. **B 階段**加做法 5，NexTAK 之間不再依賴官方字典。
5. 做法 6 交給律師在 ROADMAP 0.9 授權檢索時一併評估。

## 4. 實作原則

1. **以官方定義與 SDK 為準**：A 階段直接用官方程式碼；B 階段的 protobuf 型別由官方 .proto 產生，不手寫，V2 轉換與壓縮以 SDK 測試資料與 A 階段錄下的封包驗證，有出入時以官方行為為準。
2. **模組邊界不變**（AGENTS.md §7）：Meshtastic 型別只出現在 Mesh 模組內（A 階段在 Android 平台層，B 階段在 `nextak-mesh`），對外轉成 NexTAK 自有模型；Transport Adapter 只送收位元組。A 階段的 FFI 介面就用 B 階段要提供的同一組 NexTAK 模型，換成 B 時 UI 與核心不必改。
3. **測試資料**：SDK 的 `testdata/` 直接當一致性測試；我們自己錄的實機封包依 AGENTS.md §5 去識別化後放 `tests/fixtures/mesh/`。
4. **回饋社群**：發現的協定問題以開源方式回報 Meshtastic 專案。

## 5. 架構（B 階段目標；A 階段的 Mesh 模組暫放在 Android 平台層）

```
Flutter UI：Mesh 頁（電台連線、頻道、節點清單、設定）＋地圖上的 Mesh 節點與標記
        │
Rust 核心
  nextak-mesh（新 crate）
    ├─ 訊框層：序列／TCP 的 4 位元組標頭（0x94 0xC3 ＋ 長度），BLE 不需訊框
    ├─ 電台協定：連線握手（要求設定→接收設定與節點資料庫→結束標記）、送收封包、ACK
    ├─ 節點與頻道：節點資訊（埠 4）、位置（埠 3）、路由回報（埠 5）、一般文字（埠 1，選用）；頻道分享網址與 QR 解析、產生
    ├─ TAK 轉換：V1（埠 72）、V2（埠 78）↔ NexTAK 模型，經 nextak-tak 對照 CoT 類型
    ├─ NexTAK 擴充：私有埠（256），NexTAK 之間傳樓層等額外欄位
    └─ 電台設定：區域、頻道（匯入 Meshtastic 頻道網址／QR）、角色、廣播間隔、TAK 模組隊伍顏色與職務
  傳輸管理（既有）：佇列、去重、送達確認、媒介切換
        │
Transport Adapters（只送收位元組＋連線狀態，不解析內容，AGENTS.md §7）
  Meshtastic BLE · USB 序列 · TCP（電台 Wi-Fi，埠 4403）
        │
平台層：Android Kotlin（BLE、USB Host、前景服務）· iOS Swift（CoreBluetooth、AccessorySetupKit）· Windows（WinRT BLE、COM 埠）
```

- 埠號與 TAK 封包的解析放在 `nextak-mesh`，protobuf 型別由官方 .proto 以 `prost-build` 產生，CoT 類型對照沿用 `nextak-tak`；NexTAK 模型不依賴 Meshtastic 型別（ADR-008 的精神）。
- 一台電台同一時間只接受一個 BLE 用戶端：使用者用 NexTAK 時，同一支手機的 Meshtastic App 要先斷線。UI 須提示。

## 6. 互通設計

### 6.1 對象與能力

| 對象 | 位置 | 聊天 | 標記 | 9-Line／MIST | 其他 TAK 物件 | 是否驗收 |
|---|---|---|---|---|---|---|
| ATAK＋Meshtastic App 2.8（本機 TAK 伺服器）＋韌體 2.8 電台 | 雙向 PLI（V2） | GeoChat（V2） | 雙向（V2） | 9-Line 以 V2 CASEVAC 送出，ATAK 顯示原生 MEDEVAC；MIST 以 GeoChat 精簡文字 | 圖形、路線、緊急求救、任務、刪除（V2） | 是（AC-17，主要目標） |
| ATAK＋舊版 Meshtastic ATAK 外掛（App 2.7 以下）或韌體 2.7 以下 | 雙向 PLI（V1） | GeoChat（V1） | 不支援（V1 只有位置與聊天） | 9-Line、MIST 以 GeoChat 精簡文字 | 不支援 | 是（AC-17） |
| 其他 NexTAK | 全部 | 全部 | 全部，含樓層（私有埠 256） | 結構化 | 全部 | 是（AC-04） |
| 只用一般 Meshtastic App 的人 | 電台預設會廣播節點資訊與位置，對方看得到 NexTAK 的節點 | 開啟可讀文字副本時雙向（埠 1）；對方送的文字一律接收 | 開啟時以 `[MARK]` 文字（航點埠 8 待評估） | 開啟時以單行精簡文字 | 不支援 | 是，選用功能（AC-18，ADR-015） |

V2 封包一律依 SDK 規則壓縮（字典隨 App 提供）；壓縮後反而變大時照規格改送未壓縮（`0xFF`）。

### 6.2 加入頻道（掃 QR code）

Meshtastic 的頻道分享網址格式為 `https://meshtastic.org/e/#<資料>`，`<資料>` 是 URL-safe Base64 編碼的頻道組（ChannelSet）：一或多個頻道設定（名稱、金鑰 PSK、上下行設定等）加上 LoRa 設定（區域、調變預設值等）。同一字串也做成 QR code。

- NexTAK 可用相機掃 QR、從相簿圖片讀 QR、或貼上網址。解析後先顯示頻道名稱、區域、調變預設值、是否預設公開金鑰，使用者確認後寫入電台。
- 寫入方式兩種：**取代**（電台頻道設成和網址一樣，最常見）與**加入**（保留現有主頻道，新增為次要頻道）。Meshtastic App 對兩種方式的網址標示（例如 `?add=true`）待實測確認後補進本節。
- 網址裡的 LoRa 設定與電台不同時（例如區域或調變預設值不同），明確提示「會改變電台 LoRa 設定，否則聽不到對方」。
- 反向：NexTAK 可把目前頻道產生同格式網址與 QR，讓用 Meshtastic App 的人掃描加入。產生需「匯出頻道」權限（網址含金鑰）。
- 網址與 QR 只在本機處理，不上傳到任何伺服器；金鑰寫入平台金鑰庫（§9）。

### 6.3 送出規則

- **頻道**：每個 NexTAK 團隊對應一個 Meshtastic 頻道。TAK 資料走哪個頻道可設定（預設主頻道），與 Meshtastic TAK 模組的「Mesh Channel」設定一致。
- **選擇 V1 或 V2**：依自己電台的韌體版本（握手時取得）。2.8.0 以上送 V2，否則送 V1。網路上同時看到 V1 節點（舊外掛使用者）時，位置與聊天另送一份 V1，確保舊外掛也看得到。接收兩者都處理。
- **位置**：手機定位交給電台。開啟 TAK 模式（預設開啟）時送 TAK PLI；電台本身依角色預設廣播一般位置封包，NexTAK 不另外處理。
- **聊天**：送 TAK GeoChat（V2 或 V1）。可讀文字副本開啟聊天項目時，另以一般 Meshtastic 文字（埠 1）送出（預設關閉，COMMS.md §4）。
- **標記、圖形、路線、9-Line**：送 V2 對應類型；對方只有 V1 時，只能改送 GeoChat 文字說明（例如「標記：名稱＋座標」），UI 提示對方看不到圖示。
- **刪除**：送 V2 刪除事件（對應既有的 `t-x-d-d`）。
- **長度**：V2 每則 ≤ 225 位元組，超過時先去掉 remarks，仍超過則不送並提示使用者；GeoChat 與純文字內容每則 ≤ 200 位元組（ADR-012）。實際上限在 Phase 0.6 實測後寫入 TAK-COMPATIBILITY #21、#22。
- **NexTAK 擴充**：樓層（ADR-011）、傷患結構化資料等，NexTAK 之間以私有埠 256 送精簡二進位格式（版本號＋物件 uid＋欄位），ATAK 不受影響；格式在 `docs/mesh/NEXTAK-PORT.md`（Phase 0.6 建立）定義。

### 6.4 接收規則

- 埠 72／78：轉成 NexTAK 模型（位置、聊天、標記等），以 TAK 聯絡人顯示，呼號與隊伍顏色、職務照對方設定。
- 埠 4（節點資訊）、埠 3（位置）：建立或更新「Mesh 節點」清單（最後聽到時間、電量、SNR、跳數、是否 TAK 角色），用來判斷網路上有哪些 TAK 節點與韌體版本；同一節點同時有一般位置與 TAK PLI 時合併成一個圖示。非 TAK 節點預設不畫在地圖上，可在圖層開啟。
- 埠 1 一般文字：顯示在聊天的「Mesh 使用者」分組；若符合傷患回報精簡文法，另解析成結構化傷患（ADR-012）；符合 `[MARK]` 等文法時提示是否轉成標記，不自動上圖。來自另一台 NexTAK 的文字副本不重複顯示（COMMS.md §4.2、§4.4）。
- 無法解讀的 TAK 封包（例如未來新增、App 尚未支援的字典 ID）：保留原始位元組與來源節點，UI 顯示「收到無法解讀的 TAK 資料」計數，不丟錯。

### 6.5 NexTAK 作為 ATAK 的 Mesh 橋接（後續）

Meshtastic App 為 ATAK 提供本機 TAK 伺服器。NexTAK 之後可提供同樣功能，讓同一支手機的 ATAK 經 NexTAK 走 Mesh。這需要 NexTAK 在手機上開 TLS 伺服器並簽發憑證，列為 Phase 2 之後的選項，本次不做。

## 7. 電台設定（取代 Meshtastic App 的必要功能）

不裝 Meshtastic App 也要能把電台設定好。NexTAK 提供最小設定集：

| 設定 | 說明 |
|---|---|
| 區域（LoRa region） | 韌體支援的所有區域都可選，NexTAK 不依國家限制（COMMS.md 法規原則）；旁邊顯示提示語「請確認符合當地法規」。台灣常用 `TW`。Meshtastic 韌體規定未設定區域的新電台無法發射，所以首次連線時請使用者選擇 |
| 頻道 | 掃 QR、讀相簿圖片或貼上 Meshtastic 頻道網址加入（§6.2）；產生網址與 QR 給別人；名稱、金鑰；警告預設公開金鑰 |
| 電台名稱 | 長名稱＝NexTAK 呼號，短名稱 4 字元 |
| 角色 | `CLIENT`（預設）、`TAK`（有 ATAK 隊友時）、`TAK_TRACKER`（車輛、無人值守信標） |
| TAK 模組 | 隊伍顏色、職務，與 NexTAK 團隊設定同步 |
| 位置廣播間隔 | 預設依角色；可調 |
| 電台資訊 | 韌體版本、電量、通道使用率（channel utilization） |

韌體更新、進階 LoRa 參數、MQTT、遙測模組設定不做，請使用者用官方工具。

## 8. 平台

| 平台 | BLE | USB 序列 | TCP（Wi-Fi） | 背景 | 缺口 |
|---|---|---|---|---|---|
| Android | 可（主要） | 可（USB Host／OTG，CP210x、CH340、CDC-ACM 晶片） | 可 | 前景服務（`connectedDevice` 類型）＋常駐通知 | 無 |
| iOS | 可（CoreBluetooth；AccessorySetupKit 配對） | **不可**（iOS 不開放一般 USB 序列裝置） | 可（電台與手機在同一 Wi-Fi；ESP32 電台開 Wi-Fi 時 BLE 會關閉） | 受限（IOS-01） | IOS-01、IOS-07 |
| Windows | 待驗證（WIN-01） | 可（COM 埠，建議主要方式） | 可 | 桌面 App 本身可常駐 | WIN-01、WIN-03 |

## 9. 安全

- 頻道金鑰存 Android Keystore、iOS Keychain、Windows DPAPI，不寫入日誌與匯出檔（匯出頻道網址需權限）。
- 預設金鑰（如 LongFast 預設頻道）等同公開，團隊頻道使用預設金鑰時 UI 顯示紅色警告；送傷患回報前再確認一次。
- 同頻道的任何人都收得到 NexTAK 送出的 TAK 資料，有 TAK 解碼能力的就看得到位置與內容。UI 要讓使用者清楚知道「誰看得到」。頻道網址與 QR 含金鑰，畫面顯示 QR 時提醒避免被拍照。
- 私訊使用 Meshtastic 的公開金鑰私訊（韌體 2.5 以上），其餘情況退回頻道加密並提示。

## 10. 待決事項

1. iOS App Store 與 GPL 的處理方式（§3.1），隨授權 ADR 決定。
2. 舊外掛（V1）與 V2 節點混合時，位置與聊天雙送 V1、V2 是否造成 ATAK 重複顯示：Phase 0.6 實測。
3. 頻道網址「取代」與「加入」兩種寫法的確切標示：以 Meshtastic App 產生的網址實測。
4. 9-Line 以 V2 CASEVAC 送出時，欄位對應是否與 ATAK 原生 MEDEVAC 一致：與 TAK-COMPATIBILITY #17 一起實測。
5. 測試電台型號與數量（建議至少 2 台，其中一台為 ESP32 機種以測 Wi-Fi／TCP）。

## 附錄 A：給 Meshtastic 的請求草稿（未送出；Mao 2026-12-14 決定暫不聯絡）

對象：TAKPacket-SDK 的 GitHub issue，或 Meshtastic LLC 聯絡窗口。英文送出，以下為中文要點：

1. 自我介紹：NexTAK 是開源（GPL-3.0）的跨平台 TAK 相容 App，直接連 Meshtastic 電台，與 Meshtastic App 2.8 的 TAK 功能互通。
2. 請求一：把 V2 zstd 字典（一般與航空器兩份）以 CC0 或 MIT 另行授權，在字典資料夾加獨立 LICENSE。理由：字典是線上協定的一部分，任何要互通的 TAK 實作（iTAK、WinTAK、TAK Server 外掛、OpenTAKServer 等）都必須逐位元組相同；寬鬆授權能擴大 Meshtastic 在 TAK 生態的採用，且不影響 SDK 程式碼的 GPL 授權。
3. 請求二（若一不可行）：針對 NexTAK 的 iOS App Store 散布，給予 GPL 附加許可（App Store exception）。
4. 建議：增加「傳送時不壓縮」的選項或能力宣告，讓沒有字典的實作也能完整互通。
5. 承諾：NexTAK 發現的協定問題會回報 Meshtastic 專案。
