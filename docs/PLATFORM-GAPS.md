# 平台功能缺口（PLATFORM-GAPS）

> Android 是主要平台與基準實作。本文件記錄 iOS 與 Windows 相對 Android 的每一項功能缺口或行為差異。
> 規則：任何造成平台差異的變更，都必須在同一個 PR 內更新本文件（見 AGENTS.md §2）。

最後更新：2026-12-17（背景系統通知 ROADMAP 1.17：Android 可用，新增 IOS-18、WIN-20；地圖來源分享到 App：Android 可用，新增 IOS-16、WIN-17；演練任務模式 ADR-028：WIN-15 擴大到掃描任務目標，iOS 只經 TAK Server（IOS-08）；緊急求救 ADR-027：新增 WIN-16，iOS 只經 TAK Server 且只在前景（IOS-05、IOS-08）；演練倒地與救援 ADR-025：新增 WIN-15，iOS 只經 TAK Server（Mesh 依 IOS-08 不含）；介面語言切換 ADR-017：三平台都有 App 內設定，無新增缺口；Android 13 以上與 iOS 另可在系統設定為 NexTAK 單獨選語言，Android 12 以下與 Windows 沒有這個系統選項，改用 App 內設定或整機語言；導航 ADR-023：IOS-14、WIN-13；背景連線：Android 以前景服務在背景與鎖屏時維持 TAK Server、Mesh 與位置回報（ADR-022），iOS 仍依 IOS-01、IOS-05 只在前景，新增 WIN-12；Meshtastic 藍牙連線第一版：IOS-08 記入實際排除範圍、WIN-01 更新、新增 WIN-11；App 連線 TAK Server（ROADMAP 0.4）：新增 WIN-10；iOS 無新增缺口，背景連線仍依 IOS-05，Android 目前也只在前景回報位置（SETUP §5.5）；離線地圖與 ATAK 地圖來源匯入 ADR-021：新增 IOS-13、WIN-09；Android 為完整版本；雲端場次、訂閱、手錶、網頁指揮所、即時影像設計 ADR-018–020：新增 IOS-12、WIN-06、WIN-07 與「網頁指揮所」節；介面語言 ADR-017：三平台皆可用，無新增缺口；對講機傳輸設計新增 IOS-11；Mesh 後端三選一設計新增 IOS-09、IOS-10，WIN-01 擴大到三種後端，見 COMMS.md §9；改為 GPL 開源新增 IOS-08；內建 Meshtastic 設計新增 IOS-07、更新 WIN-01，見 MESHTASTIC.md §8；室內模式設計新增 WIN-05；傷患回報設計無新增缺口）

> Phase 0 原型目前只在 Linux 主機跑過單元與 widget 測試；Android、iOS、Windows 三平台已在 CI 建置成功（2026-12-13），尚未在實機執行（見 SETUP.md §1）。

## 欄位說明

- **狀態**：預期（研究推得，尚未實測）／已確認（實測過，註明日期與裝置）／已解決。
- **嚴重度**：阻礙（功能無法使用）／降級（可用但受限）／輕微（體驗差異）。
- **計畫**：補上方式或「不補」。

## iOS

| ID | 功能 | 缺口或差異 | 原因 | 嚴重度 | 狀態 | 計畫 |
|---|---|---|---|---|---|---|
| IOS-01 | Meshtastic 背景常駐 | 使用者強制關閉 App 後，只有以 AccessorySetupKit 配對的 App 會被藍牙喚醒 | Apple TN3115（iOS 26 起） | 降級 | 預期 | 一開始就用 AccessorySetupKit 配對；UI 提示不要滑掉 App；Phase 0 量測鎖屏、強制關閉、重開機三種情境 |
| IOS-02 | Mesh SA 區網多播 | 未取得 entitlement 前無法收發 UDP 多播（239.2.3.1:6969 等） | 需 Apple multicast networking entitlement | 降級 | 預期 | Phase 0 提出申請；未核准前改走 TAK Server 或 Meshtastic |
| IOS-03 | ATAK 原始外掛 | 無法載入 | iOS 禁止載入外部程式碼；產品方向已不追求（ADR-004） | — | 預期 | 不補，以原生功能替代 |
| IOS-04 | 第三方擴充 | 不能下載執行原生程式碼 | App Store 審查指南 | 降級 | 預期 | SDK 採 WASM 或宣告式擴充（待驗證） |
| IOS-05 | 背景 TAK Server 長連線與位置回報 | 目前 iOS 版只在前景收發（Android 已用前景服務在背景維持，ADR-022）；背景時 TCP 連線可能被系統暫停 | iOS 背景執行限制，且尚未開啟 location 背景模式 | 降級 | 預期 | ROADMAP 0.8 量測；以 location 背景模式維持，必要時重連補送 |
| IOS-07 | Meshtastic USB 序列連線（ADR-013） | iOS 只能用 BLE 或 Wi-Fi／TCP 連電台，不能用 USB 線 | iOS 不開放一般 USB 序列裝置（需 MFi 認證配件） | 輕微 | 預期 | 不補；BLE 為主，ESP32 電台可用 Wi-Fi／TCP（但開 Wi-Fi 時電台 BLE 會關閉） |
| IOS-06 | 支援的系統版本 | 最低 iOS 15.5（Android 依 Flutter 預設 minSdk） | MapLibre iOS SDK 要求 | 輕微 | 已確認（2026-12-13，CI 建置錯誤訊息） | 不補；iOS 15.5 以下裝置不支援 |
| IOS-08 | 含第三方 GPL 程式碼的功能（ADR-014 §3） | App Store 版不得包含第三方 GPL 元件；Meshtastic 程式碼（protobufs、TAKPacket-SDK、V2 字典）在取得 App Store 例外許可前也不得包含。受影響的功能在 iOS 改用 NexTAK 自行撰寫的版本，否則該功能在 iOS 缺少（2026-12-15 起實際排除：Meshtastic 電台功能（`nextak-mesh`，含 `.proto` 與 V2 字典）；iOS 版 Mesh 頁顯示「此版本不含 Meshtastic 功能」，所有 Mesh API 回傳 `MESH_UNSUPPORTED_PLATFORM`。逐項記錄見 SETUP.md §7.1 的 iOS 欄） | App Store 使用條款對下載者加了 GPL 不允許的額外限制；NexTAK 只能為自有程式碼加例外，不能替第三方著作權人加 | 降級 | 預期 | **主要做法（ADR-014 §2A，Mao 2026-12-14 決定）**：Mesh 與 TAK 功能先用上游程式碼在 Android 驗證，驗證後換成 NexTAK 自有實作，該功能即可進入 iOS 版。輔助：① V2 字典無法重寫：Mao 2026-12-14 決定暫不向 Meshtastic LLC 申請例外，App Store 版不內附，改為首次使用時下載或由團隊 Data Package 發放，沒有字典時送未壓縮封包（MESHTASTIC.md §3.2）；Meshtastic `.proto` 在自有版依相同欄位編號自行撰寫型別，線上格式相容，不需申請；② 為 NexTAK 自有程式碼加 GPLv3 §7 App Store 例外（待 Mao 確認）；③ ATAK-CIV、TAK Server 著作權分散，無法申請，iOS 一律自行撰寫；④ 評估歐盟替代 App 市集 |
| IOS-09 | MeshCore USB 序列連線（ADR-015） | iOS 只能用 BLE 連 MeshCore Companion 電台，不能用 USB Companion 韌體 | 同 IOS-07，iOS 不開放一般 USB 序列裝置 | 輕微 | 預期 | 不補；iOS 使用者刷 BLE Companion 韌體 |
| IOS-10 | Reticulum 介面（ADR-015） | RNode 電台只能用 BLE（不能 USB）；區網自動探索介面需 multicast entitlement，未核准前不能用（同 IOS-02），改用 TCP 介面；背景常駐同 IOS-01 | iOS USB 與多播限制 | 降級 | 預期 | BLE RNode＋TCP 為 iOS 預設組合；entitlement 核准後開放區網自動探索 |
| IOS-11 | 類比對講機傳輸（ADR-016） | 內建 TNC 對講機若只提供傳統藍牙序列埠（SPP），iOS App 無法連線（待以 UV-PRO 實測）；音訊數據機只能用 VOX 控制發射，不能用序列埠 PTT | iOS 一般 App 只能用 BLE，傳統藍牙序列埠需 MFi；不開放 USB 序列裝置 | 降級 | 預期 | 實測 UV-PRO 藍牙類型；iOS 以 VOX 為預設，說明中提示調整 TX Delay |
| IOS-12 | 雲端訂閱購買（ADR-019） | App 內購買數位訂閱須用 Apple IAP（抽成）；部分地區不得在 App 內放外部付款連結。iOS 版可能只提供加入場次，購買改到網頁 | App Store 審查指南與各地區規則 | 輕微 | 預期 | 上架前依當時規則決定 IAP 或只導向網頁（CLOUD.md §9.3）；隊員加入不受影響 |
| IOS-13 | 離線地圖（ADR-021） | OpenFreeMap 離線區域存在 MapLibre 離線資料庫，iOS 在裝置空間不足時可能清除；匯入與下載的 MBTiles 存在 Application Support，不受影響。`pmtiles://file://` 本機 PMTiles 在 iOS 尚未實測 | MapLibre iOS 離線資料庫位置與系統儲存管理 | 輕微 | 預期（尚未實機驗證） | 離線頁每次開啟重新讀取區域狀態；不完整時顯示「已暫停」讓使用者續傳 |
| IOS-14 | 導航（ADR-023） | 路線計算、離線路網、語音與經 TAK Server 分享路線可用；但 iOS 版只在前景導航（未開啟 location／audio 背景模式，同 IOS-05），鎖屏後語音與分享更新停止；經 Mesh 分享路線不可用（Meshtastic 功能排除，IOS-08） | iOS 背景執行限制；IOS-08 | 降級 | 預期（尚未實機驗證） | 隨 IOS-05 開啟 location 背景模式時一起補；Mesh 隨 ROADMAP 0.11 自有元件補上 |

另外：iOS 鎖屏後持續回報位置需「永遠允許」與「精確位置」（見 IOS-05）；雲端場次加入前的「出發前檢查」會提示（CLOUD.md §4）。
| IOS-15 | App 內更新（ADR-024） | iOS 沒有 App 內檢查、下載、安裝新版；「關於與更新」頁只顯示版本與 Releases 頁網址 | iOS 不允許 App 自行下載安裝程式；只能經 App Store 或 TestFlight 更新 | 輕微 | 預期 | 上架 App Store 或 TestFlight 後由系統更新，不補 |
| IOS-17 | 清除本機資料 | 沒有系統整機清除，改為逐一刪除；選「保留地圖」時地圖引擎的離線區域資料庫（位於 Application Support 下的 App 資料夾）也會被刪除，只保留匯入的圖資與道路資料；清除後 App 以結束程序方式關閉 | 平台差異；地圖引擎離線資料庫路徑不同 | 輕微 | 預期 | 上架 App Store 前改為清除後顯示「請關閉 App」畫面 |
| IOS-19 | 匯出離線地圖檔（ROADMAP 1.27） | 超過 64 MB 的 MBTiles／PMTiles 無法從 App 匯出（小檔可以）；大檔請在電腦上直接傳給隊友 | 檔案選擇套件在 iOS 沒有串流寫入，只能整檔讀進記憶體 | 輕微 | 預期 | 套件支援串流寫入後移除上限 |
| IOS-20 | 導航方向箭頭（ROADMAP 1.31） | 沒有手機朝向資料，箭頭以北方為上並標示「北方朝上」 | 尚未接 iOS 指南針（CoreLocation heading） | 輕微 | 預期 | 需要時以 CLLocationManager heading 補上 |
| IOS-21 | 地圖朝向模式（ROADMAP 1.32） | 沒有手機朝向資料，定位鈕只在「自由」與「跟隨」間切換；跟隨與比例尺可用 | 同 IOS-20 | 輕微 | 預期 | 與 IOS-20 一起以 CLLocationManager heading 補上 |
| IOS-22 | 房間（ROADMAP 2.7） | 掃碼入場與房間頁使用共用程式，但以 Android 為優先驗證目標；iOS 尚未實機測試 | 主要平台優先 | 輕微 | 預期 | — |
| IOS-23 | 場地大廳與場地管理（ROADMAP 2.8） | 使用共用程式，以 Android 為優先驗證目標；iOS 尚未實機測試，也未確認 App Store 對入場碼的審查規定 | 主要平台優先 | 輕微 | 預期 | — |
| IOS-24 | 玩家自助場次與聊天附件（ROADMAP 2.9、2.10） | 邀請連結不能直接開啟 App（尚未註冊 `nextak://`），要掃 QR Code 或貼上連結；沒有加入前檢查、系統分享選單（改為複製連結）與電量回報；照片與語音使用共用程式，尚未實機測試 | 主要平台優先 | 輕微 | 預期 | — |
| IOS-18 | 背景系統通知（ROADMAP 1.17） | iOS 版不發系統通知；App 只在前景運作（IOS-05），警報、圍籬與聊天只在 App 內顯示 | 尚未接 iOS 通知（UNUserNotificationCenter）與背景模式 | 輕微 | 預期 | 隨 IOS-05 開啟背景模式時一起補 |
| IOS-16 | 分享地圖來源到 App | 沒有「分享到 NexTAK」「以 NexTAK 開啟」；改用「底圖」內的檔案匯入、網址或貼上 XML、掃 QR code | iOS 需另做 Share Extension 與文件類型宣告 | 輕微 | 預期 | 需要時補 Share Extension |

## Windows

| ID | 功能 | 缺口或差異 | 原因 | 嚴重度 | 狀態 | 計畫 |
|---|---|---|---|---|---|---|
| WIN-01 | Mesh 電台 BLE（Meshtastic、MeshCore、RNode） | Meshtastic BLE 已用 universal_ble 實作（含 Windows WinRT），但 Windows 只驗證建置、未實機連線；USB 序列（COM 埠）與 Wi-Fi／TCP 尚未實作 | 平台 API 差異 | 輕微 | 預期 | Windows 以 USB 序列為主要連線方式（ADR-013、ADR-015）；BLE 在 Phase 2 驗證 WinRT 後補上 |
| WIN-02 | ATAK 原始外掛 | 無法執行 | APK 只能在 Android 執行 | — | 預期 | 不補 |
| WIN-03 | 定位 | 多數桌機無 GPS | 硬體 | 輕微 | 預期 | 手動位置、外接 GPS 或由 Mesh 節點提供 |
| WIN-04 | 地圖顯示 | Phase 0 原型在 Windows 不顯示地圖，以替代畫面代替；CoT 等核心功能照常 | Flutter 外掛 maplibre_gl 0.28.1 只支援 Android、iOS、Web | 阻礙 | 已確認（2026-12-13，套件宣告的平台清單） | Phase 0.7 評估：MapLibre Native 的 Windows 綁定、以 WebView 載入 MapLibre GL JS，或其他支援 Windows 的 MapLibre Flutter 套件；決定後新增 ADR |
| WIN-05 | 室內模式（ADR-011） | 依賴地圖顯示，在 WIN-04 解決前 Windows 無法進入建築或檢視平面圖；樓層資料仍可經核心同步與匯出 | 同 WIN-04；PDF 轉圖用 `Windows.Data.Pdf`，與 Android、iOS 實作不同，待驗證 | 阻礙 | 預期 | 隨 WIN-04 的地圖方案一起補；Windows 地圖方案需支援 image source 與 fill-extrusion |
| WIN-06 | 手錶（ADR-020） | Windows 沒有手錶配對 | 手錶只與手機配對 | 輕微 | 預期 | 不補 |
| WIN-07 | 手機相機直播（ADR-020） | Windows 以 webcam 或擷取卡取代手機相機；沒有鏡頭方向感測，地圖上只顯示位置 | 硬體 | 輕微 | 預期 | 可手動設定方向 |
| WIN-08 | 遙控器 HDMI 擷取（ADR-020） | 反過來是 Windows 較完整：擷取卡在 Windows 最穩定；Android 需支援 UVC 的擷取卡（待實測）；iOS 只支援 iPadOS 17 起的外接 UVC 裝置 | 平台 USB 視訊支援 | 輕微 | 預期 | 主要方式（DJI App 區網 RTMP 推流）三平台一致 |
| WIN-09 | 離線地圖（ADR-021） | 底圖清單、匯入 ATAK 地圖來源與 MBTiles／PMTiles、ATAK 圖源下載成 MBTiles 都可用，但看不到地圖（WIN-04），也不能下載 OpenFreeMap 離線區域（MapLibre 原生離線 API） | 同 WIN-04 | 阻礙 | 預期 | 隨 WIN-04 的地圖方案一起補；屆時改用該方案的離線機制或統一由 NexTAK 下載成 MBTiles |
| WIN-11 | Meshtastic 互通（ROADMAP 0.6） | 電台頁、頻道設定與聊天可用，但看不到地圖上的 Mesh 單位（WIN-04）；多數桌機沒有 GPS，不送自己的位置（WIN-03）；無相機時只能從圖片讀 QR 或貼上網址 | 同 WIN-03、WIN-04 | 降級 | 預期（Windows CI 只驗證建置） | 隨 WIN-04 地圖方案補上單位顯示 |
| WIN-12 | 背景連線（ADR-022） | 視窗最小化時 TAK Server 連線照常，但系統睡眠或休眠時中斷，喚醒後自動重連；沒有常駐通知 | 桌機電源管理；Windows 沒有對應 Android 前景服務的機制 | 輕微 | 預期 | 不補；需要時改用不睡眠的電源設定 |
| WIN-13 | 導航（ADR-023） | 看不到地圖（WIN-04），無法長按選目的地，導航畫面不可用；離線道路資料頁與設定可用；多數桌機沒有 GPS（WIN-03） | 同 WIN-03、WIN-04 | 阻礙 | 預期（Windows CI 只驗證建置） | 隨 WIN-04 地圖方案補上 |
| WIN-10 | TAK Server 連線（ROADMAP 0.4） | 可匯入資料包與憑證、連線、收發聊天；但看不到地圖上的單位（WIN-04）；自己的位置依 Windows 定位服務，多數桌機沒有 GPS 時不送位置（WIN-03），ATAK 端看不到這台 Windows | 同 WIN-03、WIN-04 | 降級 | 預期（Windows CI 只驗證建置） | 隨 WIN-04 地圖方案補上單位顯示；手動設定位置隨 WIN-03 補上 |
| WIN-14 | App 內更新（ADR-024） | Windows 沒有 App 內檢查與安裝新版；Release workflow 目前也不發佈 Windows 安裝檔 | 尚未建立 Windows 安裝檔與程式碼簽章（MSIX 或安裝程式） | 輕微 | 預期 | 開始發佈 Windows 版時一併評估 MSIX＋App Installer 自動更新 |
| WIN-15 | 演練倒地與救援（ADR-025） | 演練頁、裁判判定、倒地畫面與 QR code 可用；多數桌機沒有相機，無法「掃描加入」「掃描救援」與「掃描任務目標」（裁判可在 Windows 建立目標與顯示 QR code）；地圖上看不到隊友倒地標註（WIN-04） | 硬體、同 WIN-04 | 輕微 | 預期（Windows CI 只驗證建置） | Windows 多半當裁判台使用；需要時補「從圖片讀 QR」 |
| WIN-16 | 緊急求救（ADR-027） | 發出、取消、收到警報的橫幅與清單可用；地圖上看不到警報紅點（WIN-04）；多數桌機沒有震動，收到時只有橫幅 | 硬體、同 WIN-04 | 輕微 | 預期（Windows CI 只驗證建置） | 隨 WIN-04 地圖引擎補上；之後加警報音 |
| WIN-19 | 拍照標記（ROADMAP 1.13） | 沒有相機介面，只能從檔案選照片；選單不顯示「拍照」 | image_picker 在 Windows 只支援選檔 | 輕微 | 預期 | — |
| WIN-21 | 匯出離線地圖檔（ROADMAP 1.27） | 超過 64 MB 的 MBTiles／PMTiles 無法從 App 匯出（小檔可以）；Windows 可直接到檔案總管複製 `maps/files/` 內的檔案 | 檔案選擇套件在 Windows 沒有串流寫入 | 輕微 | 預期 | 套件支援串流寫入後移除上限 |
| WIN-22 | 導航方向箭頭（ROADMAP 1.31） | 桌機多半沒有指南針，箭頭以北方為上 | 平台差異 | 輕微 | 預期 | — |
| WIN-23 | 房間（ROADMAP 2.7） | 掃碼只支援 Android 與 iOS 相機，Windows 無法入場 | 主要平台優先 | 輕微 | 預期 | — |
| WIN-24 | 場地大廳與場地管理（ROADMAP 2.8） | 清單、發碼與管理可用但未驗證；大廳地圖不可用（同 WIN-04）；不能掃碼入場 | 主要平台優先 | 輕微 | 預期 | — |
| WIN-25 | 玩家自助場次與聊天附件（ROADMAP 2.9、2.10） | 以貼上連結加入；沒有掃碼、`nextak://`、加入前檢查、系統分享選單與電量回報；不能拍照，選圖、錄音與播放未驗證 | 主要平台優先 | 輕微 | 預期 | — |
| WIN-20 | 背景系統通知（ROADMAP 1.17） | Windows 版不發系統通知（Toast），警報、圍籬與聊天只在 App 視窗內顯示 | 尚未接 Windows 通知 API | 輕微 | 預期 | 需要時以 Windows App SDK 通知補上 |
| WIN-18 | 清除本機資料 | 含地圖時逐一刪除資料夾（沒有系統整機清除）；系統憑證管理員內的密碼由 flutter_secure_storage 刪除；一般刪除不覆寫內容，未啟用 BitLocker 的磁碟可被救回檔案 | 平台差異 | 輕微 | 預期 | — |
| WIN-17 | 分享地圖來源到 App | 沒有檔案關聯與「傳送到」；改用「底圖」內的檔案匯入、網址或貼上 XML（多數桌機沒有相機，無法掃 QR） | 需安裝程式註冊檔案關聯 | 輕微 | 預期 | 改用 MSIX 打包時一併註冊 |

## 網頁指揮所（ADR-020）

網頁指揮所不是第四個完整平台，而是雲端場次的瀏覽器用戶端；以下為它相對 Android App 的缺口。

| ID | 功能 | 缺口或差異 | 原因 | 嚴重度 | 狀態 | 計畫 |
|---|---|---|---|---|---|---|
| WEB-01 | TAK Server、區網群播、Mesh、對講機 | 不能直接連線 | 瀏覽器不能開 TCP、UDP、BLE（Web Bluetooth 支援不一）、序列埠（Web Serial 只有 Chromium） | 阻礙 | 預期 | 不補；需要時改用 Windows App；Web Serial／Web Bluetooth 列入後期評估 |
| WEB-03 | 離線地圖 | 只用線上圖源，不做大量離線下載 | 瀏覽器儲存空間與圖源授權 | 降級 | 預期 | 不補 |
| WEB-04 | 背景位置回報 | 網頁指揮所不回報自己的位置 | 定位用途是指揮，不是隊員 | 輕微 | 預期 | 不補 |

## 已解決

（尚無）
