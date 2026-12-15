# 手錶、網頁指揮所與即時影像

- 狀態：設計（ADR-020，提議），只有文件，尚無程式碼。
- 目的：讓手錶、後方指揮所瀏覽器、手機與無人機影像都接上同一張共享地圖（Mao 2026-12-14 要求加入規劃）。
- 開工時機：Phase 0.4–0.6 在 Android 實機通過之後（ROADMAP Phase 3、4）。本文件不改變 Phase 0 範圍。

## 1. 共同原則

- 手錶與網頁都是**額外的顯示與操作端**，不取代手機 App；資料模型、權限、加密都沿用 Rust 核心與雲端場次（`docs/CLOUD.md`）。
- 不依賴官方雲端：手錶經手機連線，不論手機走雲端、TAK Server、區網或 Mesh 都能用；網頁指揮所可連官方雲端或自架 NexTAK Server。
- 介面文字中英兩版（ADR-017）；手錶與網頁也遵守。
- Android 優先：手錶先做 Wear OS。

## 2. 手錶

### 2.1 功能（第一版）

| 功能 | 說明 |
|---|---|
| 隊友雷達與清單 | 雷達圖顯示隊友方位與距離；清單依距離排序，每列顯示呼號、距離與方位（例如「185 m · 038° NE」）、最後更新時間 |
| 導航到標記 | 選一個標記或隊友，錶面顯示方向箭頭與距離 |
| 緊急求救 | 長按實體按鍵或錶面按鈕，倒數防誤觸後送出（與手機的緊急求救同一事件） |
| 快速訊息 | 預設片語（例如「收到」「就位」「需要支援」），可在手機上自訂；中英兩版 |
| 震動提醒 | 收到私訊、團隊訊息、緊急求救、傷患回報、任務指派時震動，依類型不同節奏 |
| 位置來源 | 預設用手機 GPS；可切換「手錶獨立 GPS 模式」：由手錶定位、手機只負責轉送，延長手機續航（手錶耗電較高，使用者選擇） |
| 夜間紅光（NVG）模式 | 極低亮度紅色介面，避免夜間暴露位置；與手機、網頁同一套夜間紅光主題，可在手機一鍵同步切換 |

心率等健康資料：預設不讀取、不傳送；之後若加入（例如傷患回報輔助），須使用者明確同意，並列入 SECURITY。

### 2.2 平台做法

| 平台 | 做法 | 備註 |
|---|---|---|
| Wear OS（優先） | Kotlin＋Compose for Wear OS 原生 App，經 Wearable Data Layer 與手機 App 通訊 | Flutter 不適合錶面 UI；手錶不跑 Rust 核心，只收手機整理好的精簡資料 |
| Apple Watch | SwiftUI watchOS App，經 WatchConnectivity 與 iPhone App 通訊 | 只含 NexTAK 自有程式碼，不受 IOS-08 影響；隨 iOS 版上架 |
| Garmin | Connect IQ（Monkey C）Widget／Device App，經 Connect IQ Mobile SDK 與手機通訊 | 功能較少：隊友清單、方位箭頭、求救、快速訊息；Connect IQ SDK 授權條款需在 ROADMAP 0.9 一併查核（SETUP §7 候選） |
| Amazfit 等其他 | 不規劃 | 需求明確再評估 |

- 獨立連網（LTE 手錶不帶手機直接加入雲端場次）列入 Phase 5 評估。
- Windows 沒有手錶（WIN-06）。

## 3. 網頁指揮所

### 3.1 用途

讓指揮所或後方人員用任何筆電或大螢幕瀏覽器開啟，不需安裝，看見全隊位置並下達指令。

### 3.2 功能

- 加入方式：用網址或掃 QR（攝影機）加入雲端場次，金鑰只在瀏覽器本機（`#` 片段），端對端加密在瀏覽器內解密。
- 大地圖：所有成員、標記、圖形、路線；MIL-STD-2525 符號；圖層切換；離線圖資不適用（瀏覽器版以線上圖源為主）。
- 指揮操作：放標記、畫區域、指派任務（PRD §3.9）、廣播訊息、私訊。
- 影像牆：同時觀看多路即時影像（§4）。
- AAR：場次回放與匯出（PRD §5，Pro 方案的雲端資料）。
- 唯讀大螢幕模式：只看不改，適合活動主辦方。

### 3.3 技術做法（候選）

- **Flutter Web** 重用同一個 App 程式碼；`maplibre_gl` 支援 Web（MapLibre GL JS）；Rust 核心編成 WASM（flutter_rust_bridge 支援 Web）。不行時改用獨立的 TypeScript＋MapLibre GL JS 前端，共用 Rust WASM 核心。Phase 3 開工前以原型決定。
- 由 NexTAK Server 一併提供靜態網頁，官方雲端與自架都有。
- 瀏覽器不能直接開 TCP、UDP、BLE、序列埠：網頁版**不能**連 TAK Server、區網群播、Mesh 電台，也不能當 TAK 橋接（WEB-01、WEB-02）。需要這些功能的指揮所改用 Windows App。
- Windows App 本身就能當指揮所；網頁版的價值是免安裝與大螢幕。

## 4. 即時影像（手機與無人機）

### 4.1 影像來源

原則（Mao 2026-12-14）：影像來源不設限，能接的都接。

| 來源 | 做法 | 備註 |
|---|---|---|
| 手機相機 | App 內「開始直播」，以 WebRTC（WHIP）送出，地圖上顯示攝影者位置與鏡頭方向 | 三平台；Windows 用 webcam |
| 無人機（主要：DJI App 直播到 NexTAK） | NexTAK（Android 手機或 Windows 筆電）內建 RTMP 接收端；DJI Fly／DJI Pilot 2 在區網內直接推流到這台 NexTAK，**不需網際網路**；NexTAK 再分享給全隊，可選擇轉送到雲端或自架中繼 | 全部在同一個 App 內，不用 DJI SDK、不做配套 App（Mao 2026-12-14）；可推流機型與延遲待實測 |
| 無人機（補充：遙控器 HDMI 輸出） | DJI RC Plus 等有 HDMI 的遙控器接 USB 擷取卡，當成攝影機輸入 | Windows 最適合；Android 需支援 UVC 擷取卡（WIN／Android 實測） |
| 無人機位置 | 直播畫面不帶座標：預設用飛手手機位置代替，或由飛手在地圖上手動釘選、拖曳 | 地圖上標示「位置為飛手或手動」 |
| IP 攝影機 | 輸入 RTSP 網址（或 RTMP、SRT、HLS）直接播放；可設定攝影機位置與方向釘在地圖上，分享給全隊（分享的是網址與位置，觀看者各自連線；區網外看不到時可經內建接收端或雲端中繼轉送） | Mao 2026-12-14；帳密存平台金鑰庫，分享時可選是否附帶 |
| TAK ICU、OpenTAK ICU（手機推播） | 這類 App 把手機畫面以 RTSP、RTMP 或 SRT 推到影像伺服器，並送出 TAK 影像 CoT。NexTAK：① 接收推流（App 內建接收端或雲端、自架中繼）；② 解析 TAK 影像 CoT 與影像清單（Video Feed，含 Data Package 內的影像設定）；③ 地圖上點一下即播放 | Mao 2026-12-14；ATAK 使用者分享的影像也因此能看；格式依實機錄製（TAK-COMPATIBILITY #33） |
| 其他無人機、影像發射機 | 加入 RTSP、RTMP、SRT、HLS 網址 | 與 TAK 影音相容（TAK-COMPATIBILITY #12） |

### 4.2 傳送路徑

- **影像中繼**：App 內建 RTMP 接收與轉發（Android、Windows），雲端與自架 NexTAK Server 另附 MediaMTX（MIT，候選），支援 RTSP、RTMP、SRT、WebRTC、HLS 互轉。
- **低延遲觀看**：App 與網頁指揮所用 WebRTC（WHEP）播放；ATAK 用 RTSP 或 SRT 網址播放。
- **加密**：WebRTC 傳輸本身有 DTLS-SRTP，但中繼伺服器解得開影像，**不是端對端加密**。UI 與方案說明要清楚標示；端對端影像加密（WebRTC Encoded Transform／SFrame）列入 Phase 5 評估。不想經雲端的單位可用自架中繼。
- **Mesh 與對講機**：頻寬不足，不傳影像，只傳「有一路影像在此」的標記與網址。
- **區網優先**：同一個區網內由 NexTAK 裝置自己當中繼，不經網際網路。
- **成本**：影像是雲端最大流量成本，雲端影像的收費方式與付費方式一起在功能完成後決定（CLOUD.md §9）。

### 4.3 TAK 互通

- NexTAK 發布影像時同時送出 TAK 影音 CoT（含串流網址與位置），ATAK 可在地圖上點開播放；實際 CoT 格式依實機錄製（TAK-COMPATIBILITY #12、#32）。
- ATAK、TAK ICU、OpenTAK ICU 分享的影像標記與影像清單，NexTAK 解析後在地圖上點開即播放；NexTAK 的內建接收端也可當這些 App 的推流目標。

## 5. 車機：Android Auto 與 Apple CarPlay（延後，Phase 5 評估）

指揮車需要在車機大螢幕顯示全隊位置與導航。NexTAK 以 Android 為主，評估順序為 Android Auto 再 CarPlay：

- 兩者都只允許經核准的 App 類別（導航類）在車機畫自訂地圖：Android Auto 用 Car App Library 的導航範本並需 Google 審核；CarPlay 需向 Apple 申請導航類 entitlement。
- 第一版車機畫面只做：全隊位置地圖、導航到標記或隊友、新標記與求救通知；行車中禁止打字（平台規定）。
- 指揮車也可以直接用平板或 Windows 筆電跑 NexTAK，不一定需要車機整合；因此列為後期評估。

## 6. 驗收

見 TEST-PLAN AC-26（手錶）、AC-27（網頁指揮所）、AC-28（即時影像）。
