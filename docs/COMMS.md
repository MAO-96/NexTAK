# 通訊架構與 Mesh 三選一（COMMS）

> 狀態：設計（ADR-015、ADR-016，提議）。只有文件，尚無程式碼。
> 需求來源：交接文件 3.5「智慧通訊」（PRD §3.5）；Mao，2026-12-14：
> 「我有點想把 MESHTASTIC 跟 MESHCORE 跟 RETICULUM 用戶三種擇一分開用，MESHTASTIC 跟 MESHCORE 就很單純的讓獨立使用這些既有的用戶可以互傳（我剛剛想到，既然 TAK 傳送用 COT 檔一般外部的 APP 會看不懂，我們就把它當作一層隔離，我們可以在這些特殊通訊的設定裡面選是否 COT 檔外另外發明文讓沒有用 TAK 的人可以互通），RETICULUM 則是在這基礎下我們把通訊鏈路的自由選擇（包含但不僅限排序、封包大小限制、SF、CR 等等那些煩人設定）做進去，讓用戶可以很簡單的使用，可以在我們 APP 裡面很直覺的設定 RETICULUM 功能，讓用戶可以依照自己的硬體設備自己做直覺地離網、多實體層應用」
>
> **法規原則**（Mao 2026-12-14）：「這是國內外通用的 APP，所以就帶提示語就好，我們任何設定不設限特定國家法規等等，力求功能完整」。所有頻率、功率、加密、資料格式設定都不依國家法規鎖定或限制，只在相關設定旁顯示提示語，提醒使用者自行遵守當地法規、取得所需執照。
>
> Meshtastic 的細部設計在 `docs/MESHTASTIC.md`（ADR-013），本文件只寫三種 Mesh 共通的部分、MeshCore 與 Reticulum 的設計，以及它們和網路連線、備援切換怎麼接在一起。

## 1. 目標

1. **Mesh 後端三選一**：Meshtastic、MeshCore、Reticulum 一次只啟用一種（或關閉 Mesh）。三者的電台韌體、定址方式、加密與使用者族群都不同，不硬做成同一張網。
2. **和原生使用者互傳**：每個後端都能和「只用該生態原生 App 的人」互傳訊息（Meshtastic App、MeshCore App、Sideband／Columba 等 Reticulum App）。
3. **TAK 資料是天然的隔離層**：NexTAK 之間（以及 Meshtastic 上的 ATAK）以結構化 TAK 資料溝通，原生 App 看不懂也不會顯示。要不要**另外送一份人看得懂的文字**讓非 TAK 使用者也能讀，由使用者在該後端的設定裡逐項決定（§4）。
4. **Reticulum 做成多實體層的組網工具**：多個介面、使用順序、封包大小上限、LoRa 參數（頻率、BW、SF、CR、功率）、中繼角色，全部在 NexTAK 內設定。Reticulum 設定頁直接是進階設定，不另做簡易模式；LoRa 預設組合只是輔助選項（§7，Mao 2026-12-14）。光纖、網路線、Wi-Fi、HaLow 等實體媒介由外部硬體轉成 IP 網路，NexTAK 只管理介面類型（§7.3）。
5. **與網路連線、備援切換整合**：一般網路（TAK Server、區網）與 Mesh 後端由同一個傳輸管理層調度，落實 PRD §3.5 的三種通訊模式（§3）。
6. **類比對講機傳輸**（ADR-016）：接 BTECH UV-PRO 這類內建藍牙 KISS TNC 的對講機，或以音源線接一般對講機（Hammer 式音訊數據機），並把 APRS 轉成地圖聯絡人。它不是 Mesh 後端，可以和 Mesh 同時啟用（§8）。

不做：同時開兩種 Mesh 後端並在 App 內互相橋接（列為後續研究，§11）；在 NexTAK 內刷寫電台韌體（使用者用各家官方刷機工具）。

## 2. 名詞

| 名詞 | 意思 |
|---|---|
| Mesh 後端 | Meshtastic、MeshCore、Reticulum 其中一種，決定 NexTAK 用哪一套協定走離網通訊 |
| 原生使用者 | 只用該生態官方或主流 App 的人（Meshtastic App、MeshCore App、Sideband、Columba、MeshChat 等），沒有 TAK |
| TAK 資料 | NexTAK 送出的結構化資料（位置、聊天、標記、圖形、傷患回報等），以 TAK 相容格式編碼；原生 App 看不懂 |
| **可讀文字副本** | Mao 所說的「明文」：同一筆資料另外送一則人看得懂的文字。**它仍經過頻道或端對端加密**，只是內容是一般文字，所以文件與 UI 一律稱「可讀文字副本」，避免與「未加密」混淆 |
| 實體層介面 | Reticulum 用來送收封包的一條鏈路：LoRa 電台（RNode）、Wi-Fi 區網、網際網路 TCP、序列數據機等 |

## 3. 整體架構

### 3.1 分層

```
Flutter UI：通訊設定（模式、Mesh 後端、可讀文字副本、Reticulum 介面）· 連線狀態列
        │
Rust 核心
  傳輸管理（nextak-transport，新 crate）
    ├─ 通訊模式：一般／智慧備援／持續 Mesh（§3.3）
    ├─ 路徑選擇：IP 路徑（TAK Server、區網）或 Mesh 後端；第一階段單一路徑
    ├─ 離線佇列、去重、送達確認、頻寬與電量預算
    └─ 可讀文字副本產生器（§4，沿用 nextak-report 的文字格式）
  TAK 相容閘道（nextak-tak）：CoT ↔ NexTAK 模型
  Mesh 後端（同一時間只載入一個）
    ├─ nextak-mesh       Meshtastic（MESHTASTIC.md）
    ├─ nextak-meshcore   MeshCore Companion 協定（§6）
    └─ nextak-rns        Reticulum／LXMF（§7）
  對講機傳輸（可與 Mesh 同時啟用）
    └─ nextak-radio      AX.25、KISS、APRS 編解碼、1200 bps AFSK 軟體數據機（§8）
        │
Transport Adapters（只送收位元組＋連線狀態，AGENTS.md §7）
  TCP/TLS · UDP 多播 · BLE · 藍牙序列（KISS TNC）· USB 序列（含 PTT）· 音訊輸入輸出 · TCP 至電台
        │
平台層：Android Kotlin · iOS Swift · Windows
```

- 三個 Mesh 後端對上層提供同一組介面：送出 NexTAK 模型物件、收到 NexTAK 模型物件、收到原生使用者的文字、節點與聯絡人清單、連線狀態與鏈路品質。UI 與核心其他模組不知道底下是哪一種。
- BLE、USB 序列這類 Adapter 三個後端共用；差別在上面的協定 crate。

### 3.2 為什麼三選一

| 理由 | 說明 |
|---|---|
| 硬體本來就三選一 | 同一塊 LoRa 板（Heltec V3、T-Beam、RAK4631、T-Echo 等）一次只能刷一種韌體：Meshtastic、MeshCore Companion 或 RNode。使用者手上的電台決定後端 |
| 三張網路互不相通 | LoRa 調變參數、封包格式、加密、定址都不同，空中互相聽不懂 |
| 團隊要一致 | 同隊的人用同一種後端才能互通；團隊 Data Package 可帶「建議後端與頻道設定」，加入團隊時一鍵套用 |
| 降低複雜度 | 同時維持多個後端會讓去重、送達確認、電量管理變得很難預測；實戰要的是可預期 |

### 3.3 通訊模式（PRD §3.5 落實）

| 模式 | 行為 | 適合 |
|---|---|---|
| **一般** | 只走網路（TAK Server、區網）；Mesh 後端可開著收資料，但不主動送 | 有穩定網路的勤務 |
| **智慧備援**（預設） | 網路可用時走網路；網路斷線（TAK Server 心跳逾時或系統回報無網路）時，佇列中的資料改走 Mesh 後端，並把位置回報降頻到 Mesh 的預算；網路恢復後切回並補送 | 大多數情況 |
| **持續 Mesh** | Mesh 後端一直保持連線並送出，網路有沒有都一樣；適合團隊只靠 Mesh 的離網作業 | 山區、災區、演習 |

- **中繼**（幫別人轉送）與**背景常駐**分開設定，和模式無關：Meshtastic、MeshCore 的中繼由電台角色決定；Reticulum 由「轉送」開關決定（§7.5）。背景常駐受平台限制（PLATFORM-GAPS IOS-01）。
- **Reticulum 本身是多介面網路**：Reticulum 後端內部可以同時有 LoRa、Wi-Fi、網際網路等介面，並自己選路（§7）。對傳輸管理而言，它仍是「一個 Mesh 後端」；智慧備援在 Reticulum 之外只決定「走 TAK 網路還是走 Reticulum」。
- **第一階段單一路徑**：同一筆資料只走一條路徑，不在網路與 Mesh 上同時送（多路徑列為後續研究）。
- 狀態列永遠顯示目前實際走哪一條：例如「網路 · TAK Server」「Mesh · Meshtastic（3 個節點）」「Mesh · Reticulum：LoRa＋Wi-Fi」。

### 3.4 傳輸管理共通規則

- **佇列**：每筆資料有優先等級（緊急求救、傷患回報 > 聊天、標記 > 位置）；Mesh 頻寬不足時先送高優先，位置只保留最新一筆。
- **去重**：以「來源 uid＋物件版本」去重；同一物件從網路與 Mesh 兩邊收到只顯示一次。可讀文字副本的去重見 §4.4。
- **頻寬預算**：每個後端回報可用速率與通道使用率（Meshtastic channel utilization、MeshCore 空中時間、Reticulum 介面位元率與 airtime 限制），傳輸管理據此調整位置回報間隔，UI 顯示「目前每則約 N 秒送出」。
- **電量**：低電量時自動拉長位置間隔，關閉可讀文字副本中的位置項目。

## 4. 可讀文字副本（三個後端共通）

### 4.1 設定項目

每個 Mesh 後端的設定頁各有一組，彼此獨立：

| 項目 | 送出的文字範例 | 預設 |
|---|---|---|
| 聊天 | 原文 | 關 |
| 標記與圖形 | `[MARK] OP-2 51R TG 12345 67890` | 關 |
| 傷患回報（MIST、9-Line） | CASUALTY-REPORT.md §4.4 單行精簡格式 | 關 |
| 緊急求救 | `[SOS] ALPHA-3 51R TG 12345 67890 1430H` | 關 |
| 位置 | `[POS] ALPHA-3 51R TG 12345 67890` | 關（Meshtastic、MeshCore 由電台原生位置廣播即可，見各節） |

- **快速選擇**：「隔離（只送 TAK 資料）」＝全部關閉，是預設值；「與原生使用者互通」＝開啟聊天、傷患回報、緊急求救。進階可逐項調整。
- 座標格式依團隊設定（MGRS 或經緯度）；文字固定用英文縮寫（沿用 ADR-012 決定，中文每字 3 位元組，Mesh 放不下）。
- 開啟任一項時，設定頁顯示「這會讓同頻道所有原生使用者看得到這些內容」與每小時預估多佔用的空中時間。
- 頻道使用公開或預設金鑰時（Meshtastic 預設 LongFast、MeshCore Public 與 hashtag 頻道），開啟可讀文字副本前再確認一次。

### 4.2 收到原生使用者的文字

- 原生使用者送來的文字顯示在聊天的「Mesh 使用者」分組，標示後端圖示（例如「MeshCore · BOB」）；NexTAK 回覆時只送文字。
- 文字符合傷患回報精簡文法時，另解析成結構化傷患（ADR-012）；符合 `[MARK]`、`[SOS]`、`[POS]` 文法時，提示「轉成地圖標記？」由使用者確認，不自動上圖（避免任何人在公開頻道打字就在大家地圖上放東西）。

### 4.3 送往原生使用者的方式

| 後端 | TAK 資料走 | 可讀文字副本走 | 原生 App 顯示 |
|---|---|---|---|
| Meshtastic | TAK 埠 72／78、NexTAK 私有埠 256 | 一般文字訊息（埠 1） | 頻道聊天 |
| MeshCore | 頻道資料封包（Channel Data Datagram，NexTAK 專用 data type，§6.3） | 頻道文字訊息，或對個別聯絡人的私訊 | 頻道或私訊聊天 |
| Reticulum | LXMF 訊息的自訂欄位（§7.7） | 同一則 LXMF 訊息的本文 | Sideband、Columba 等的聊天 |

### 4.4 NexTAK 之間不重複顯示

NexTAK 收到另一台 NexTAK 送的可讀文字副本時，若在 30 秒內已收到同一來源的 TAK 資料且內容對得上（以來源節點＋內容雜湊比對），就不再顯示文字副本。來源是否為 NexTAK，由各後端的能力宣告判斷（Meshtastic 私有埠 256、MeshCore NexTAK data type、Reticulum LXMF 自訂欄位）。

## 5. Meshtastic 後端

細節見 `docs/MESHTASTIC.md`。本設計帶來的調整：

- Mao 2026-12-14 原本表示「不需要和 Meshtastic App 本身的聊天互通」；改為**可讀文字副本是使用者選項**（§4），預設關閉。原生使用者在頻道打的字，NexTAK 一律接收顯示（§4.2）。
- 位置：電台依角色本來就會廣播一般位置封包（埠 3），Meshtastic App 使用者看得到 NexTAK 隊員的位置，所以位置不另送文字。
- 標記：除了文字，可選擇另送 Meshtastic 航點（埠 8），讓 Meshtastic App 在地圖上顯示（Phase 0.6 實測後決定是否納入，MESHTASTIC.md §10）。

## 6. MeshCore 後端

### 6.1 背景（2026-12-14 查證）

- MeshCore 是另一套 LoRa Mesh 韌體，以文字通訊為主，路由採「先洪泛、找到路徑後改直送」。手機透過 **Companion 韌體**連電台：BLE Companion 或 USB 序列 Companion（部分 ESP32 機種另有 Wi-Fi）。
- Companion 協定公開：BLE 用 Nordic UART 服務（`6E400001-B5A3-F393-E0A9-E50E24DCCA9E`）；指令與回應為二進位格式。官方函式庫有 JavaScript（`meshcore.js`，MIT）與 Python（`meshcore_py`）。
- 頻道三種：**Public**（公開金鑰，人人可讀）、**hashtag 頻道**（金鑰＝`SHA-256("#名稱")` 前 16 位元組，猜得到名稱就讀得到，不算私密）、**私人頻道**（隨機 16 位元組金鑰）。電台頻道數依機種為 1、8 或 40 個，0 號固定為 Public。
- 頻道分享 QR：`meshcore://channel/add?name=<名稱>&secret=<金鑰>`；聯絡人 QR：`meshcore://contact/add?name=…&public_key=…&type=…`。
- 文字訊息每則上限 133 字元。
- **頻道資料封包**（Channel Data Datagram）：可在頻道上送二進位資料，帶 16 位元 data type；酬載上限 **165 位元組**；不附發送者身分與時間，應用程式要自己帶。data type `0x0100`–`0xFEFF` 由各應用向 MeshCore 登記，`0xFF00`–`0xFFFF` 為開發測試用、免登記。原生 App 不認得的 data type 不顯示，這就是天然的隔離層。
- 授權：MeshCore 韌體 MIT（Scott Powell／Ripple Radios），`meshcore.js` MIT；官方手機 App 與 T-Deck 韌體不開源。NexTAK 依公開協定文件在 Rust 實作 Companion 協定，沒有授權問題。
- 目前沒有 ATAK 走 MeshCore 的外掛或標準格式，所以 MeshCore 上的 TAK 資料只在 NexTAK 之間有意義。
- 來源：[MeshCore Companion 協定](https://github.com/meshcore-dev/MeshCore/blob/main/docs/companion_protocol.md)、[data type 登記表](https://github.com/meshcore-dev/MeshCore/blob/main/docs/number_allocations.md)、[MeshCore FAQ](https://github.com/meshcore-dev/MeshCore/blob/main/docs/faq.md)、[MeshCore 授權](https://github.com/meshcore-dev/MeshCore/blob/main/license.txt)。

### 6.2 功能

| 功能 | 做法 |
|---|---|
| 連線 | BLE（主要）、USB 序列；Wi-Fi Companion 待實測 |
| 加入頻道 | 掃 `meshcore://channel/add` QR、貼上網址、或輸入 hashtag 名稱；也能產生 QR 給原生使用者 |
| 聯絡人 | 讀取電台聯絡人清單；掃聯絡人 QR 新增；私訊 |
| 位置 | 電台廣告（advert）可帶座標，原生 App 看得到；NexTAK 同步把手機定位寫入電台並控制廣告間隔 |
| TAK 資料 | 頻道資料封包（§6.3） |
| 電台設定 | 名稱、頻率與 LoRa 預設值、發射功率、廣告間隔；中繼器、Room Server 的設定不做，請用官方設定工具 |

### 6.3 TAK 資料格式

- 每則頻道資料封包：`data type`（開發期用 `0xFF00`，對外發布前向 MeshCore 登記 NexTAK 專用值）＋ NexTAK 訊框：1 位元組版本與類型、2 位元組發送者短 ID、2 位元組時間（相對分鐘），再接內容。
- 內容沿用 Meshtastic 的 **TAKPacketV2 線上格式**（1 位元組字典旗標＋zstd 壓縮 protobuf，`0xFF` 未壓縮），同一套編解碼器、同一份字典；NexTAK 擴充欄位（樓層、傷患結構）沿用私有埠 256 的格式（MESHTASTIC.md §6.3）。
  - 好處：只要維護一套 TAK 編碼；日後要做 Meshtastic ↔ MeshCore 橋接時不必轉格式。
  - 長度：165 位元組扣掉 5 位元組訊框剩 160 位元組。TAKPacket-SDK 官方範例壓縮後中位數 94 位元組，位置、聊天、多數標記放得下；放不下時先去掉 remarks，再不行就改送文字說明並提示使用者（同 Meshtastic 規則）。
  - 字典授權與 Meshtastic 相同（GPL-3.0，MESHTASTIC.md §3.2），App Store 版沒有字典時送未壓縮。
- 隊伍：每個 NexTAK 團隊對應一個 MeshCore 私人頻道；不建議用 Public 或 hashtag 頻道送 TAK 資料（UI 紅色警告）。

## 7. Reticulum 後端

### 7.1 背景（2026-12-14 查證）

- Reticulum（RNS）是以密碼學身分定址的網路堆疊，**不綁定實體層**：同一個節點可同時用 LoRa（RNode 韌體電台）、Wi-Fi 區網、網際網路 TCP、序列數據機、業餘無線電 KISS／AX.25 等介面，網路自己找路、跨介面轉送。網路層 MTU 固定 500 位元組，最低可在每秒 5 位元的鏈路上運作。
- 訊息層是 **LXMF**：點對點、可經「傳遞節點」（propagation node）存後轉送；訊息有本文與欄位（field），欄位含位置遙測（`0x02`）、附件、以及應用程式自訂欄位（`0xFB` 類型、`0xFC` 資料、`0xFD` 中繼資料）。原生 App：Sideband、Columba（Android）、MeshChat、NomadNet。
- 群組：Reticulum 的群組（GROUP）目的地目前**不會跨多跳轉送**，只到直接聽得到的鄰居；多跳的團隊通訊要靠點對點 LXMF 或中繼節點分送。
- 介面設定項目（官方手冊 1.6 版）：`enabled`、`mode`（full、gateway、access_point、roaming、boundary）、`gravity`（選路偏好，正值較優先）、`outgoing`（只收不發）、`network_name` 與 `passphrase`（介面存取碼 IFAC，同一頻率上切出獨立網段）、`announce_cap`（公告佔用頻寬上限，預設 2%）、`bitrate`；RNode 另有 `frequency`、`bandwidth`、`txpower`、`spreadingfactor`（7–12）、`codingrate`（5–8，即 4/5–4/8）、`airtime_limit_short`／`airtime_limit_long`（短期約 15 秒、長期 60 分鐘的空中時間百分比上限）。
- 來源：[Reticulum 介面手冊](https://github.com/markqvist/Reticulum/blob/master/docs/source/interfaces.rst)、[Reticulum 概念說明](https://github.com/markqvist/Reticulum/blob/master/docs/source/understanding.rst)、[LXMF 欄位定義](https://github.com/markqvist/LXMF/blob/master/LXMF/LXMF.py)、[FOSDEM 2026 Reticulum 實作現況](https://fosdem.org/2026/events/attachments/9NCWUR-reticulum_community_meetup_implementations_migration_and_future/slides/262533/reticulum_dimz1j8.pdf)。

### 7.2 授權：Reticulum 是三者中最需要注意的（2026-12-14 查證）

| 元件 | 授權 | 能不能進 NexTAK |
|---|---|---|
| Reticulum（官方 Python 實作，1.6.2）、LXMF | **Reticulum License**：MIT 加兩條限制：(1) 不得用於「功能包含蓄意傷害人類」的任何系統；(2) 不得用於建立 AI／機器學習訓練資料 | **不採用**（見下） |
| Sideband（官方 Android App） | CC BY-NC-SA 4.0（禁止商業使用） | 不採用 |
| RNode 韌體（電台端） | GPL-3.0 | 使用者自行刷在電台，NexTAK 不散布；相容 |
| Reticulum-rs（Beechat Network Systems，Rust） | MIT | 可用；目前介面以 TCP、序列、Kaonic 為主 |
| LXMF-rs／Fabric（FreeTAKTeam，Rust，含 Reticulum 與 LXMF、FFI） | EPL-2.0，並宣告 GPL-2.0-or-later 為次要授權，可併入 GPL-3.0 專案 | 可用；官方說明有 RNode／LoRa、Sideband、Columba 的實機互通紀錄，但自稱「不是完整的直接替代品」 |
| Columba（Android 原生 Reticulum App） | MPL-2.0 | 互通測試對象 |

**為什麼不用官方 Python 實作**：

1. **與 GPL 不相容**：Reticulum License 在 MIT 上加了使用限制，GPL-3.0 不允許再加限制。NexTAK 使用 Meshtastic 的 GPL 元件，無法同時滿足兩邊。
2. **「傷害人類」條款**：條款只約束使用其軟體的系統，解讀權在著作權人；NexTAK 不打包其程式碼，這個條款就不適用。（第 1 點的 GPL 不相容本身就足以排除打包。）

**Reticulum 的規則**（寫入 AGENTS.md §4；Rust 實作與律師時機已於 2026-12-15 決定，見 §11 第 1、2 點）：

- 不得把它們加為相依或打包進 App。
- 使用獨立 Rust 實作，以互通測試（對 Sideband、Columba、Python rnsd）驗證。
- A 階段使用既有的獨立 Rust 實作（首選 LXMF-rs／Fabric，備選 Reticulum-rs）；B 階段可改為 NexTAK 自有實作。
- 正式發布含 Reticulum 的版本前由律師確認授權風險（§11 第 2 點）。

### 7.3 介面類型：App 只管四類介面（Mao 2026-12-14 確認）

> Mao：「實體層的多元，它可以藉由我們搭建的 RETICULUM 連接去作連通，光纖、實體網路線、LORA、HALOW 等等都可以應用，還是說這其實是我們外面的硬體該處理的，我們設定就只要管它從手機的藍芽還是 WIFI 還是網路出去就好了？可是還會有電腦的版本對吧」

Reticulum 不挑實體層，它只認「介面」。所以 NexTAK 不逐一處理每種實體媒介，只管理四類介面；多種實體層能混用，靠的是 Reticulum 在介面之間自動選路與轉送。

| 介面類型 | 對應的 Reticulum 介面 | 涵蓋的實體媒介 | 誰負責實體層 |
|---|---|---|---|
| **LoRa** | RNode 介面（USB 或藍牙連 RNode 電台） | LoRa（sub-GHz、2.4 GHz） | NexTAK 設定 LoRa 參數（§7.4） |
| **區網** | 自動探索介面（IPv6 多播）或 UDP 介面 | Wi-Fi、網路線、光纖、Wi-Fi HaLow、MANET 電台、任何能跑 IP 的鏈路 | 外部硬體（交換器、光電轉換器、HaLow 基地台、MANET 電台）；NexTAK 只要看到「有一個區網」 |
| **遠端 TCP** | TCP 用戶端／伺服器介面 | 網際網路、行動網路、VPN、衛星網路 | 作業系統與網路設備 |
| **序列／KISS** | 序列、KISS、AX.25 KISS 介面 | 封包無線電、業餘無線電 TNC、序列數據機 | 外部數據機；可填呼號（AX.25 識別用） |

- 設定頁是一張**介面清單**，每張卡片是一個介面：類型、連到哪個裝置或網路、參數、組別（§7.5）、即時狀態（是否連上、收發計數、空中時間使用率、最後聽到的節點數）。
- 新增介面時列出目前偵測到的可用項目（已接的 RNode、目前連上的 Wi-Fi 或有線網路、序列埠），選了再填參數。
- 匯入：可貼上或匯入既有的 Reticulum 設定檔（INI 格式的 `[interfaces]` 區段），NexTAK 轉成卡片；也可把整份設定匯出（§7.8）。只解析設定檔格式，不使用 Python 程式碼（§7.2）。

**平台與預設角色**：三個平台用同一套設定邏輯，差別只在可用的介面與預設角色。

| 平台 | 常見介面 | 預設角色（§7.5） |
|---|---|---|
| Android、iOS 手機 | LoRa（藍牙；Android 另可 USB）、區網（Wi-Fi）、遠端 TCP（行動網路） | 一般隊員（終端，不轉送） |
| Windows 電腦 | 同時接多台 RNode（USB）、網路線或光纖區網、遠端 TCP、序列／KISS | 中繼站或指揮所閘道（開啟轉送），把 LoRa 網與有線網路接在一起 |

角色只是預設值，手機也能設成中繼，電腦也能只當終端。

### 7.4 LoRa 參數：完整欄位，預設組合當輔助

RNode 介面卡片直接顯示頻率、BW、SF、CR、功率、空中時間上限等全部欄位（Mao 2026-12-14：直接是進階設定）。上方有「套用預設組合」按鈕幫忙一次填好常用值，填好後仍可逐項修改。任何修改都即時顯示試算結果。

| 預設組合（初始值，Phase 實測後調整） | BW | SF | CR | 約略位元率 | 200 位元組單則空中時間 |
|---|---|---|---|---|---|
| 最遠距離 | 125 kHz | 11 | 4/8 | 約 336 bps | 約 5 秒 |
| 平衡（預設） | 125 kHz | 9 | 4/5 | 約 1.76 kbps | 約 1 秒 |
| 最快（近距離、人多） | 250 kHz | 7 | 4/5 | 約 10.9 kbps | 約 0.2 秒 |

- 位元率公式：`SF × BW ÷ 2^SF × 4 ÷ (CR 分母)`；空中時間以 Semtech LoRa 公式（含前導碼與標頭）計算，實作時以單元測試對照 Semtech 計算器。
- 欄位與檢查：
  - 頻率：電台硬體支援的全範圍都可設定，不依國家鎖定。可選「地區參考值」快速帶入常見頻段（例如台灣 920–925 MHz），旁邊顯示提示語「請確認符合當地無線電法規」。
  - BW：7.8 kHz–500 kHz 的標準值下拉選單。
  - SF：7–12 滑桿，旁邊顯示「距離 ↑ 速度 ↓」。
  - CR：4/5–4/8。
  - 發射功率：可設到電台機種上限；提示語提醒當地可能有功率上限。
  - 空中時間上限：短期與長期百分比，預設不限；可從地區參考值帶入常見的工作週期，並顯示提示語。
- **同一頻道的所有電台參數必須完全相同**：只要一個人的 SF 或 CR 不同，他就完全連不上。卡片顯示「與隊友不同就互相聽不到」的提示，以及「參數指紋」（頻率、BW、SF、CR 雜湊的 4 碼），讓隊員口頭核對。
- **全隊一致靠分享 QR，不分主從**（Mao 2026-12-15：「在建立完，任何人都可以分享 QR（不用特別分主僕）」）：通訊設定建立好之後，任何成員都能從自己的裝置產生「通訊設定 QR」給別人掃描套用（§7.8）。

### 7.5 使用順序、中繼角色、封包大小

**使用順序（排序）**

- 介面清單可拖拉排序，並分成三組：
  - **主要**：一直開著。
  - **備援**：主要介面都沒有可用路徑（找不到目的地或連續送達失敗）超過設定秒數時才啟用；主要恢復後自動停用。
  - **只收不發**：只聽不送（例如在敏感區域保持無線電靜默，但仍收資料）。
- 實作方式：NexTAK 自己控制介面啟停（對應 `enabled`、`outgoing`）；所用的 Rust 實作支援選路偏好（`gravity`）時，同一組內的順序再轉成偏好值。不依賴特定實作有沒有這個功能。
- 介面清單上方有一個總開關「**無線電靜默**」：所有無線電介面改為只收不發，一鍵恢復。

**我的角色（中繼）**

角色選單一次設好轉送與各介面的 `mode`，選完仍可在各介面卡片上逐項修改。預設值依平台而定（§7.3）：

| 選項 | 對應設定 | 說明 |
|---|---|---|
| 一般隊員（手機預設） | 不轉送；介面 full | 只收發自己的資料，最省電 |
| 中繼站（車載、制高點） | 開啟轉送；LoRa 介面 full | 幫隊友轉送，耗電較多 |
| 移動中繼（車上帶著 LoRa 與 Wi-Fi） | 開啟轉送；LoRa 介面 roaming | 車內設備透過車上 LoRa 與外界相通 |
| 指揮所閘道（同時有網路與 LoRa；電腦預設） | 開啟轉送；LoRa 介面 access_point 或 gateway；網路介面 boundary | 把 LoRa 隊員接到網路上的其他小隊，且不讓網路上的大量公告淹沒 LoRa |

各介面卡片可直接改 `mode`、`announce_cap`、公告間隔。

**封包大小上限**

- Reticulum 網路層 MTU 固定 500 位元組，NexTAK 不改。這裡的「封包大小上限」指 **NexTAK 每則資料**的上限，依介面類型分級：

| 介面類型 | 預設每則上限 | 超過時 |
|---|---|---|
| LoRa、序列數據機（位元率 < 10 kbps） | 200 位元組（TAKPacketV2 壓縮後） | 去 remarks → 改送文字說明 → 拒送並提示 |
| 區網、網際網路（位元率 ≥ 1 Mbps） | 64 KB | 自動以 LXMF 大型資料（分段）傳送；可傳照片 |
| 中間 | 依位元率自動計算，可手動調 | 同上 |

- 送出時依**實際會走的介面**判斷（由路徑表得知）；走不到快速介面時，照片等大型資料留在佇列，UI 顯示「等待高速鏈路」。
- 快速鏈路上可改送完整 CoT（壓縮），保留 TAKPacketV2 沒有的欄位；慢速鏈路一律用 TAKPacketV2。

### 7.6 網段名稱與密碼

Reticulum 的介面存取碼（IFAC）在 UI 稱為「**網段名稱與密碼**」：同一個 LoRa 頻率或同一個區網上，只有名稱與密碼相同的設備會互相處理封包。可自動產生隨機密碼，隨通訊設定 QR 分享（§7.8）。沒有設定時 UI 顯示黃色提示「這個介面上的所有 Reticulum 設備都會參與轉送」。

### 7.7 TAK 資料與原生使用者

- **身分**：每台 NexTAK 有一個 Reticulum 身分（金鑰存平台金鑰庫），對外公告一個 LXMF 收件位址；呼號作為顯示名稱。身分可匯出備份，也可匯入 Sideband、Columba 的身分。
- **TAK 資料**：放在 LXMF 訊息的自訂欄位：`0xFB` 類型＝`nextak/takv2`（或快速鏈路上的 `nextak/cot-z`），`0xFC` 資料＝TAKPacketV2 位元組（或壓縮 CoT）。原生 App 不認得自訂欄位，不會顯示，就是隔離層。
- **可讀文字副本**：開啟時，同一則 LXMF 訊息的本文放可讀文字；關閉時本文留空。因為 LXMF 是點對點，只有收件人收得到。
- **位置給原生使用者**：Sideband、Columba 用 LXMF 遙測欄位（`0x02`）分享位置。其格式定義在 Sideband（非商業授權）程式碼中：可以閱讀以了解格式（§7.2），自行實作編解碼，並以線上封包觀察驗證；不相容時只送 `[POS]` 文字（§4.1）。
- **團隊分送**：GROUP 目的地不跨多跳，所以分兩層：
  - 直接聽得到的隊友：用團隊 GROUP 目的地廣播位置（一次送出，全部鄰居收到）。
  - 其他隊友與聊天、標記、傷患回報：逐一送 LXMF（可靠、可存後轉送）；人數多時建議設一台「中繼站」或團隊傳遞節點代為分送。
  - 實際做法在 Phase 實測後定案（§11）。
- **ATAK**：目前沒有 ATAK 走 Reticulum 的標準格式。FreeTAKTeam 的 R3AKT 正在做 Reticulum 上的 TAK 應用，日後若公開格式，NexTAK 再評估對齊。

### 7.8 分享

- **匯出與匯入設定檔**：整份介面清單（不含個人身分金鑰與網段密碼以外的私密資料），可存成檔案或 QR，在另一台裝置匯入。
- **身分 QR**：自己的 LXMF 位址，讓 Sideband、Columba 使用者加為聯絡人。
- **通訊設定 QR，人人可分享**（Mao 2026-12-15：「在建立完，任何人都可以分享 QR（不用特別分主僕）」）：內容含 LoRa 參數（頻率、BW、SF、CR）、網段名稱與密碼、建議介面類型（不含個人身分金鑰與自己的硬體設定）；任何成員都能產生，沒有隊長或管理者的特殊角色。掃描後先顯示差異（例如「SF 9 → 11」），確認才套用，再補上自己的硬體（選哪一台 RNode）。同一格式也能放進團隊資料包。QR 含密碼，產生時提醒避免被拍照。三種 Mesh 後端用同一套做法（Meshtastic、MeshCore 另相容各自的官方頻道 QR）。

### 7.9 診斷

- 節點與路徑：已知目的地、跳數、經過哪個介面、最後聽到時間。
- 「測試連線」：對指定隊友送探測封包，顯示來回時間與經過的介面。
- 介面統計：收發位元組、空中時間使用率、被 airtime 上限擋下的次數。

## 8. 類比對講機傳輸（ADR-016）

> 需求來源：Mao，2026-12-14：「是不是 TAK 前陣子有出可以接寶豐無線電的 PLUGIN」，並同意把類比對講機傳輸加進通訊設計。

### 8.1 背景（2026-12-14 查證）

| 做法 | 怎麼運作 | 硬體 | 互通對象 |
|---|---|---|---|
| **內建 KISS TNC 的對講機** | 對講機內建 1200 bps AFSK（Bell 202）數據機與 AX.25 TNC，手機以藍牙用 KISS 協定送收封包，手機不必處理聲音 | BTECH（Baofeng 美國品牌）UV-PRO、UV-50PRO（同平台機種如 VGC VR-N76）；BTECH 官方發布 ATAK 外掛與教學 | APRS（APRSdroid 等）、Winlink；ATAK＋BTECH 外掛 |
| **音訊數據機（Hammer 式）** | 手機用軟體把資料調變成聲音，經音源線送進對講機麥克風；對講機以 VOX 或序列埠控制發射 | 幾乎任何對講機（例如 UV-5R）＋ Digirig 這類音源線（含 USB 音效卡與序列埠 PTT） | ATAK＋Hammer 外掛（TAK 產品中心發布的「HAMMER」，以語音通道傳 TAK 資料） |
| **APRS 轉 CoT** | 接收 APRS 位置與訊息，轉成 TAK 地圖上的聯絡人 | 上面任一種，或 APRS-IS 網際網路閘道 | 所有 APRS 使用者；現有實作 aprscot（Python，Apache-2.0，Sensors & Signals） |

- 1200 bps AFSK AX.25 是 APRS 的標準，有公開規格，所以上面兩種硬體走的是**同一套協定**：差別只在數據機在對講機裡（KISS TNC）還是在手機裡（軟體數據機）。
- 相關軟體授權：Dire Wolf（軟體 TNC）GPL-2.0-or-later、minimodem GPL-3.0-or-later；aprscot Apache-2.0。Hammer 的協定細節需實機錄製確認，屬 ATAK 生態的政府發布外掛，引用前查清授權並記入 SETUP §7.1。
- 來源：[BTECH UV-PRO TNC](https://baofengtech.com/tag/tnc/)、[BTECH 藍牙 TNC 說明](https://baofengtech.com/?p=267522)、[Hammer 外掛介紹](https://www.civtak.org/tag/hammer)、[Hammer 搭配 Digirig](https://forum.digirig.net/t/the-atak-hammer-plugin-works-with-the-yaesu-vx8-dr-thanks-to-the-digirig/176)、[aprscot](https://github.com/snstac/aprscot)、[業餘無線電管理辦法](https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode=K0060032)。

### 8.2 和 Mesh 三選一的關係：可以同時啟用

- 對講機傳輸**不是 Mesh 後端**，是另一條獨立的傳輸路徑，可以和任一個 Mesh 後端（或關閉 Mesh）同時開著。原因：它用的是 VHF／UHF 對講機，不和 LoRa 電台搶硬體；典型用法是「隊內走 Meshtastic，對外和只有對講機的單位走 APRS」。
- 智慧備援的順序：網路 → Mesh 後端 → 對講機。對講機只有 1200 bps 且通道共用，預設只承載**緊急求救、傷患回報、位置**；聊天要手動選「經對講機送出」。
- Reticulum 本身也有 KISS／AX.25 KISS 介面，可以把 UV-PRO 或軟體數據機當成 Reticulum 的一個介面（§7.3 序列／KISS 類），照一般介面設定。Reticulum 一律加密，介面卡片顯示提示語：「許多國家的業餘頻段禁止加密通訊，請確認當地法規與執照」。

### 8.3 功能

| 功能 | 內建 TNC（UV-PRO 等） | 音訊數據機（一般對講機） |
|---|---|---|
| 連線 | 藍牙 KISS（Android 先做；連線方式以實機確認） | 音源線（耳機孔或 USB 音效卡，例如 Digirig） |
| 發射控制 | 對講機自己控制 | VOX（最簡單，需調 TX Delay）或序列埠 RTS／DTR PTT（Digirig） |
| 數據機 | 對講機內建 1200 bps AFSK | NexTAK 內建 1200 bps AFSK（Bell 202，Rust 自寫，以 Dire Wolf 測試音檔驗證解碼率）；9600 bps 列後續 |
| 設定 | TX Delay、Tail、路徑（WIDE1-1 等）、呼號與 SSID | 同左，另加音量校準（送測試音、看對方解碼）、VOX 前導音長度 |

### 8.4 送什麼：低頻寬下的精簡方式

1200 bps 每秒約 150 位元組，加上 TX Delay 與 AX.25 標頭，一則 100 位元組的資料約佔頻道 1 秒；同一頻道上大家輪流用。對講機的設定和其他傳輸一樣分成兩層，全部可自由開關（§8.5 只是提示語）：

| 設定 | 內容 | 預設 |
|---|---|---|
| **TAK 資料** | TAKPacketV2 二進位（同 §6.3 的編碼），NexTAK 之間保留結構與樓層等欄位 | 開 |
| **加密 TAK 資料** | 以團隊金鑰加密 TAK 資料，只有同隊 NexTAK 解得開 | 關（旁邊顯示提示語，使用者可自行開啟） |
| **APRS 可讀文字副本** | 位置、聊天、緊急求救、傷患回報、標記各自開關，以 APRS 標準格式送出，所有 APRS App 都看得懂 | 位置、緊急求救、傷患回報開；聊天、標記關 |

各類資料的精簡方式：

| 資料 | TAK 資料 | APRS 可讀文字副本 |
|---|---|---|
| 位置 | TAKPacketV2 PLI | APRS 位置回報（壓縮格式，含呼號、符號、航向速度），約 30–50 位元組 |
| 聊天 | TAKPacketV2 GeoChat | APRS 訊息（每則 ≤ 67 字元，可指定對方呼號，帶確認） |
| 緊急求救 | TAKPacketV2 緊急事件 | APRS 訊息＋位置回報帶緊急狀態 |
| 傷患回報 | TAKPacketV2 CASEVAC | CASUALTY-REPORT.md §4.4 單行精簡格式，超過 67 字元自動拆成編號的多則 APRS 訊息 |
| 標記 | TAKPacketV2 標記 | APRS 物件（Object，名稱 ≤ 9 字元＋座標＋符號） |
| 圖形、路線 | TAKPacketV2（放得下才送） | 不送 |
| 照片 | 不送（1200 bps 不實際） | 不送 |

- 位置採 Smart Beaconing（移動快時才頻繁送）；TAK 資料與 APRS 副本同時開時，接收端 NexTAK 依 §4.4 去重。
- NexTAK 會把收到的 APRS 位置、訊息、物件轉回 NexTAK 模型（照 aprscot 的做法：APRS 站台顯示為地圖聯絡人，APRS 符號對應 TAK 圖示）。
- **與 ATAK＋BTECH 外掛、ATAK＋Hammer 互通**：兩者的線上格式需實機錄製後確認（TAK-COMPATIBILITY #28、#29），確認前不列為驗收項目。
- 接收 APRS-IS（網際網路 APRS）作為額外資料來源；送出到 APRS-IS 需要呼號與 APRS-IS 驗證碼（APRS-IS 本身的規則）。

### 8.5 法規提示語（不設限）

依 Mao 2026-12-14 的原則，NexTAK 不依任何國家法規鎖定對講機功能，只在相關設定旁顯示提示語：

| 位置 | 提示語要點 |
|---|---|
| 第一次啟用對講機傳輸 | 「使用業餘或其他無線電頻段可能需要執照，請遵守當地法規。」可勾選「不再顯示」 |
| 呼號欄位 | AX.25 封包需要一個發送位址，業餘頻段通常須填自己的合法呼號；欄位不強制驗證格式 |
| 加密 TAK 資料開關 | 「許多國家（例如台灣、美國）的業餘頻段禁止加密通訊；專用或公務頻率依其執照規定。」 |
| TAK 資料開關 | 「部分國家對業餘頻段可用的數據格式有規定（例如台灣須報備非列舉的數據碼）。」 |
| 頻率與功率 | 「請確認頻率與功率符合當地法規。」 |

所有提示語都有中英兩版，依介面語言顯示（ADR-017）。英文版要點：

| 位置 | English |
|---|---|
| 第一次啟用對講機傳輸 | "Transmitting on amateur or other radio bands may require a license. Follow your local regulations." |
| 呼號欄位 | "Amateur bands usually require your own licensed call sign." |
| 加密 TAK 資料開關 | "Many countries (e.g. Taiwan, the US) prohibit encryption on amateur bands. Licensed private or government frequencies follow their own license terms." |
| TAK 資料開關 | "Some countries regulate which data formats may be used on amateur bands." |
| 頻率與功率 | "Make sure the frequency and power comply with your local regulations." |

參考（2026-12-14 查證，台灣業餘無線電管理辦法）：須領有執照與呼號才能發射（第 6 條）、不得使用未經核准的密語或密碼通信（第 42 條第 1 項第 7 款）、非列舉數據碼須報備（第 31 條）、每 10 分鐘至少報一次呼號（第 29 條）、不得營利或第三者通信（第 42 條第 1 項第 3、11 款）。這些只用來撰寫提示語，不是功能限制，也不是法律意見。

## 9. 平台

| 平台 | Meshtastic | MeshCore | Reticulum | 缺口 |
|---|---|---|---|---|
| Android | BLE、USB、TCP | BLE、USB | RNode（USB、BLE）、區網自動探索、TCP、序列 | 無 |
| iOS | BLE、TCP | BLE（USB 不可） | RNode 只能 BLE；區網自動探索需 multicast entitlement（IOS-02）；TCP 可 | IOS-07、IOS-09、IOS-10 |
| Windows | USB、TCP；BLE 待驗證 | USB；BLE 待驗證 | RNode USB、TCP、區網、序列；BLE 待驗證 | WIN-01 |

對講機傳輸（§8）：

| 平台 | 內建 TNC（藍牙 KISS） | 音訊數據機 | 缺口 |
|---|---|---|---|
| Android | 可（主要） | 可：USB 音效卡（Digirig）＋ USB 序列 PTT，或耳機孔＋VOX | 無 |
| iOS | 待實測：iOS App 只能用 BLE，若對講機只提供傳統藍牙序列埠（SPP）則無法連線 | 只能 VOX（USB 音效卡可用，但沒有 USB 序列 PTT） | IOS-11 |
| Windows | 可（傳統藍牙序列埠會成為 COM 埠；待實測） | 可：音效卡＋COM 埠 PTT | 無 |

背景常駐與 Meshtastic 相同（Android 前景服務；iOS 見 IOS-01）。

## 10. 安全

- 各後端的頻道金鑰、Reticulum 身分私鑰、網段密碼一律存平台金鑰庫（Android Keystore、iOS Keychain、Windows DPAPI），不寫日誌；匯出含網段密碼的設定檔需權限。
- 可讀文字副本開啟時，UI 清楚標示「誰看得到」；使用公開或可猜測金鑰（Meshtastic 預設頻道、MeshCore Public 與 hashtag）時紅色警告。
- 原生使用者送來的文字一律視為不可信：不自動上圖、不自動執行任何動作（§4.2）。
- 「無線電靜默」與「只收不發」在 UI 上有明顯狀態，避免誤以為已靜默。
- Reticulum 中繼角色會替他人轉送封包，耗電與曝光較高，切換時提示。
- 對講機的 TAK 資料預設不加密、APRS 副本一定是明文：設定頁清楚標示「誰聽得到」，送傷患回報前再確認；加密開關旁顯示法規提示語（§8.5），不鎖定。

## 11. 待決事項

1. **Reticulum 的 Rust 實作選擇**：已決定（Mao 2026-12-15 照建議）：先採 LXMF-rs／Fabric；Phase 2.3.1 以兩台 RNode 實測，不合用再換 Reticulum-rs；`nextak-rns` 保留包裝層，換實作時其他模組不改。
2. **Reticulum 授權風險的確認**：已決定（Mao 2026-12-15 照建議）：現在不請律師；正式對外發布含 Reticulum 功能的版本前，與 ROADMAP 0.9 商標檢索一起請律師確認。風險過高時移除 Reticulum 後端，不影響 Meshtastic、MeshCore。
3. **MeshCore data type 登記**：已決定（Mao 2026-12-15 照建議）：開發與內部測試用免登記的 `0xFF00`；MeshCore 功能可運作、對外發布前，以可運作版本向 MeshCore 申請正式編號（申請會公開 App 名稱與聯絡方式，屆時再問 Mao 用哪個聯絡方式）。
4. **Reticulum 團隊分送方式**：GROUP 廣播＋LXMF 逐一送的人數上限，以及是否需要 NexTAK 自己的團隊中繼服務。
5. **Sideband 位置遙測格式能否相容**（§7.7）：待實機對 Sideband、Columba 驗證。
6. **跨後端橋接**：一台裝置同時連兩種電台，在 Meshtastic、MeshCore、Reticulum 之間轉送 TAK 資料（技術上可行，因為三者都用 TAKPacketV2），列為後續研究。
7. 預設組合的 LoRa 參數與每則上限，以實測（距離、封包遺失率、空中時間）定案。
8. ~~全隊通訊設定如何保持一致~~：已決定（Mao 2026-12-15：「在建立完，任何人都可以分享 QR（不用特別分主僕）」），見 §7.8。
9. **對講機（ADR-016）**：UV-PRO 藍牙是傳統序列埠還是 BLE（決定 iOS 能否支援）；ATAK＋BTECH 外掛與 Hammer 的線上格式（實機錄製）；對講機 TAK 資料的加密方式與 AX.25 封裝；9600 bps 是否值得做；APRS 符號與 TAK 圖示對照表。
10. **RNS 1.6.2 網路戳記互通**（2026-12-14 發現）：Reticulum 1.6.2（2026-12-02）起預設強制公告、路徑請求、Link 請求帶工作量證明戳記；LXMF-rs 目前基準是 1.5.2，尚未支援。不處理時，NexTAK 看不到也連不上新版 Sideband、Columba。**已決定**（Mao 2026-12-14）：不等 LXMF-rs，NexTAK 自行實作網路戳記（ROADMAP 2.3.1a），以 AC-23 驗證功能等於或優於官方實作且可互通；同一原則適用 NexTAK 其他 Reticulum 自有程式。
