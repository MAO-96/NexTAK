# NexTAK 開發路線（ROADMAP）

每個階段須通過對應驗收項目（見 TEST-PLAN.md）才進入下一階段。Android 為主要平台；iOS、Windows 從 Phase 0 起建置，功能缺口記錄於 PLATFORM-GAPS.md（ADR-001）。

## 目前方向（2026-12-14 檢查）

各階段都依下列已確認方向規劃；方向改變時先改本表與對應 ADR，再改各階段內容。

| 方向 | 依據 | 影響的階段 |
|---|---|---|
| Android 為主，iOS、Windows 缺口逐項記錄 | ADR-001、PLATFORM-GAPS | 全部 |
| 建置或設定變更同一個 PR 更新 SETUP 與 PLATFORM-GAPS | ADR-006、AGENTS.md §2 | 全部 |
| 開源圖資（OpenFreeMap，自架 PMTiles 延後），可匯入 ATAK 地圖來源與圖資包，自選區域與畫質離線下載 | ADR-003、ADR-021 | 0.5、Phase 1 |
| GPL-3.0-or-later 開源；iOS 版以 NexTAK 自有元件取代第三方 GPL 元件；NexTAK 商標保護；收入來自官方建置、代管、客製、訓練、硬體 | ADR-014 | 0.9、0.10、0.11、Phase 2 |
| 不執行 ATAK 外掛，熱門外掛功能原生重做 | ADR-004 | Phase 5 |
| 內建 Meshtastic，掃頻道 QR 加入，與「Meshtastic＋外掛或 TAK 模組＋ATAK」互通 | ADR-013（提議） | 0.6、Phase 2 |
| Mesh 後端三選一（Meshtastic、MeshCore、Reticulum），可讀文字副本預設關閉 | ADR-015（提議） | 0.6.6、Phase 2 |
| 類比對講機傳輸（KISS TNC、音訊數據機、APRS），與 Mesh 後端可同時使用 | ADR-016（提議） | 2.4 |
| 介面可切換英文與繁體中文，預設跟隨系統；對外標準格式固定英文縮寫 | ADR-017（提議） | 0.12 起所有階段 |
| 國內外通用：頻率、功率、加密等設定不依任何國家法規鎖定，只顯示提示語，力求功能完整 | Mao 2026-12-14、COMMS.md 法規原則 | 0.6、Phase 2 |
| 室內多樓層平面圖，人員不標樓層 | ADR-011（提議） | 1.1 |
| 導航（開車、步行，離線也可），行程分享給隊友、抵達自動移除；不用付費路線 API | ADR-023、Mao 2026-12-15 | 1.3 |
| MIST／9-Line 快速填寫表，英文縮寫輸出、第 8 行在地化、時間帶時區字母 | ADR-012（提議） | 1.2 |
| 可選的官方雲端場次（掃 QR 加入、免帳號、端對端加密、場次三狀態、陣營隔離），每場次選端對端加密或 TAK 相容（ATAK 匯入 Data Package 加入）；NexTAK 可加入任何 TAK Server；不做聯邦；雲端放日本 | ADR-018（提議）、CLOUD.md | 0.4、2.5、2.6 |
| 付費方式功能完成後再決定（研究方向：只對雲端資源收費、組織者付費） | ADR-019（提議）、CLOUD.md §9 | 3.2（延後） |
| 手錶（Wear OS 優先）、網頁指揮所、手機與無人機即時影像；車機延後 | ADR-020（提議）、WATCH-WEB-VIDEO.md | 3.1、3.3、4.1、4.2、Phase 5 |
| 演練倒地與救援：自己或裁判標記倒地、隊友掃 QR 救援、全場統一時間、陣亡只有裁判能恢復、離線 Mesh 也可用；任務模式以實體目標 QR code 計分 | ADR-025、ADR-028、Mao 2026-12-17 | 1.4、1.4.1 |
| 對照 ATAK 補齊常用功能（緊急求救、遺失裝置清除、軌跡、過時淡化、座標格式、距離方位線、電子圍籬、資料包、拍照標記），每項自行審查後合併 | Mao 2026-12-17 | 1.5–1.13 |
| 範圍凍結：新提案（含 ADR-018–020）排在 Phase 0.4–0.6 在 Android 實機通過之後，不插隊 | 產品規劃（2026-12-14） | 全部 |

## Phase 0 — Feasibility（目前）

目標：只回答「哪些假設會讓專案失敗」，依風險排序。

| # | 工作 | 完成條件 | 對應 AC | 狀態 |
|---|---|---|---|---|
| 0.1 | 建立私有倉庫、目錄骨架、規格與設置文件 | 本 PR 合併 | — | Done（PR #1） |
| 0.2 | 需求調整決策 | ADR-001、ADR-003、ADR-004、ADR-006 已確認；ADR-005、ADR-009 已由 ADR-014（GPL 開源）取代 | — | Done |
| 0.3 | TAK 測試床 | 官方 TAK Server 5.x ＋ ATAK-CIV 可互連，步驟寫入 SETUP.md；OpenTAKServer 或 FreeTAKServer 為選用 | — | In Progress（改用產品負責人既有的官方 TAK Server 5.7，不另架 Docker；8089、8090 TLS 已連線，見 SETUP §5、PR #3；OpenTAKServer 未架） |
| 0.4 | Rust CoT 核心（Android） | Android 上 NexTAK 與 ATAK 經 TAK Server 雙向看到位置、標記、聊天 | AC-05 | In Progress（CoT XML 編解碼與單元測試完成；協定層已用 `cot_smoke` 經 TAK Server 5.7 與 ATAK 雙向實測通過：位置、標記新增移動刪除、群組聊天、中文私訊、stale、`__nextak` 保留，見 TAK-COMPATIBILITY §4、PR #3；2026-12-15 App 連線完成、主機測試通過：輸入伺服器資訊或匯入資料包／`.p12`／CA、TLS 雙向憑證、自動重連、地圖顯示他人位置與標記、所有聊天室與私訊、位置每 10 秒回報；待 Android 實機對 TAK Server 與 ATAK 驗收 AC-05。2026-12-17：長按地圖放標記（友軍／敵軍／中立／不明、名稱、備註）、修改、刪除，經 TAK Server 與 Mesh 分享，存在本機、連上時補送，主機測試通過（TAK-COMPATIBILITY #37）。未做：圖形的新增編輯、TAK Protocol v1 升級、8446 憑證註冊。2026-12-15：Android 背景與鎖屏持續回報（前景服務，ADR-022）、位置 CoT 帶齊使用者欄位讓 ATAK 列為聯絡人，待實機驗證） |
| 0.5 | 地圖與離線圖資（Android，ADR-021） | MapLibre 顯示 MBTiles／PMTiles；匯入 ATAK 地圖來源 XML；自選區域與縮放層級下載，含容量預估與暫停續傳；~~第一個自架 OSM 圖源~~（改用 OpenFreeMap 限量離線，自架延後）；斷網可操作 | AC-02 | Testing（2026-12-15 程式完成、主機測試通過：底圖切換、匯入 ATAK XML／點陣 MBTiles／PMTiles／ZIP 與 Data Package、OpenFreeMap 離線區域、ATAK 圖源下載成 MBTiles、容量預估、暫停續傳；待 Android 實機 AC-02。未做：向量圖資包、KMZ、GeoTIFF、GeoPackage、拖拉框選範圍。2026-12-17 加入：從網址或貼上 XML、掃 QR 匯入，匯入的來源可用 QR 分享；Android 可「分享到 NexTAK」「以 NexTAK 開啟」。另加 3D 建物：地圖右下「3D」按鈕或兩指上下拖曳傾斜，OpenFreeMap 底圖顯示 OSM 建物高度，離線區域須下載到 zoom 14 以上，AC-35） |
| 0.6 | 內建 Meshtastic（Android，ADR-013） | 見下方分項；不需 Meshtastic App 或外掛；與「Meshtastic＋外掛或 TAK 模組＋ATAK」互通；可掃 Meshtastic 頻道 QR 加入 | AC-04、AC-17 | In Progress（2026-12-15 第一版：BLE 連線、頻道 QR、V1／V2 位置與聊天；主機測試通過，待 Android 實機） |
| 0.6.1 | 協定核心 | Rust crate `nextak-mesh`：官方 `.proto` 產生型別、V2 字典壓縮、頻道網址、握手狀態機；FFI 用 NexTAK 模型；NOTICE 與 SETUP §7 更新 | — | Testing（2026-12-15，TAKPacket-SDK 測試資料解碼一致） |
| 0.6.2 | 電台連線 | Android BLE、USB 序列、TCP；前景服務；斷線重連 | AC-04 | In Progress（BLE、斷線重連、前景服務（ADR-022）完成，待實機；USB、TCP 未做） |
| 0.6.3 | 頻道與節點 | 掃 QR、讀圖、貼上 Meshtastic 頻道網址加入（取代或加入）；產生 QR；節點清單；以 Meshtastic App 產生的網址實測（TAK-COMPATIBILITY #20） | AC-04 | Testing（功能完成，待實測） |
| 0.6.4 | TAK V1／V2 互通（A 階段） | 用官方 SDK 收發 V1、V2；與 ATAK＋Meshtastic App 2.8 及舊外掛實測位置、聊天、標記（#21–#23）；錄下實機封包（去識別化）作為 B 階段比對基準 | AC-17 | In Progress（位置、GeoChat 收發完成；標記收發完成（2026-12-17，V2）；待實測） |
| 0.6.5 | 電台設定 | 區域、頻道、名稱、角色、TAK 模組隊伍顏色與職務、廣播間隔 | AC-04 | Done（主機測試通過，2026-12-17；區域、頻道、名稱、TAK 模組隊伍顏色與職務、電台角色（CLIENT／CLIENT_MUTE／TAK／TAK_TRACKER）、位置廣播間隔；Android 實機未驗證，AC-04） |
| 0.6.6 | Meshtastic 可讀文字副本（ADR-015） | Meshtastic 設定頁逐項開關（聊天、標記、傷患回報、緊急求救），預設關閉；接收原生使用者文字顯示在「Mesh 使用者」；NexTAK 之間去重；與只裝 Meshtastic App 的手機實測（TAK-COMPATIBILITY #25） | AC-18 | Backlog（設計完成：COMMS.md §4） |
| 0.7 | 三平台建置 | Android 完整運作；iOS、Windows 可建置啟動，缺口寫入 PLATFORM-GAPS.md | AC-01 | In Progress（三平台專案與 CI 已建立，待 CI 與實機驗證） |
| 0.8 | iOS 背景行為量測 | AccessorySetupKit 配對；鎖屏、強制關閉、重開機三情境結果寫入 PLATFORM-GAPS.md；提出 multicast entitlement 申請 | — | Backlog |
| 0.9 | 商標與授權檢索 | NexTAK 商標（開源後的主要保護，ADR-014 §7）、網域、相依套件授權、預設圖源授權結果記錄；Reticulum 獨立實作與 Reticulum License 的律師意見（COMMS.md §7.2） | — | Backlog |
| 0.10 | 開源授權落地（ADR-014） | `LICENSE` 換成 GPLv3、`NOTICE.md`、AGENTS.md §4 改寫；Mao 確認 App Store 例外條文與 CLA；向 Meshtastic LLC 申請暫不進行（Mao 2026-12-14，字典改採首次使用時下載，見 ADR-013） | — | In Progress（授權檔與文件完成；App Store 例外、CLA 待辦） |
| 0.11 | iOS 自有元件（ADR-014 §2A） | 含第三方 GPL 元件的 Mesh、TAK 功能，在 Android 實機驗證後逐項做成 NexTAK 自有元件供 iOS 使用，以 Android 輸出與公開測試資料做一致性與互通回歸測試；SETUP §7.1 同步更新 | AC-04、AC-05 | Backlog（隨各功能驗證後進行，可延續到 Phase 1、2） |
| 0.12 | 介面語言：英文與繁體中文（ADR-017） | 建立 `flutter_localizations`＋ARB 架構與語言設定（跟隨系統／English／繁體中文，即時切換）；原型寫死字串（`home_page.dart`、`nextak_map.dart`）移入 ARB；`CotError` 改為錯誤碼＋英文開發者訊息；CI 檢查 ARB 鍵一致；Android `locales_config`、iOS `CFBundleLocalizations`；SETUP 同步。之後每項功能新增字串都必須同時有中英兩版 | AC-22 | Testing（2026-12-17 程式完成、主機測試通過：設定頁「跟隨系統／English／繁體中文」即時切換並存檔，導航語音與背景通知跟著切換；`CotError` 改為錯誤碼＋英文開發者訊息；ARB 鍵與參數一致檢查併入 `flutter test`；Android `locales_config`、iOS `CFBundleLocalizations`。待 Android 實機 AC-22；傷患回報、法規提示語等尚未實作的功能，字串隨功能加入） |
| 0.13 | 主畫面版面與操作邏輯（ADR-026） | 整面地圖、上方狀態列（呼號、隊伍色、連線狀態）、底部操作列（連線、聊天、標記、導航、更多）、右下圖層與定位、設定集中分組、CoT 測試移到開發者工具、本機定位、深色戰術主題、觸控區至少 56 dp | AC-32 | Testing（2026-12-17 程式完成、主機測試通過；待 Android 實機。未做：橫向／平板版面） |

移出 Phase 0：外掛相容研究、影音、AAR 影片匯出。

## Phase 1 — Foundation

App 骨架（三平台）、共用資料模型（事件溯源）、本機資料庫、基礎地圖、地圖工具（標記、繪圖、測量）、離線圖資管理、使用者與團隊、室內模式、傷患回報。對應 AC-02、AC-03、AC-15、AC-16。

| # | 工作 | 完成條件 | 對應 AC | 狀態 |
|---|---|---|---|---|
| 1.1 | 室內模式與多樓層平面圖（ADR-011） | 見下方分項；Android 通過 AC-15 | AC-15 | Backlog（設計完成：PRD §3.11、ARCHITECTURE §4.5） |
| 1.1.1 | 室內資料模型 | Building、Level、FloorPlan、IndoorRef 進 Rust 核心並事件溯源，單元測試 | AC-03 | Backlog |
| 1.1.2 | 進入建築與樓層切換 | 2.5D 建物、zoom ≥ 17 點選進入、樓層選單、退出；其他樓層物件淡化與徽章 | AC-15 | Backlog |
| 1.1.3 | 點陣平面圖匯入與對齊 | PNG、JPG、PDF 匯入；兩點與三點對齊；透明度 | AC-15 | Backlog |
| 1.1.4 | 向量平面圖 | GeoJSON 與 IMDF 匯入；App 內畫房間、門、樓梯 | AC-15 | Backlog |
| 1.1.5 | 樓層互通 | `__nextak` 樓層 detail 編解碼與測試；兩台 NexTAK 互相看到標記的樓層；ATAK 端行為記錄（TAK-COMPATIBILITY #16） | AC-05、AC-15 | Backlog（依賴 Phase 0.4 TAK 連線與 #15 實測） |
| 1.1.6 | 離線與分享 | 斷網可用；Data Package 匯出匯入；KMZ 疊圖匯出 | AC-02、AC-15 | Backlog |
| 1.2 | 傷患回報：MIST 與 9-Line 快速填寫表（ADR-012） | 見下方分項；Android 通過 AC-16 | AC-16 | Testing（2026-12-17 1.2.1–1.2.3 程式完成、主機測試通過；1.2.4、1.2.5 部分待做） |
| 1.2.1 | 模型與文字格式 | Casualty、EvacRequest 進核心並事件溯源；縮寫字典；多行與精簡文字的產生與解析，以 CASUALTY-REPORT.md §4 範例做單元測試；精簡格式 ≤ 200 位元組 | AC-16 | Testing（2026-12-17：`nextak-model::casualty`，§4 範例逐字對照；本機存檔用標準文字，未做事件溯源（隨 ADR-007 一起）） |
| 1.2.2 | 填寫 UI | 人形圖點選、圖示選擇、止血帶自動計時、9-Line 自動帶入、先送 1–5 行 | AC-16 | Testing（2026-12-17：部位以按鈕選擇（正面、背面、左右），人形圖待做；其餘完成） |
| 1.2.3 | TAK 文字路徑 | 以 GeoChat 送出並在 ATAK 正確顯示；ATAK 回傳文字可被解析 | AC-05、AC-16 | Testing（2026-12-17：TAK Server 送多行、Mesh 送精簡格式（經 Mesh 聊天），收到的 MIST、9-Line、撤回自動解析；待 ATAK 實機） |
| 1.2.4 | ATAK MEDEVAC CoT | 錄製 ATAK MEDEVAC 封包（去識別化放 `tests/fixtures/`）；雙向映射與回歸測試；TAK-COMPATIBILITY #17、#18 實測 | AC-05、AC-16 | Backlog |
| 1.2.5 | 接收與追蹤 | 地圖醫療圖示、傷患清單、送達確認、更新與撤回、演習中建立者記錄所屬 Exercise（不影響輸出文字） | AC-16 | 部分（2026-12-17：收到的回報清單、更新（`UPD` 送完整內容，收件端以同一序號或請求時間取代）、撤回完成；地圖醫療圖示、送達確認、Exercise 記錄待做） |
| 1.3 | 導航與分享行程（ADR-023） | 開車與步行逐步導航、語音；離線路網（自選範圍下載）與線上路線；路線分享給隊友（TAK Server、Mesh），ATAK 看得到路線與 ETA；抵達自動從隊友地圖移除 | AC-29 | Testing（2026-12-15 程式完成、主機測試通過，Mao 同意提前實作；待 Android 實機與 ATAK 實測。未做：地址搜尋、轉彎限制、途經點） |
| 1.4 | 演練「倒地與救援」（ADR-025） | 裁判建立演練（救援時間、陣亡時間全場統一）、掃 QR 加入；自己或裁判標記倒地，倒地畫面顯示救援 QR code，隊友掃描後恢復；陣亡只有裁判能恢復；裁判判定簽章；經 TAK Server 與 Mesh 傳送 | AC-31 | Testing（2026-12-17 程式完成、主機測試通過，Mao 提出後依其指示排入；待 Android 實機。未做：與完整演習管理、AAR 整合） |
| 1.4.1 | 演練任務模式（ADR-028） | 裁判建立目標（名稱、分數）產生簽章 QR code 印出；開始任務設定時限、可提前結束；隊員掃描取得、最先取得者得分、倒地與逾時不能取得；得分經 TAK Server 與 Mesh 同步 | AC-34 | Testing（2026-12-17 程式完成、主機測試通過，Mao 提出；待 Android 實機。未做：隊伍得分、App 內直接列印） |
| 1.5 | 緊急求救（ADR-027） | 長按發出 911、接觸敵情、全員集合；每 30 秒以目前位置重送，取消後補送；收到時地圖紅點、橫幅、震動；與 ATAK 警報 CoT 雙向相容；經 TAK Server 與 Mesh 傳送 | AC-33 | Testing（2026-12-17 程式完成、主機測試通過；待 Android 實機與 ATAK 實測。未做：背景系統通知、警報音） |
| 1.6 | 遺失裝置清除資料 | 設定中一鍵清除（憑證、密碼、標記、聊天、地圖可選），確認兩次；可選「長按電源鍵／隱藏手勢」快速清除 | AC-36 | Testing（2026-12-17 程式完成、主機測試通過：設定頁清除、可保留地圖、確認兩次（第二次長按）、清除後結束 App；待 Android 實機。未做：快速清除手勢、遠端清除） |
| 1.7 | 移動軌跡（breadcrumb） | 自己與隊友的移動軌跡畫在地圖，可設定保留時間與取樣距離；軌跡匯出 GPX／KML | AC-39 | Testing（2026-12-17 程式完成、主機測試通過：自己與隊友軌跡（10 公尺取樣）、顯示開關、保留 30 分鐘到 24 小時、自己的軌跡重開仍在、匯出 GPX、清除；待 Android 實機。未做：KML 匯出、取樣距離設定、沒有連線時 App 在背景不記錄） |
| 1.8 | 過時單位淡化 | 依 CoT stale 時間逐步淡化、顯示「x 分鐘前」，超過寬限移除；設定可調 | AC-05、AC-37 | Testing（2026-12-17 程式完成、主機測試通過：2 分鐘未更新淡化、過期更淡、點選顯示「x 分鐘前更新／已過期」，過期後保留時間可設 30 秒、5 分鐘（預設）、15 分鐘、1 小時；待 Android 實機） |
| 1.9 | 座標格式與前往座標 | 經緯度（度、度分、度分秒）、MGRS、UTM、TWD97（TM2）顯示與輸入；「前往座標」移動地圖或放標記 | AC-38 | Testing（2026-12-17 程式完成、主機測試通過：準星座標、格式設定、複製、前往座標自動判斷格式、點選隊友顯示座標；待 Android 實機。未做：兩極 UPS、TWD97 澎湖金馬分帶（119°）、與 ATAK 座標顯示交叉比對） |
| 1.10 | 距離方位線與追蹤線 | 長按兩點量測距離、方位、ETA；跟隨移動單位的追蹤線（bloodhound）與到達提醒 | AC-40 | Testing（2026-12-17 程式完成、主機測試通過：長按「從這裡量測距離方位」到準星的線與距離、真方位、步行時間，可固定與移除；點隊友「追蹤」畫自己到隊友的線、50 公尺內震動提醒一次；待 Android 實機。未做：磁方位、經 TAK 分享距離方位線、追蹤標記與兩個隊友之間） |
| 1.11 | 電子圍籬與警報 | 畫多邊形或圓形區域，設定進入／離開／停留警報，觸發時送 `b-a-g` 給隊友 | AC-41 | Testing（2026-12-17 程式完成、主機測試通過：長按建立圓形圍籬（50 公尺到 2 公里）或用準星畫多邊形；進入、離開或兩者提醒；監看自己或自己與隊友；自己觸發時可送一次 `b-a-g` 給隊友；清單可停用、編輯、刪除；待 Android 實機與 ATAK。未做：停留時間警報、經 TAK 分享圍籬形狀、App 在背景時的系統通知） |
| 1.12 | Data Package 建立與傳送 | 選標記、路線、圖資打包成 ATAK 相容 Data Package，經 TAK Server 或檔案分享；匯入他人資料包 | AC-42 | Testing（2026-12-17 程式完成、主機測試通過：「更多」→「資料包」勾選標記、命名後匯出 ATAK 相容 ZIP（`MANIFEST/manifest.xml` 與每個標記一個 `.cot`），用系統儲存對話框存檔或交給其他 App；匯入 ZIP／`.dpk` 中的點標記（`a-*`、`b-m-p-*`），確認後加入地圖、只存本機不自動轉送，同一標記以較新的為準；待 Android 實機與 ATAK。未做：路線、圖資打包（繪圖圖形已可打包，見 1.14）；經 TAK Server 上傳與 Mission 套件；分享到 NexTAK 的 ZIP 仍視為圖資包） |
| 1.13 | 拍照建立標記 | 拍照或選照片，用照片 GPS 或目前位置放標記並附縮圖，經 TAK Server 傳送附件 | AC-43 | Testing（2026-12-17 程式完成、主機測試通過：「更多」→「拍照標記」拍照或選相簿，位置依序用照片 EXIF 拍攝位置、自己的定位、地圖準星；點標記看縮圖與全螢幕照片，可加入、更換、移除照片；照片隨資料包匯出（ATAK 相容附件，manifest 以 uid 指向標記）與匯入；待 Android 實機與 ATAK。限制：Android 10 以上從相簿選的照片會被系統移除拍攝位置（系統照片挑選器），多半改用目前位置，拍照則依相機 App 是否記錄位置；資料包只打包 JPEG、PNG 照片。未做：經 TAK Server 傳送附件（標記照常分享，照片只在本機與資料包）、HEIC 拍攝位置、Mesh 傳照片（頻寬不足，不做）） |
| 1.14 | 繪圖與圖形分享 | 在地圖上畫線、多邊形、矩形、圓形，可設顏色、半透明填色、名稱與備註；經 TAK Server 與 Mesh 分享，ATAK 畫的圖形也顯示在 NexTAK | AC-44 | Testing（2026-12-17 程式完成、主機測試通過：長按地圖「從這裡畫圖」選種類，線與多邊形用準星逐點加入，矩形與圓形用準星拉出對角或半徑；「更多」→「繪圖」列出自己與隊友的圖形，可編輯、刪除、隱藏隊友圖形；點地圖上的線看名稱並刪除；TAK Server 用 `u-d-f`、`u-d-r`、`u-d-c-c`，Mesh 用 TAK 封包 V2 `DrawnShape`（最多 32 個頂點，超過時平均抽點）；重新連線補送；待 Android 實機與 ATAK。2026-12-17 補上：地圖上半透明填色、資料包匯出匯入圖形（匯入的只存本機、不自動分享）。未做：拖曳修改頂點、手繪、範圍環與靶心） |
| 1.15 | 範圍環與靶心 | 以地圖上一點或自己為中心畫同心距離圈（圈數、間隔可設），可加每 45° 方位線（靶心）；跟隨自己時隨定位移動 | AC-45 | Testing（2026-12-17 程式完成、主機測試通過：長按「從這裡畫範圍環」設定 1–10 圈、間隔 50 公尺到 5 公里、方位線、以我為中心；點圈看間隔與最外圈距離並移除，長按選單可移除全部；存在本機 `shapes/range_rings.json`；待 Android 實機。未做：圈上距離標籤、以隊友或標記為中心跟隨、經 TAK 分享（ATAK 範圍環格式待實機錄製）） |
| 1.16 | 敵我框形標記 | 地圖上的原子標記（自己建立或收到的 `a-*`）依 MIL-STD-2525 慣例畫框形：友軍藍長方形、敵軍紅菱形、中立綠方形、不明黃四葉形，名稱畫在框下方；隊友仍為隊伍色圓點；換底圖後自動重畫所有單位、路線與圖形 | AC-46 | Testing（2026-12-17 程式完成、主機測試通過；名稱用系統字型畫進圖示，不依賴底圖字型，匯入的點陣底圖也有名稱；待 Android 實機。未做：空中／海面等維度的框形、功能符號（兵種圖示）、框形大小設定） |
| 1.17 | 背景系統通知 | App 在背景或鎖屏時，隊友緊急求救、電子圍籬進出、聊天訊息發成系統通知（分三個頻道可個別關閉）；同一隊友／對話合併為一則，警報取消時收回 | AC-47 | Testing（2026-12-17 程式完成、主機測試通過；待 Android 實機。未做：通知上的快速回覆、點通知直接開到該對話或地圖位置；iOS、Windows 不發（IOS-18、WIN-20）） |
| 1.18 | 路線規劃 | 長按地圖逐點規劃路線（命名、步行／開車），存在本機；可分享給隊友（與導航相同的 `b-m-r`，Mesh 依點數上限簡化）、導航到終點、編輯、刪除（分享過的同時撤回，離線時刪除的在連上後補送）；分享匯入的別人路線時另存為自己的新路線；可打包進資料包，匯入資料包時收下 ATAK 的路線 | AC-48 | Testing（2026-12-17 程式完成、主機測試通過；待 Android 實機與 ATAK 互通。未做：沿路線逐點導航（目前導航到終點）、檢查點命名、從隊友分享的路線另存為自己的規劃） |
| 1.19 | 夜間紅光模式 | 「更多」或「設定 → 地圖」一鍵切換：App 畫面轉為暗紅色並調暗（含地圖），夜間不刺眼、不破壞暗適應、比較不容易暴露位置 | AC-49 | Testing（2026-12-17 程式完成、主機測試通過；設定存於 `ui/display.json`；地圖為原生畫面，另蓋一層暗紅；紅色警報在紅光下仍比一般文字亮，隊伍色等色相差異只剩亮度差；系統鍵盤與系統對話框不受影響；待 Android 實機確認地圖亮度。未做：依日落時間自動切換、調整亮度、紅色地圖樣式） |
| 1.20 | 點名與狀態回報 | 「更多 → 點名」發起點名，經「所有聊天室」送出可讀文字（`ROLL CALL [rc:id] …`）；隊友一鍵回覆 OK／需要支援／受傷，收到點名時跳出提示可直接回 OK；ATAK 使用者看得到並可手打「OK」（30 分鐘內算數）；點名頁列出名單與每人狀態 | AC-50 | Testing（2026-12-17 程式完成、主機測試通過；純聊天文字，TAK Server 與 Mesh 皆可；待實機。未做：指定小隊點名、逾時提醒、狀態顯示在地圖單位上） |
| 1.21 | 行動後檢討回放 | 「更多 → 行動後檢討」開始／停止記錄：記錄自己與隊友位置（每人至少 5 秒一筆）、所有聊天室訊息、隊友緊急警報開始與取消，存為 `aar/<id>.jsonl`；重播頁在地圖上依時間顯示每人位置、近 10 分鐘軌跡與進行中的求救，時間軸可拖曳、1x／10x／60x／300x 播放，點事件跳到該時間 | AC-51 | Testing（2026-12-17 程式完成、主機測試通過；只存在本機；待實機。未做：記錄標記與圖形變化、匯出分享記錄、多台手機記錄合併） |
| 1.22 | 路線檢查點自動回報 | 規劃路線選「跟隨並回報檢查點」：路線點相隔至少 100 公尺者為檢查點（最多 50 個，終點必定是），連續兩個定位都在 30 公尺內才算到達，在所有聊天室送出「<路線>: CP<n> reached」（終點為「END reached」）並震動提示；可跳過一個檢查點，起點不能直接跳到終點（繞圈路線）；沒連線時排隊、連上補送；到終點自動停止 | AC-52 | Testing（2026-12-17 程式完成、主機測試通過；待實機。未做：檢查點命名、預定時間與延誤提示、地圖標示下一個檢查點） |
| 1.23 | 私訊送達／已讀回條 | 收到別人私訊時自動回「已送達」，開著該對話且 App 在前景時回「已讀」；自己送出的私訊在泡泡旁顯示 ✓（已送達）或 ✓✓（已讀）。TAK Server 用 GeoChat 回條（`b-t-f-d`／`b-t-f-r`，`__chatreceipt`，可與 ATAK 互通）；Meshtastic 為省頻寬只回已讀（V2 GeoChat `receipt_type`），一般 Meshtastic 文字不回；公開聊天室不回條 | AC-53 | Testing（2026-12-17 程式完成、主機測試通過；待實機與 ATAK 互通測試。未做：公開聊天室的已讀名單、回條存檔） |
| 1.24 | 地形通視分析 | 長按地圖「通視分析：從我到這裡」：依地形高程（約 30 公尺解析度）判斷從自己位置看不看得到該點，可設雙方離地高度，計入地球曲率與大氣折射；顯示被遮蔽的距離、視線最低餘裕與地形剖面圖；高程圖磚下載前先詢問（會讓圖源伺服器知道該區域）並快取，下載過的區域可離線分析，清除本機資料時一定刪除；最遠 50 公里 | AC-54 | Testing（2026-12-17 程式完成、主機測試通過；待實機。未做：任意兩點（不從自己出發）、地圖上畫視線、離線地圖下載時一併下載高程） |
| 1.25 | 可視範圍 | 長按地圖「可視範圍：從這裡」：選半徑（500 公尺到 10 公里）與觀測點、目標離地高度，用同一份高程資料算出半徑內哪裡看得到，在地圖上以半透明綠（看得到）與紅（看不到）疊圖，並顯示看得到的比例；可從任何一點（例如已知敵哨或自己的標記）計算，換底圖後疊圖仍在；面板按「清除」移除 | AC-55 | Testing（2026-12-17 程式完成、主機測試通過；待實機。只在本機，不分享給隊友） |
| 1.26 | 路線暴露檢查 | 長按觀察點（例如已知敵哨）選「從這裡檢查路線暴露」，再選一條規劃路線：沿路線約每 30 公尺檢查一次通視（雙方離地 2 公尺，計入地球曲率），把會被看到的路段以粗紅線標在地圖上，面板顯示被看到的長度與比例；只在本機 | AC-56 | Testing（2026-12-17 程式完成、主機測試通過；待實機。未做：可調高度、自動找隱蔽路線） |
| 1.27 | 無人機正射圖匯入與分享 | 無人機拍攝後在電腦上處理（例如 OpenDroneMap／WebODM）產生的 GeoTIFF 正射圖，以 GDAL 轉成 MBTiles 後分享或傳到手機匯入成離線底圖（流程見 SETUP §6.2）；「底圖」清單中自己匯入的 MBTiles／PMTiles 可按「匯出地圖檔」存出（從圖源離線下載的區域不提供匯出，因轉散布須符合圖源條款），再用任何方式傳給隊友，隊友以「分享到 NexTAK」或匯入檔案載入 | AC-57 | Testing（2026-12-17 程式完成、主機測試通過；待實機。iOS／Windows 超過 64 MB 不能匯出，見 IOS-19、WIN-21；App 內不直接讀 GeoTIFF） |
| 1.31 | 導航方向箭頭 | 導航中按指南針圖示開關，螢幕右上角出現指向下一個轉彎（沒有時指向目的地）的箭頭與距離，依手機朝向轉動，步行時抬頭看方位用；設定會記住（Mao 2026-12-17） | AC-60 | Testing（2026-12-17 程式完成、主機測試通過；待實機。iOS／Windows 沒有指南針資料，以北方為上，見 IOS-20、WIN-22） |
| 1.30 | 無人機高程（DSM）用於地形分析 | 匯入無人機產生的 DSM，作為通視、可視範圍與路線暴露的高解析度高程來源（優先於 z12 公開高程） | — | Planned |
| 1.28 | 量測工具擴充 | 畫圖形時面板即時顯示長度、面積與周長，圖形資訊也顯示（不想存就按取消，只當量測用）；長按地圖「這裡的海拔」顯示該點海拔與和自己的高差；點固定在地圖上的量測線可開「高程剖面與高差」；高程用 1.24 的公開高程快取，只在本機 | AC-58 | Testing（2026-12-17 程式完成、主機測試通過；待實機） |
| 1.29 | 直升機著陸區坡度檢查 | 長按地圖「直升機降落區檢查」，選直徑 50／100／200 公尺，用高程資料格點（約 30 公尺解析度，不內插）計算圓內最大與平均坡度、高低落差：7° 以內適合、7–15° 注意、超過 15° 不適合；可直接標記成友軍「HLZ」標記分享（備註固定英文），搭配 9-Line 傷患後送使用；看不到樹木、電線與障礙物，提示須實地確認 | AC-59 | Testing（2026-12-17 程式完成、主機測試通過；待實機） |

室內模式依賴 Phase 0.5 的自架 PMTiles（建物輪廓與高度）；在那之前可先用使用者自行描繪的建築外框開發。

Meshtastic 精簡文字路徑隨 Phase 2 Meshtastic 整合完成（TAK-COMPATIBILITY #19）；9-Line 經 Mesh 給 ATAK 見 #24。

## Phase 2 — Connectivity

Meshtastic 完整整合（B 階段：Rust `nextak-mesh` 自有實作，與 A 階段及 SDK 測試資料位元組一致後取代 A；iOS BLE 與 Windows USB／BLE Adapter、Persistent Mesh Mode、私有埠 256 的 NexTAK 擴充、傷患回報精簡文字與 V2 CASEVAC、NexTAK 作為 ATAK 的本機 Mesh 橋接評估）、P2P、公共連線服務（雲端場次，ADR-018）、TAK Server 完整整合（憑證註冊、Mission API）、資料同步、訊息佇列、Smart Backup 備援切換、MeshCore 與 Reticulum 後端（ADR-015，Mesh 後端三選一）、類比對講機傳輸（ADR-016）。對應 AC-04、AC-05、AC-13、AC-18、AC-19、AC-20、AC-21、AC-23、AC-24、AC-25。

| # | 工作 | 完成條件 | 對應 AC | 狀態 |
|---|---|---|---|---|
| 2.1 | 傳輸管理與智慧備援（ADR-015） | `nextak-transport`：通訊模式、單一路徑選擇、佇列優先等級、去重、頻寬與電量預算；Mesh 後端三選一切換不遺失佇列 | AC-13、AC-20 | Backlog（設計完成：COMMS.md §3） |
| 2.2 | MeshCore 後端（ADR-015） | `nextak-meshcore`：BLE 與 USB Companion 連線、頻道與 `meshcore://` QR、聯絡人與私訊、頻道資料封包（data type `0xFF00`）承載 TAKPacketV2、可讀文字副本；與 MeshCore App 實測（#26）；對外發布前以可運作版本申請正式 data type（Mao 2026-12-15） | AC-18 | Backlog（設計完成：COMMS.md §6） |
| 2.3 | Reticulum 後端（ADR-015） | 見下方分項 | AC-18、AC-19 | Backlog（設計完成：COMMS.md §7） |
| 2.3.1 | Rust 實作選型 | 先採 LXMF-rs／Fabric（Mao 2026-12-15），在 Android 實測，不合用再換 Reticulum-rs：RNode USB／BLE、區網、TCP；與 Sideband、Columba、Python rnsd 互通；**第一個測項是 RNS 1.6.2 網路戳記互通**（COMMS §11 第 10 點）；結果記入 SETUP §7 並選定 | — | Backlog |
| 2.3.1a | 自有網路戳記實作 | 依 Mao 決定（2026-12-14），不等 LXMF-rs；以「功能等於或優於官方實作、可互通」為驗收：在 `nextak-rns` 以 NexTAK 自己的設計實作 RNS 1.6 網路戳記：(1) 成本定點數與目標值換算（自行推導查表，以官方公布的檢查碼驗證）；(2) 戳記產生與驗證（多執行緒、可取消、背景執行、進度回報，手機省電排程）；(3) 公告尾端 18 位元組、路徑請求、Link 請求臨時金鑰；(4) 目的地戳記持久化（每個目的地只算一次）。接入 LXMF-rs 的方式依序：LXMF-rs 提供的掛點 → 向 LXMF-rs 貢獻掛點 → 在 `nextak-rns` 維護最小修補（記入 SETUP §7.1） | AC-23 | Ready |
| 2.3.2 | 介面清單與排序 | 四類介面（LoRa、區網、遠端 TCP、序列／KISS）、偵測可用裝置、主要／備援／只收不發、無線電靜默、匯入匯出 Reticulum 設定檔；Windows 同時接多台 RNode | AC-19 | Backlog |
| 2.3.3 | LoRa 設定 | 全部欄位直接顯示（頻率、SF、CR、BW、功率）、預設組合輔助按鈕、空中時間試算（以 Semtech 公式單元測試）、地區參考值與法規提示語（不鎖定）、參數指紋 | AC-19 | Backlog |
| 2.3.4 | LXMF 與 TAK 資料 | 身分與 QR、LXMF 自訂欄位承載 TAKPacketV2、每則上限分級與大型資料、可讀文字副本、團隊分送方式實測定案（#27） | AC-18、AC-19 | Backlog |
| 2.3.5 | 角色與分享 | 角色選單對應中繼與介面模式（手機預設終端、電腦預設中繼或閘道）、網段名稱與密碼、診斷頁；通訊設定 QR（任何成員可產生與分享，掃描顯示差異後套用，COMMS.md §7.8） | AC-19 | Backlog |
| 2.4 | 類比對講機傳輸（ADR-016） | `nextak-radio`：藍牙 KISS TNC（BTECH UV-PRO）、1200 bps AFSK 軟體數據機＋VOX／序列埠 PTT（Digirig）、APRS 位置／訊息／物件雙向、TAK 資料與加密開關、法規提示語（不設限）；以 Dire Wolf 測試音檔驗證解碼率；與 APRSdroid 互通（#30）；BTECH 外掛、Hammer 互通研究（#28、#29） | AC-21 | Backlog（設計完成：COMMS.md §8） |
| 2.5 | 雲端場次伺服器（ADR-018） | NexTAK Server 場次中繼模式（WebSocket over TLS、密文佇列、附件、人數與狀態管理）；用戶端 `nextak-cloud` 傳輸；建立場次、QR／連結加入（金鑰在 `#` 片段）、場次三狀態、小隊與陣營（每陣營一把金鑰）、要求分享位置、只有管理員可發言頻道；移除成員輪替金鑰；與 Mesh 智慧備援並用；自架 `docker compose`；SETUP 同步 | AC-24 | Backlog（設計完成：CLOUD.md；Phase 0.4–0.6 通過後開工） |
| 2.6 | TAK 相容場次（ADR-018） | NexTAK Server 提供 TAK 相容端點（8089、8446、必要的 Mission API）；場次頁產生給 ATAK 的 Data Package；ATAK、iTAK、WinTAK 匯入後與 NexTAK 同場；每場次切換「NexTAK 加密／TAK 相容」並提示成員；TAK-COMPATIBILITY #31 實測 | AC-25 | Backlog |

## Phase 3 — Collaboration

完整團隊權限、組織與頻道、任務管理、Exercise、ENDEX、AAR 回放。對應 AC-06 至 AC-10、AC-14、AC-26、AC-27。

| # | 工作 | 完成條件 | 對應 AC | 狀態 |
|---|---|---|---|---|
| 3.1 | 網頁指揮所（ADR-020） | Phase 3 開工前以原型決定 Flutter Web＋Rust WASM 或 TypeScript＋MapLibre GL JS；加入雲端場次並在瀏覽器解密；大地圖、指揮操作、任務、唯讀大螢幕模式；由 NexTAK Server 提供 | AC-27 | Backlog（設計完成：WATCH-WEB-VIDEO.md §3） |
| 3.2 | 訂閱與計費（ADR-019） | 方案與額度只存在伺服器；付款管道依當時商店規則；隱私權政策與使用條款經律師審閱 | — | Backlog（Mao 2026-12-14：功能都做好後再決定付費方式） |
| 3.3 | Wear OS 手錶（ADR-020） | 隊友雷達與清單、導航到標記、緊急求救、快速訊息、震動提醒、夜間紅光、手錶獨立 GPS；SETUP 同步 | AC-26 | Backlog（設計完成：WATCH-WEB-VIDEO.md §2） |

## Phase 4 — Media & Analysis

MP4 匯出、LINE 分享、Google Drive、影音整合、3D 地圖、AAR 統計。對應 AC-11、AC-12、AC-26、AC-28。

| # | 工作 | 完成條件 | 對應 AC | 狀態 |
|---|---|---|---|---|
| 4.1 | 即時影像（ADR-020） | 手機相機 WebRTC 直播釘在地圖；App 內建 RTMP 接收端，DJI Fly／Pilot 區網推流不需網路，位置用飛手手機或手動釘選；遙控器 HDMI 擷取；雲端與自架中繼（MediaMTX 候選）；IP 攝影機（RTSP）釘在地圖；TAK ICU、OpenTAK ICU 推播接收與影像清單解析（#33）；RTSP／SRT／HLS 來源；網頁影像牆；送出 TAK 影音 CoT 讓 ATAK 播放（#12、#32） | AC-28 | Backlog（設計完成：WATCH-WEB-VIDEO.md §4） |
| 4.2 | Apple Watch 與 Garmin（ADR-020） | 同 3.3 功能，Garmin 為精簡版；Connect IQ SDK 授權查核通過 | AC-26 | Backlog |

## Phase 5 — Ecosystem Expansion

擴大 TAK 功能覆蓋、熱門外掛功能原生重做（ADR-004）、NexTAK SDK、跨 Mesh 後端橋接與多路徑傳輸研究（COMMS.md §11）、進階通訊管理、企業與組織管理（不做 TAK Server 聯邦，Mao 2026-12-14）；MLS 群組金鑰、端對端加密影像、LTE 手錶獨立加入場次、Android Auto 與 CarPlay 車機（ADR-020）。

## 風險登錄

| 風險 | 等級 | 對策 |
|---|---|---|
| GPL 與 Apple App Store 條款衝突 | 高 | iOS 版用自有元件（ADR-014 §2A，ROADMAP 0.11）；自有程式碼加 §7 例外；Meshtastic V2 字典暫不向 Meshtastic LLC 申請，App Store 版首次使用時下載（ADR-013）；ATAK-CIV 移植程式碼不進 iOS（ADR-014 §3、IOS-08） |
| 開源後他人分支或其他產品直接使用 | 中 | 商標註冊與衍生版本不得用 NexTAK 名稱；以服務、客製、硬體搭售、官方建置收費（ADR-014 §7） |
| 第三方授權不相容（如 GPL-2.0-only） | 中 | AGENTS.md §4 與 SETUP.md §7 授權規則；相依套件定期掃描 |
| 對外發布未附對應原始碼與授權頁 | 中 | SETUP.md §7.2 發布檢查表 |
| 原始 ATAK 外掛直接執行 | 已處理 | 移出目標，原生重做（ADR-004） |
| Google 地圖條款與離線衝突 | 已處理 | 改用開源圖資（ADR-003） |
| iOS 背景 Mesh | 高 | AccessorySetupKit；Phase 0 量測 |
| Meshtastic V2 壓縮字典（GPL，屬互通標準，無法自行替換）與 iOS App Store | 中高 | 暫不申請例外（Mao 2026-12-14）；App Store 版首次使用時下載字典，沒有字典時送未壓縮 `0xFF`（MESHTASTIC.md §3.2） |
| Meshtastic 協定變動（V2 字典、欄位） | 中 | 依韌體版本選 V1／V2；自錄封包回歸測試；追蹤 Meshtastic 版本 |
| Reticulum 授權（Reticulum License 與 GPL 不相容、「傷害人類」條款） | 高 | 不打包官方 Python 實作與 Sideband；只用獨立 Rust 實作（AGENTS.md §4）；ROADMAP 0.9 請律師確認（COMMS.md §7.2） |
| 使用者在當地違規使用無線電（執照、加密、頻率、功率） | 中 | 依 Mao 原則不設限，只在相關設定旁顯示提示語並說明使用者自負遵守當地法規的責任（COMMS.md §8.5）；使用條款載明 |
| Reticulum 獨立 Rust 實作成熟度 | 中高 | 2.3.1 先做選型實測；保留換實作的介面層（`nextak-rns` 包裝） |
| 三種 Mesh 後端維護成本 | 中 | 共用 TAKPacketV2 編碼與同一組後端介面；Meshtastic 先行，MeshCore、Reticulum 放 Phase 2 |
| iOS 多播 entitlement | 中高 | Phase 0 申請 |
| 三平台地圖一致性 | 高 | 三平台統一 MapLibre |
| 室內樓層無法傳到原版 ATAK | 中 | 自訂 detail＋remarks 文字＋KMZ 疊圖；限制寫入 TAK-COMPATIBILITY.md |
| 圖資與 TAK 品牌授權 | 高 | 商標檢索；只稱「TAK 相容」 |
| 離線權限撤銷 | 高 | 短效憑證、版本化權限、重連對帳 |
| 演習資料隔離 | 高 | 權限集中核心與伺服器，雙端驗證 |
| 開源版 TAK Server 落後正式版 | 已處理 | 對測使用產品負責人既有的官方 TAK Server 5.7（SETUP §5） |
| 大型 AAR 回放效能 | 中高 | 事件溯源＋快照 |
| 影片輸出與圖資授權 | 中高 | 只用可授權圖源 |
| 公共服務營運成本 | 中 | 代管服務收費（ADR-014 §7）；只對雲端資源收費、影像中繼設時數額度（ADR-019） |
| 官方雲端被入侵或被要求交出資料 | 高 | 端對端加密預設開啟，伺服器只有密文與後設資料；後設資料最短保存（CLOUD.md §5、§10） |
| 雲端場次讓範圍再擴大、拖慢 Phase 0 | 中高 | ADR-018–020 全部排在 Phase 0.4–0.6 通過之後 |
| 商店抽成與付款規則變動 | 中 | 網頁付款為主；上架前依當時 Google Play、App Store 規則確認（CLOUD.md §9.3） |
| TAK 相容場次伺服器讀得到內容 | 中 | 預設 NexTAK 加密場次；TAK 相容需組織者選擇並紅字標示 |
| AI 開發造成架構不一致 | 中高 | AGENTS.md 模組邊界；核心介面人工審查 |
