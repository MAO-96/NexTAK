# CHANGELOG

格式依 [Keep a Changelog](https://keepachangelog.com/zh-TW/1.1.0/)。

## [Unreleased]

### Added
- 玩家自行開場（ROADMAP 2.9、ADR-031）：在 App 裡開場，把 QR Code 或連結傳給隊友，點開就能加入，不需帳號。位置、訊息、照片與語音在手機上加密，伺服器讀不到。開始之前不分享位置，加入前會提醒需要處理的定位、通知與電池設定（AC-75）。
- 公開場次（ROADMAP 2.9）：開場者可以選擇顯示在大廳的「玩家自辦」，每個加入申請都由開場者決定。預設不公開。
- 房間聊天升級（ROADMAP 2.10）：回覆、表情、置頂、提及、群組、照片與 60 秒內的語音；斷線時自動補送與補收，重開 App 紀錄還在；新標記自動出現在聊天並可跳到地圖；開場者可以限制只有自己能在所有聊天室發言（AC-76）。
- 示範場：不連線就能熟悉地圖與聊天操作。
- 隊友名單顯示房間成員的電量，還沒有位置的成員也會列出。
- 房間伺服器第一版（ROADMAP 2.7、ADR-030）：建立房間、發入場資格、分陣營與換邊，紅藍互相看不到、主辦方看得到全部；可自行架設。
- App 掃碼入場（ROADMAP 2.7）：掃描主辦方的 QR Code、輸入呼號就能進房間，不需帳號；房間裡可用地圖、聊天、標記、路線與演練。換隊時立即清除先前隊伍的內容，重開 App 自動回到房間（AC-73）。
- 場地大廳（ROADMAP 2.8）：登入後以清單或地圖看各場地的房間狀態與人數，可直接導航。工作人員可用手機發一次性入場碼（用掉自動換下一張）、確認分隊、管理房間與對帳（AC-74）。
- 一鍵狀態回報（ROADMAP 1.39）：按一下送出正常、移動中、原地待命、需要支援、接敵或返回基地；隊友名單與底部資訊列顯示最新狀態（AC-72）。

### Changed
- CI 與 Release 的 Android 建置先從 Maven Central 鏡像下載，減少被限流而重跑。

## [0.2.12] - 2026-12-20

測試版：用 App 內更新從 0.2.11 升級（「更多」→「關於與更新」）。重點：版面改成熟悉 ATAK 的人一看就會用的配置。

### Changed
- ATAK 式版面（ROADMAP 0.17）：工具列移到右上（直式也是，可在「自訂工具列」改回底部）；左上指北針、左側定位與縮放 ＋／－；底部新增自身資訊列，顯示呼號、連線狀態、自己的座標、高度、方位、速度與精度，沒有定位時紅字提示（AC-71）。

## [0.2.11] - 2026-12-20

測試版：用 App 內更新從 0.2.10 升級（「更多」→「關於與更新」）。重點：整體換成低調質感的戰術風格、深色底圖、框選離線下載範圍、路線檢查點箭頭與沿軌跡返回。

### Added
- 框選離線下載範圍（ROADMAP 1.37）：在地圖上拖動四角選要下載的區域（AC-68）。
- 路線檢查點指引與沿軌跡返回（ROADMAP 1.38）：跟隨路線時箭頭指向下一個檢查點；自己的軌跡可一鍵產生反向路線返回（AC-69）。
- 內建深色底圖 OpenFreeMap Dark（ROADMAP 0.16）：低亮度、配色收斂，可在圖層面板切換與離線下載（AC-70）。

### Changed
- 視覺基準改為低調質感的戰術風格（ROADMAP 0.16）：石墨底、低彩度主色、細框線、等寬數字；地圖按鈕分組、新準星、狀態列與底部列重新設計；點按與長按有觸感回饋（AC-70）。
- CI：合併到 main 時只跑 iOS 建置（其他平台在 PR 已跑過），節省 Actions 額度。

## [0.2.10] - 2026-12-18

測試版：用 App 內更新從 0.2.9 升級（「更多」→「關於與更新」）。重點：定位鈕可跟隨與依朝向旋轉地圖、比例尺、全域搜尋、隊友名單、長按圓形快捷選單、圖層開關。

### Added
- 地圖跟隨、朝向與比例尺（ROADMAP 1.32）：定位鈕依序切換自由、跟隨、依手機朝向旋轉；地圖轉過方向時出現指北針，按下轉回北朝上；左下顯示比例尺（AC-63）。
- 全域搜尋（ROADMAP 1.33）：一個輸入框找隊友、標記、圖形、路線、電子圍籬或座標，由近到遠列出並顯示距離方位，點選後地圖移過去（AC-64）。
- 隊友名單（ROADMAP 1.34）：列出隊友的隊伍色、角色、距離方位與最後更新；點地圖上的隊友改成動作選單，可直接私訊、導航過去或開追蹤線（AC-65）。
- 長按圓形快捷選單（ROADMAP 1.35）：長按地圖時手指旁出現常用動作，中間「更多」開分段清單（AC-66）。
- 地圖圖層開關（ROADMAP 1.36）：可分別隱藏隊友、標記、圖形與圍籬、路線與軌跡；有隱藏時圖層按鈕變色提醒（AC-67）。

### Changed
- 長按地圖的完整清單分段並可捲動，功能多時不再超出畫面。

## [0.2.9] - 2026-12-17

測試版：用 App 內更新從 0.2.8 升級（「更多」→「關於與更新」）。重點：手機可以打橫用、工具列可自訂、聊天開在半屏面板、導航方向箭頭、新圖示。更新後桌面圖示會換成新圖（部分桌面需重開才會刷新）。

### Added
- 橫向版面與自訂工具列（ROADMAP 0.14）：手機橫拿時工具列在右上；「更多」→「自訂工具列」自選常駐工具並排序；聊天改在半屏面板開啟、看得到地圖，可調面板透明度（AC-61）。
- 導航方向箭頭（ROADMAP 1.31）：導航中按指南針圖示，右上角出現依手機朝向轉動、指向下一個轉彎的箭頭與距離，步行時看方位用（AC-60）。

### Changed
- 新的 App 圖示（深綠底、羅盤刻度環與導航箭頭）；Android 支援自適應圖示與 Android 13 主題圖示（AC-62）。
- 介面標示更清楚：狀態列 TAK／Mesh 後面直接寫「在線／連線中／離線」，不只靠顏色；地圖按鈕下方加短字（圖層、3D、定位）；「更多」依用途分成通訊、地圖與標記、任務與演練、系統四段；夜間模式開啟時圖示變色（ROADMAP 0.15）。
- 開源與資料來源標示集中到「設定 → 開源與資料來源」一頁（地圖、道路、高程與匯入圖源的標示、開源授權）；地圖上只留小 ⓘ，導航、通視、離線道路畫面不再各自顯示。

## [0.2.8] - 2026-12-17

測試版：用 App 內更新從 0.2.7 升級（「更多」→「關於與更新」）。重點：地形分析（通視、可視範圍、路線暴露、海拔、直升機降落區）、無人機正射圖分享、面積量測。第一次分析某區域會先詢問是否下載高程資料。

### Added
- 地形通視分析（ROADMAP 1.24）：長按地圖「通視分析：從我到這裡」，依地形高程判斷看不看得到並畫出剖面；下載過的區域可離線分析（AC-54）。
- 可視範圍（ROADMAP 1.25）：長按地圖「可視範圍：從這裡」，在地圖上以綠紅疊圖標出半徑內看得到與看不到的區域（AC-55）。
- 路線暴露檢查（ROADMAP 1.26）：長按觀察點「從這裡檢查路線暴露」，規劃路線上會被看到的路段以紅線標出（AC-56）。
- 無人機正射圖與離線地圖分享（ROADMAP 1.27）：「底圖」中自己匯入的離線地圖檔可按匯出圖示存成檔案給隊友；說明文件加上把無人機正射圖（GeoTIFF）轉成 MBTiles 的步驟（AC-57）。
- 量測工具擴充（ROADMAP 1.28）：畫圖形時即時顯示長度、面積與周長；長按地圖「這裡的海拔」看海拔與和自己的高差；量測線可看高程剖面與高差（AC-58）。
- 直升機降落區坡度檢查（ROADMAP 1.29）：長按地圖「直升機降落區檢查」，依地形算出圓內坡度與落差，判定適合、注意或不適合，可直接標記成 HLZ（AC-59）。

## [0.2.7] - 2026-12-17

測試版：用 App 內更新從 0.2.6 升級（「更多」→「關於與更新」）。重點：點名、行動後檢討回放、路線檢查點自動回報、私訊送達／已讀回條。

### Added
- 點名與狀態回報（ROADMAP 1.20）：「更多 → 點名」發起點名，隊友一鍵回覆 OK、需要支援或受傷；ATAK 使用者也能直接回「OK」（AC-50）。
- 行動後檢討回放（ROADMAP 1.21）：「更多 → 行動後檢討」記錄任務期間的位置、聊天與求救，之後在地圖上依時間重播（AAR，AC-51）。
- 路線檢查點自動回報（ROADMAP 1.22）：跟隨規劃路線時，走到檢查點自動在所有聊天室回報（AC-52）。
- 私訊送達／已讀回條（ROADMAP 1.23）：自己送出的私訊顯示 ✓ 已送達、✓✓ 已讀，與 ATAK 互通；Meshtastic 只回已讀以節省頻寬（AC-53）。

## [0.2.6] - 2026-12-17

測試版：用 App 內更新從 0.2.5 升級（「更多」→「關於與更新」）。重點：路線規劃、敵我框形標記、背景通知、範圍環、夜間紅光模式。

### Added
- 範圍環與靶心（ROADMAP 1.15）：長按地圖「從這裡畫範圍環」，設定圈數（1–10）、每圈間隔（50 公尺到 5 公里），可加每 45° 方位線；也可「以我為中心」跟著自己移動；點圈看間隔與最外圈距離或移除（AC-45）。只在本機，不分享給隊友。
- 敵我框形標記（ROADMAP 1.16）：地圖上的標記改用 MIL-STD-2525 慣例框形（友軍藍長方形、敵軍紅菱形、中立綠方形、不明黃四葉形），名稱顯示在框下方（AC-46）。
- 背景系統通知（ROADMAP 1.17）：App 在背景或鎖屏時，隊友緊急求救、電子圍籬進出與聊天訊息會發系統通知；三個通知頻道可在系統設定分別關閉（AC-47）。
- 路線規劃（ROADMAP 1.18）：長按地圖「從這裡規劃路線」逐點畫路線並命名；可分享給隊友、導航到終點、編輯或刪除；資料包可以打包路線，也能匯入 ATAK 的路線（AC-48）。
- 夜間紅光模式（ROADMAP 1.19）：「更多」或「設定」一鍵把整個畫面改成暗紅色，夜間不刺眼（AC-49）。
- 繪圖圖形填色與資料包：開啟填色的多邊形、矩形、圓形在地圖上顯示半透明填色（點填色區也能看名稱或刪除）；「資料包」可勾選繪圖一起匯出，匯入別人資料包中的圖形（ATAK 相容 `u-d-*`），匯入的圖形只存本機、不自動分享（ROADMAP 1.12、1.14）。

### Fixed
- 切換底圖後隊友、標記、路線與圖形會消失直到下次更新；現在換底圖後立即重畫。

## [0.2.5] - 2026-12-17

測試版：用 App 內更新從 0.2.4 升級（「更多」→「關於與更新」）。重點：繪圖與圖形分享、傷患回報 MIST／9-Line、拍照標記、資料包匯出與匯入。

### Added
- 繪圖與圖形分享（ROADMAP 1.14）：長按地圖「從這裡畫圖」，選線、多邊形、矩形或圓形，用準星加入頂點或拉出對角、半徑，設定名稱、顏色、半透明填色與備註；自己的圖形存在本機並經 TAK Server（ATAK 相容 `u-d-f`、`u-d-r`、`u-d-c-c`）與 Mesh（TAK V2 `DrawnShape`）分享，重新連線時補送；ATAK 或隊友畫的圖形也顯示在地圖上；「更多」→「繪圖」可編輯、刪除、隱藏隊友的圖形，點地圖上的線可看名稱或刪除（AC-44）。地圖上目前只畫外框，填色會傳給 ATAK 但 NexTAK 尚未顯示。
- 傷患回報 MIST 與 9-Line（ADR-012，ROADMAP 1.2）：「更多」→「傷患回報」或長按地圖「在此新增傷患」；全部點選填寫（後送等級、搬運方式、受傷機轉、部位與傷情、意識、呼吸、橈動脈、處置；止血帶自動記錄時間），只有等級與搬運方式必填；9-Line 的人數由傷患清單自動計算，第 1 行帶自己位置的 MGRS，可先送 1–5 行、之後更新或撤回。送出的是英文標準縮寫文字：經 TAK Server 為多行（ATAK 聊天看得懂），經 Mesh 為單行精簡格式（每則 ≤ 200 位元組，太長時先省略備註與數值、再拆兩則）；時間帶軍用時區字母（可設定用 Zulu）。收到的 MIST、9-Line 自動解析，以介面語言顯示並保留原文（AC-16）。人形圖、地圖醫療圖示、送達確認、ATAK MEDEVAC 標記尚未做。
- 拍照標記（ROADMAP 1.13）：「更多」→「拍照標記」拍照或從相簿選照片，標記放在照片的拍攝位置（JPEG EXIF），沒有位置時用自己的定位或地圖準星；點標記可看縮圖與全螢幕照片，也可替任何標記加入、更換、移除照片；照片只存在本機，匯出資料包時以 ATAK 相容附件一起打包（JPEG、PNG），匯入時也帶入（AC-43）。Android 從相簿選的照片會被系統移除拍攝位置，此時改用目前位置。經 TAK Server 傳送照片尚未支援。
- 資料包（ROADMAP 1.12）：「更多」→「資料包」勾選標記、命名後匯出 ATAK 相容的 ZIP（可給 ATAK 匯入或傳給隊友）；匯入別人（含 ATAK）的資料包，確認數量後把其中的點標記加到地圖，只存本機、不自動轉送，同一標記以較新的為準（AC-42）。從資料包匯入的別人標記只存在本機：重新連線不重送、修改不分享、刪除不要求隊友刪除；隊友的標記若同時即時收到，地圖只顯示即時那一份。

## [0.2.4] - 2026-12-17

測試版：用 App 內更新從 0.2.3 升級（「更多」→「關於與更新」）。重點：緊急求救、演練任務模式、地圖來源匯入（網址、QR、分享到 NexTAK）、3D 建物、清除本機資料、過時單位淡化、座標格式與前往座標（MGRS、TWD97）、移動軌跡、距離方位線與追蹤線。

### Added
- 電子圍籬（ROADMAP 1.11）：長按地圖建立圓形圍籬（50 公尺到 2 公里），或用準星一點一點畫多邊形；可設定進入、離開或兩者提醒、只看自己或包含隊友；觸發時（新狀態持續 10 秒，避免邊界 GPS 跳動）震動與提示，自己觸發時可送一次圍籬警報（ATAK 相容 `b-a-g`）給隊友；「更多」→「電子圍籬」可停用、編輯、刪除（AC-41）。
- 距離方位線與追蹤線（ROADMAP 1.10）：長按地圖「從這裡量測距離方位」，黃線連到準星並顯示距離、真方位、步行時間，可固定在地圖上（點線可移除）；點隊友選「追蹤」，橘線從自己連到隊友並即時更新，接近 50 公尺內震動提醒（AC-40）。長按選單上方的座標改用設定的座標格式。
- 移動軌跡（ROADMAP 1.7）：記錄自己（每 10 公尺一點）與隊友的移動軌跡並畫在地圖（隊友用隊伍色）；「更多」→「移動軌跡」可開關顯示、設定保留時間（30 分鐘、2 小時、12 小時、24 小時）、匯出 GPX、清除；自己的軌跡重開 App 仍保留，清除本機資料時一併刪除（AC-39）。
- 座標格式與前往座標（ROADMAP 1.9）：地圖左下顯示準星座標，可選十進位度、度分、度分秒、MGRS、UTM、TWD97（二度分帶）；點一下列出所有格式可複製、改顯示格式；「更多」→「前往座標」輸入任一格式（自動判斷）後移動地圖並可在該處放標記；點選隊友也顯示其座標。換算在 Rust 核心，與獨立大地測量程式庫比對誤差小於 0.2 公尺（AC-38）。
- 過時單位淡化（ROADMAP 1.8）：隊友與標記 2 分鐘沒更新就在地圖上變淡，超過對方宣告的過期時間更淡，點選顯示「x 分鐘前更新」或「已過期」；過期後保留時間改為可設定（「設定」→ 地圖，30 秒、5 分鐘、15 分鐘、1 小時，預設 5 分鐘，原本固定 30 秒），存於 `ui/display.json`（AC-37）。過期時間改以本機收到時間加上對方宣告的有效時間計算，不受對方時鐘快慢影響；Mesh 依回報間隔放寬淡化門檻；同一隊友同時經 TAK Server 與 Mesh 收到時顯示較新的位置。
- 清除本機資料（ROADMAP 1.6）：「設定」→「清除本機資料」刪除 TAK Server 設定、憑證、密碼、Mesh 設定、標記、演練與緊急求救資料、裝置 ID，可選同時刪除地圖與道路資料；確認兩次（第二次長按），完成後結束 App（SETUP §5.8，AC-36）。
- 3D 建物檢視：地圖右下新增「3D」按鈕，切換傾斜視角（也可兩指上下拖曳），OpenFreeMap 底圖以 OSM 建物輪廓與高度顯示立體建物，離線區域下載到 zoom 14 以上也可用；點陣底圖只傾斜（SETUP §6，AC-35）。
- 地圖來源匯入更方便（ROADMAP 0.5）：「底圖」新增「從網址或文字匯入」（貼上地圖來源或圖資包網址，或 XML 內容）與「掃描地圖來源 QR code」；匯入的 XML 來源可按 QR 圖示顯示 QR code 給隊友掃，或複製 XML；Android 可從其他 App「分享到 NexTAK」或「以 NexTAK 開啟」XML、網址、ZIP、MBTiles、PMTiles，匯入後自動切換到新底圖（PLATFORM-GAPS IOS-16、WIN-17；SETUP §4.2）。SETUP §6 記錄 Google 圖源不內建的原因與高倍率無圖磚的限制、衛星影像候選來源。
- 演練任務模式（ADR-028，ROADMAP 1.4.1）：裁判在演練中新增目標（名稱、分數，例如找機密資料、抓到目標人物），每個目標產生有裁判簽章的 QR code 供列印；開始任務設定時限、可提前結束；隊員掃描目標取得，掃描後由裁判裝置確認歸屬（申請帶與掃描者綁定的證明，無法冒用），倒地、陣亡、任務時間外不能取得；得分經 TAK Server 與 Mesh 同步。SETUP §5.6；PLATFORM-GAPS WIN-15 更新。Android 實機尚未驗證（AC-34）。

### Fixed
- 地圖準星位置（「標記」放在準星、導航「到準星位置」）用的是啟動時的畫面位置而不是目前畫面：地圖改為追蹤視角。
- 演練裁判判定（倒地、陣亡、恢復）在真實簽章長度下超過 Mesh 封包上限、無法經 Mesh 送出：Mesh 上改為只送 `<ex …/>` 與短封包 uid（與 0.2.2 接收端相容），測試改用不易壓縮的真實長度。
- 緊急求救（ADR-027，ROADMAP 1.5）：「更多」→「緊急求救」長按發出 911、接觸敵情、全員集合；每 30 秒以目前位置重送、重開 App 仍持續，取消後補送；狀態列紅色膠囊；收到 NexTAK 或 ATAK 隊友的警報時地圖紅色大圓點、上方橫幅、震動；與 ATAK 警報 CoT 雙向相容，經 TAK Server 與 Mesh（V2）傳送。SETUP §5.7；PLATFORM-GAPS WIN-16。Android 實機尚未驗證（AC-33）。

## [0.2.3] - 2026-12-17

測試版：用 App 內更新從 0.2.2 升級（「更多」→「關於與更新」）。

- 主畫面全新版面：整面地圖，上方狀態列看呼號與連線狀態，底部操作列「連線、聊天、標記、導航、更多」，不再有放不下的上方工具列。
- 中央「標記」在畫面準星處放標記；右下「定位到我」，沒有連線也看得到自己。
- 設定集中在「更多」→「設定」；深色戰術配色、按鈕加大。

### Changed
- 主畫面重新設計（ADR-026，ROADMAP 0.13）：整面地圖；上方狀態列顯示呼號、隊伍色與 TAK／Mesh／演練狀態，點一下開連線面板；底部操作列「連線、聊天、標記（中央大按鈕，在準星處放標記）、導航、更多」，取代放不下的上方工具列；右下「圖層」「定位到我」；導航面板可直接導航到準星位置或自己的標記；設定集中並分組（連線、地圖、語言、關於與更新、開發者工具），CoT 測試移到開發者工具；沒有連線時也顯示自己的位置；深色戰術主題、觸控區至少 56 dp。SETUP §5 入口位置更新；PLATFORM-GAPS 無新增缺口。Android 實機尚未驗證（AC-32）。

## [0.2.2] - 2026-12-17

測試版：用 App 內更新從 0.2.1 升級（設定 →「關於與更新」）。

- 演練「倒地與救援」：主畫面哨子圖示建立或加入演練，倒地後由隊友掃 QR 救援，裁判可判定倒地、陣亡、恢復。
- Mesh 電台頁可選電台角色與位置廣播間隔。

### Added
- 座標格式與前往座標（ROADMAP 1.9）：地圖左下顯示準星座標，可選十進位度、度分、度分秒、MGRS、UTM、TWD97（二度分帶）；點一下列出所有格式可複製、改顯示格式；「更多」→「前往座標」輸入任一格式（自動判斷）後移動地圖並可在該處放標記；點選隊友也顯示其座標。換算在 Rust 核心，與獨立大地測量程式庫比對誤差小於 0.2 公尺（AC-38）。
- 演練「倒地與救援」（ADR-025，ROADMAP 1.4）：主畫面「演練」可建立演練（自己是裁判，設定全場統一的救援時間與陣亡時間）或掃 QR 加入；自己或裁判標記倒地後畫面顯示救援 QR code，隊友掃描後經救援時間恢復；倒地超時判定陣亡，只有裁判能恢復；裁判判定以 Ed25519 簽章；事件經 TAK Server（CoT `t-x-nx-ex`）與 Mesh（V2）傳送；地圖上隊友名稱加註倒地狀態；事件紀錄。SETUP §5.6、§7（`ring` 直接相依）；PLATFORM-GAPS WIN-15。Android 實機尚未驗證（AC-31）。
- Mesh 電台設定補齊（ROADMAP 0.6.5）：電台頁新增「電台角色」（一般、一般不轉發、TAK、TAK 追蹤器；TAK 類角色一併寫入隊伍顏色與職務，電台重開後自動重連）與「位置廣播間隔」（30 秒～10 分鐘，預設 1 分鐘，保存在本機）。SETUP §5.1；PLATFORM-GAPS 無新增缺口（iOS 依既有 IOS-08）。Android 實機尚未驗證（AC-04）。

## [0.2.1] - 2026-12-17

測試版：用 App 內更新從 0.2.0 升級（設定 →「關於與更新」）。

- 介面語言可在設定頁切換（跟隨系統／English／繁體中文）。
- TAK Server 頁可選隊伍顏色與職務，隊友依隊伍色顯示。
- 長按地圖可放標記（友軍、敵軍、中立、不明），分享給 TAK Server 與 Mesh 上的隊友，可編輯、刪除。

### Added
- 座標格式與前往座標（ROADMAP 1.9）：地圖左下顯示準星座標，可選十進位度、度分、度分秒、MGRS、UTM、TWD97（二度分帶）；點一下列出所有格式可複製、改顯示格式；「更多」→「前往座標」輸入任一格式（自動判斷）後移動地圖並可在該處放標記；點選隊友也顯示其座標。換算在 Rust 核心，與獨立大地測量程式庫比對誤差小於 0.2 公尺（AC-38）。
- 介面語言切換（ADR-017，ROADMAP 0.12）：主畫面右上新增「設定」（齒輪），可選「跟隨系統／English／繁體中文」，不需重開即全部切換，選擇保存在本機；導航語音與背景常駐通知也跟著切換。Android 13 以上與 iOS 可在系統設定為 NexTAK 單獨選語言。ARB 中英鍵與參數一致檢查併入 `flutter test`。SETUP §4.0、§4.2、§4.3；PLATFORM-GAPS 無新增缺口。Android 實機尚未驗證（AC-22）。

- 自訂隊伍顏色與職務（ROADMAP 0.6.5、0.4）：TAK Server 頁可選 14 種隊伍顏色與 8 種職務（預設 Cyan／Team Member），經 TAK Server（`__group`）與 Mesh（TAK 模組 V1、V2）送出；收到的隊友依對方隊伍色畫在地圖上。設定存在 `tak/server.json`。SETUP §5.5、§5.1；TAK-COMPATIBILITY #34。Android 實機與 ATAK 尚未驗證。

- 地圖標記（ROADMAP 0.4、0.6.4，AC-05）：長按地圖「在這裡放標記」，選友軍／敵軍／中立／不明並填名稱、備註；點自己的標記可編輯、導航、刪除。經 TAK Server（CoT `a-*-G`）與 Mesh（TAK V2 標記）分享，刪除時隊友地圖同步移除；存在 `markers/markers.json`，連上時補送。收到的標記依敵我著色並顯示備註，也顯示 ATAK 的點標記（`b-m-p-*`）。SETUP §5.5；TAK-COMPATIBILITY #37。Android 實機與 ATAK 尚未驗證。

### Changed
- 「關於與更新」移到設定頁（主畫面右上齒輪；有新版時齒輪顯示紅點）。
- Rust 核心的 CoT 錯誤改為錯誤碼（`COT_XML`、`COT_MISSING_POINT` 等）加英文開發者訊息，介面依目前語言顯示（ADR-017）。
- 導航「離線道路資料」命名對話框的確定鍵改用系統在地化文字。
- 長按地圖的選單改為「在這裡放標記／開車到這裡／步行到這裡」。

## [0.2.0] - 2026-12-16

第一個正式測試版。之後的版本可以在 App 內更新（主畫面右上「關於與更新」）。

- 地圖：離線地圖下載、匯入 ATAK 地圖來源與 MBTiles／PMTiles。
- 連線 TAK Server 並與 ATAK 互通：位置、標記、聊天；背景持續連線。
- 連線 Meshtastic 電台並與 ATAK 互通。
- 導航（開車、步行）與分享行程給隊友。
- App 內更新：啟動時檢查新版，一鍵下載安裝。

### Added
- 座標格式與前往座標（ROADMAP 1.9）：地圖左下顯示準星座標，可選十進位度、度分、度分秒、MGRS、UTM、TWD97（二度分帶）；點一下列出所有格式可複製、改顯示格式；「更多」→「前往座標」輸入任一格式（自動判斷）後移動地圖並可在該處放標記；點選隊友也顯示其座標。換算在 Rust 核心，與獨立大地測量程式庫比對誤差小於 0.2 公尺（AC-38）。
- App 內更新與正式版發佈（ADR-024）：`pubspec.yaml` 版本號改變並合併進 `main` 時，Release workflow 以發佈金鑰簽署 arm64 APK、建立 GitHub Release `v<版本>`（附 SHA-256）。App 啟動時（可關閉）查詢最新正式版並提示，「關於與更新」頁可手動檢查、看下載進度、開啟授權頁；下載後驗證 SHA-256、套件名稱、版本與簽章才交給系統安裝。新增權限 `REQUEST_INSTALL_PACKAGES`、FileProvider；版本改為 0.2.0（versionCode 2000）。SETUP §1、§4.2、§4.5、§4.6、§7.2；PLATFORM-GAPS IOS-15、WIN-14；TEST-PLAN AC-30。Release workflow 與 Android 實機安裝尚未驗證。
- 導航與分享行程（ADR-023）：
  - 新 Rust crate `core/nextak-route`：OSM PBF 轉成離線路網檔、開車與步行最快路線、逐步指示（轉彎、圓環、匝道、岔路）、導航追蹤（抵達、偏航）、線上路線回應解析、路線簡化、下載區域挑選；錯誤只回傳錯誤碼。
  - App：地圖長按選目的地→開車或步行路線預覽→導航（下一個動作、剩餘距離與時間、預計抵達、語音提示、偏航自動重算）；導航設定（交通方式、抵達半徑 20／50／100／200 m、抵達自動移除、分享給隊友、語音、只用離線路線）；離線道路資料（下載目前畫面範圍或匯入 `.osm.pbf`）。沒有離線資料時用 FOSSGIS 公益路線服務。介面字串中英兩版。
  - 分享：路線以 CoT `b-m-r` 經 TAK Server（每 30 秒更新）與 Mesh V2（每 5 分鐘更新）送給隊友，含 ETA 與剩餘距離；隊友的路線顯示在地圖上；抵達時自動刪除。
  - 新增相依：osmpbf、serde_json、flutter_tts；SETUP §1、§4、§6.1、§7；PLATFORM-GAPS IOS-14、WIN-13；ARCHITECTURE §4.10；ROADMAP 1.3；TEST-PLAN AC-29；TAK-COMPATIBILITY #35、#36。Android 實機尚未驗證。
- Android 背景連線（ADR-022）：TAK Server 或 Meshtastic 電台連線時啟動前景服務（常駐通知），App 進背景或鎖屏後仍持續回報位置、收發訊息；全部中斷時自動停止。新增權限 `FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_LOCATION`、`FOREGROUND_SERVICE_CONNECTED_DEVICE`、`WAKE_LOCK`、`POST_NOTIFICATIONS`。SETUP §4.2、§5.1、§5.5；PLATFORM-GAPS IOS-05、WIN-12；ROADMAP 0.4、0.6.2。Android 實機尚未驗證。
- 經 TAK Server 送出的自己位置帶齊使用者欄位（`__group` Cyan／Team Member、`takv`、`uid Droid`、`precisionlocation`、`track` 方向與速度），讓 ATAK 把 NexTAK 列為使用者與聯絡人，而不是一般移動標記（TAK-COMPATIBILITY #34，待實機確認）。
- App 連線 Meshtastic 電台並與 ATAK 互通（ROADMAP 0.6 第一版，ADR-013）：
  - 新 Rust crate `core/nextak-mesh`：由 `third_party/meshtastic-protobufs/` 產生型別（protox，不需 protoc）；電台握手、節點與頻道、Admin 設定（頻道、LoRa 區域、電台名稱）狀態機（不做 I/O）；頻道網址解析與產生（取代／加入）；TAK 封包 V2（埠 78，zstd 字典、`0xFF` 未壓縮）與 V1（埠 72）↔ NexTAK 位置與聊天。韌體 2.8 以上送 V2，否則 V1；聽到 V1 節點時另送 V1。iOS 建置不含（IOS-08）。20 項測試，含 TAKPacket-SDK 測試資料解碼一致。
  - App：Meshtastic 電台頁（藍牙搜尋與連線、自動重連、區域、掃 QR／讀圖片／貼上加入頻道、分享頻道 QR、電台名稱設為呼號、節點清單）；Mesh 收到的位置與標記上地圖；聊天改為 TAK Server 與 Mesh 合併（同一訊息只顯示一次）。介面字串中英兩版。
  - 新增相依：prost、protox、zstd、base64、universal_ble、flutter_zxing；NOTICE 第三方元件、SETUP §1、§4、§5.1、§7、§7.1；PLATFORM-GAPS IOS-08、WIN-01、WIN-11；ROADMAP 0.6；TAK-COMPATIBILITY #20–#22；MESHTASTIC.md 狀態。
- Android 實機對電台與 ATAK 尚未驗證（AC-04、AC-17）。
- App 連線 TAK Server 並與 ATAK 互通（ROADMAP 0.4）：
  - 新 Rust crate `core/nextak-net`（TCP／TLS Transport Adapter）：rustls 雙向憑證、使用者 `.p12`（含 RC2／3DES legacy）、truststore `.p12` 或 PEM 的 CA、可關閉伺服器名稱比對但仍驗證 CA；錯誤只回傳錯誤碼。7 項測試以本機產生的假 CA 驗證雙向 TLS、名稱不符、未知 CA、用戶端憑證被拒。
  - `nextak-tak`：GeoChat 編解碼（所有聊天室、私訊，以 ATAK 錄製樣本測試）、串流事件切分、連線資料包（`.pref`＋憑證）解析、背景工作階段（送位置與聊天、收位置／標記／刪除／聊天／伺服器版本、指數退避重連、斷線時聊天排隊、閒置 ping）。`nextak-model` 新增 `ChatMessage`。
  - App：TAK Server 設定頁（位址、埠、呼號、TLS、匯入資料包／使用者憑證／CA、密碼錯誤時詢問）、連線狀態與錯誤說明、地圖顯示他人位置與標記（點選顯示呼號）、聊天頁（所有聊天室、私訊、未讀數）；位置每 10 秒回報（只在前景）；憑證密碼存系統安全儲存區。介面字串中英兩版。
  - 新增 PLATFORM-GAPS WIN-10；SETUP §1、§4、§5.5、§7；ARCHITECTURE §4.3；TAK-COMPATIBILITY #5–#7、#9；ROADMAP 0.4。
- Android 實機對 TAK Server 與 ATAK 尚未驗證（AC-05）。
- 離線地圖與 ATAK 地圖來源匯入（ADR-021，ROADMAP 0.5，第一個功能程式碼）：
  - 新 Rust crate `core/nextak-mapdata`：解析 ATAK `customMapSource`（XYZ、TMS、QuadKey、`serverParts`）與 `customWmsMapSource`（EPSG:3857）；MBTiles 讀取中繼資料與寫入圖磚；PMTiles v3 檔頭；ZIP 地圖包與 Data Package 安全解壓（防路徑穿越）。錯誤只回傳錯誤碼。11 項單元測試（FFI 層另 2 項）。
  - App：底圖選單（內建 OpenFreeMap、匯入的 XML／MBTiles／PMTiles、下載產生的 MBTiles）、匯入檔案、離線地圖頁：下載目前畫面區域，畫質快速選項＋縮放範圍，即時圖磚數與容量估計，暫停、續傳（重開 App 後也可）、刪除。OpenFreeMap 依其條款限量（3,000 張、50 MB、4 連線、User-Agent）；OSM 官方與 Google 圖源禁止離線下載。
  - 介面語言基礎（ADR-017 部分）：`flutter_localizations`＋ARB（英文、繁中），原型寫死字串移入 ARB，語言跟隨系統。
  - 新增 PLATFORM-GAPS IOS-13、WIN-09；SETUP §1、§3、§4、§6、§7；TEST-PLAN AC-02 步驟；TAK-COMPATIBILITY M1、M3–M5 狀態。
- Android 實機尚未驗證（AC-02）。

### Changed
- 倉庫公開（2026-12-15）：新增根目錄 `SECURITY.md`（GitHub 私密漏洞回報）與 AGENTS.md §4A 公開內容規則；SETUP §2 改為 HTTPS clone。
- 傷患回報輸出不再加演習標示 `EX`（Mao 2026-12-14 決定）：CASUALTY-REPORT.md §6、§8，ADR-012，PRD §3.12，ROADMAP 1.2.5，SECURITY。
- CI：iOS 建置不在 PR 上執行，改為推送 `main` 與手動執行時才跑（GitHub macOS runner 常排不到）。
- 位置 CoT 的 `<contact>` 加上 `endpoint="*:-1:stcp"`（經伺服器串流聯絡），修正 ATAK 私訊回覆送不到 NexTAK 的推測原因。
- 全專案改為 GPL-3.0-or-later 開源（ADR-014，取代 ADR-005 與 ADR-009 專有授權）：`LICENSE` 換成 GPLv3 全文，新增 `NOTICE.md`（著作權、商標），Cargo `license` 改 `GPL-3.0-or-later`；AGENTS.md §4 授權規則。ADR-004 重評後維持。新增 PLATFORM-GAPS IOS-08（App Store 與 GPL 衝突）、SETUP §7.1 第三方元件表與 §7.2 發布義務、ROADMAP 0.10 與新風險、PRD 商業模式。
- 全文件方向檢查（2026-12-14）：ROADMAP 新增「目前方向」對照表，更新 0.2、0.3、0.4、0.6.1 狀態與兩項風險；README 補上 COMMS、MESHTASTIC、CASUALTY-REPORT 連結與開發狀態；AGENTS.md §1 補讀文件清單；修正 PRD §3.6、§3.12、§8，ARCHITECTURE §4.5（人員不帶樓層），MESHTASTIC §1，CASUALTY-REPORT §1，TAK-COMPATIBILITY 室內限制（#15 已通過），ADR-008、ADR-010、ADR-014 §3 的過時敘述；SETUP §1 TAK 測試床狀態與 §5 的 8090 說明（實為 TLS 串流）；方向表加入 ADR-016 與「不依國家法規鎖定、只顯示提示語」原則，MESHTASTIC §7 區域設定改為不限國家。

### Added
- 座標格式與前往座標（ROADMAP 1.9）：地圖左下顯示準星座標，可選十進位度、度分、度分秒、MGRS、UTM、TWD97（二度分帶）；點一下列出所有格式可複製、改顯示格式；「更多」→「前往座標」輸入任一格式（自動判斷）後移動地圖並可在該處放標記；點選隊友也顯示其座標。換算在 Rust 核心，與獨立大地測量程式庫比對誤差小於 0.2 公尺（AC-38）。
- 影像設計補充（ADR-020，Mao 2026-12-14）：IP 攝影機 RTSP 播放並釘在地圖、分享給全隊；支援 TAK ICU、OpenTAK ICU 手機推播（內建接收端或中繼收流、解析 TAK 影像 CoT 與影像清單、點擊播放）。WATCH-WEB-VIDEO §4.1、§4.3，PRD §3.16，ROADMAP 4.1，TEST-PLAN AC-28，TAK-COMPATIBILITY #33。只有文件。
- 可選的內建雲端場次伺服器、訂閱方案、手錶、網頁指揮所、即時影像的設計（ADR-018、ADR-019、ADR-020，提議）：新增 `docs/CLOUD.md`（場次模型與三狀態、免帳號 QR 加入、端對端加密與金鑰輪替、陣營隔離每陣營一把金鑰且主辦方看全部、每場次選「NexTAK 加密」或「TAK 相容」讓 ATAK 匯入 Data Package 加入、不做聯邦、雲端放日本、付費方式延後）與 `docs/WATCH-WEB-VIDEO.md`（Wear OS 優先的手錶、網頁指揮所、手機與無人機影像（App 內建 RTMP 接收，不用 DJI SDK）、車機延後）。同步 PRD §1.3、§3.10、§3.14–§3.16、§9、§10，ARCHITECTURE §5、§5A，ROADMAP 方向表、2.5、2.6、3.1–3.3、4.1、4.2、Phase 5 與風險，SECURITY，TEST-PLAN AC-24–AC-28，TAK-COMPATIBILITY #31、#32，PLATFORM-GAPS IOS-12、WIN-06、WIN-07、WIN-08、WEB-01、WEB-03、WEB-04；TAK-COMPATIBILITY #13 聯邦改為不做，SETUP §1、§5.4、§7，AGENTS.md §1、README。全部排在 Phase 0.4–0.6 通過之後。只有文件，尚無程式碼。
- Reticulum 網路戳記：RNS 1.6.2（2026-12-02）起預設強制網路戳記，LXMF-rs 尚未支援，列為 COMMS §11 第 10 點與 ROADMAP 2.3.1 第一個測項；Mao 決定不等 LXMF-rs、由 NexTAK 自行實作（ROADMAP 2.3.1a），並新增 TEST-PLAN AC-23「功能等於或優於官方實作且可互通」驗收。只有文件，尚無程式碼。
- 介面語言設計（ADR-017，提議）：整個 App 可切換英文與繁體中文，預設跟隨系統、即時切換；Flutter 用 `flutter_localizations`＋ARB，Rust 核心不輸出使用者文字；MIST、9-Line、可讀文字副本、APRS 副本固定英文縮寫，只有接收端顯示在地化；法規提示語中英兩版。PRD §3.13、ARCHITECTURE §1 與 §4.9、ROADMAP 0.12 與方向表、TEST-PLAN AC-22、CASUALTY-REPORT、COMMS §8.5、AGENTS.md §7；列出原型中寫死的字串。只有文件，尚無程式碼。
- 類比對講機傳輸的設計（ADR-016，提議）：`docs/COMMS.md` §8。支援內建藍牙 KISS TNC 的對講機（BTECH UV-PRO 等）與以音源線接一般對講機的 1200 bps 軟體數據機（Hammer 式），APRS 雙向轉成地圖聯絡人；不是 Mesh 後端，可與 Mesh 同時啟用；TAK 資料（可選加密）與 APRS 可讀文字副本分開開關；依 Mao 原則所有無線電設定不依國家法規設限，只顯示提示語。同步 PRD §3.5、ARCHITECTURE §4.8、TAK-COMPATIBILITY #28–#30、ROADMAP 2.4、TEST-PLAN AC-21、PLATFORM-GAPS IOS-11、SECURITY、SETUP §5.3、§8。只有文件，尚無程式碼。
- Mesh 後端三選一與通訊架構的設計（ADR-015，提議）：新增 `docs/COMMS.md`。Meshtastic、MeshCore、Reticulum 一次只啟用一種；三者都能和原生 App 使用者互傳，TAK 資料是天然隔離層，每個後端可逐項開啟「可讀文字副本」（預設關閉）；三者共用 TAKPacketV2 編碼；Reticulum 直接做成進階設定：四類介面（LoRa、區網、遠端 TCP、序列／KISS；光纖、網路線、HaLow 等由外部硬體轉成 IP）、主要／備援／只收不發排序、SF／CR／BW 全欄位與空中時間試算、每則大小上限分級、中繼角色（手機預設終端、電腦預設中繼或閘道）、網段名稱與密碼；通訊設定 QR 任何成員都能分享、不分主從；Reticulum 只用獨立 Rust 實作（官方 Python 實作的授權與 GPL 不相容，不打包），AGENTS.md §4 新增 Reticulum 例外規則。同步更新 MESHTASTIC.md、ADR-013、PRD §3.5–§3.6、ARCHITECTURE §4.3 與新 §4.8、TAK-COMPATIBILITY #25–#27、ROADMAP 0.6.6 與 Phase 2.1–2.3、TEST-PLAN AC-18–AC-20、PLATFORM-GAPS IOS-09、IOS-10、WIN-01、SECURITY、SETUP §5.2、§7、§8。只有文件，尚無程式碼。
- 內建 Meshtastic 的設計（ADR-013，提議）：`docs/MESHTASTIC.md`、PRD §3.6、ARCHITECTURE §4.3 與 §4.7、TAK-COMPATIBILITY #20–#24、ROADMAP 0.6 分項、TEST-PLAN AC-04 改寫與 AC-17、PLATFORM-GAPS IOS-07 與 WIN-01、SECURITY Mesh 頻道金鑰、SETUP §5.1 測試環境計畫。NexTAK 直接連電台，不需 Meshtastic App 或 ATAK 外掛；與「Meshtastic＋外掛或 TAK 模組＋ATAK」互通 V1／V2 TAK 封包；可掃 Meshtastic 頻道 QR 加入；Meshtastic 的 protobuf、TAKPacket-SDK 與 V2 字典（GPL-3.0）在專案開源後直接使用：A 階段直接用官方程式碼測試，B 階段再寫 Rust 自有實作並以位元組比對驗證；V2 壓縮字典（無法改寫）的處理方案：App Store 版首次使用時下載字典，沒有字典時未壓縮送出；暫不聯絡上游。只有文件，尚無程式碼。
- 首次 TAK 實機互通測試（2026-12-14）：`cot_smoke` 以 TLS 連官方 TAK Server（8089、8090），位置 CoT 與 ATAK-CIV 雙向通過，記錄於 `docs/TAK-COMPATIBILITY.md` §4；其後標記（新增、移動、刪除）與群組聊天亦雙向通過。
- 第一個去識別化實機樣本 `tests/fixtures/atak/geochat-all-chat-rooms.sanitized.cot.xml` 與對應解碼測試。
- 室內模式與多樓層平面圖的設計（ADR-011，提議）：PRD §3.11、ARCHITECTURE §4.5、TAK-COMPATIBILITY #16 與 M6、ROADMAP Phase 1、TEST-PLAN AC-15、PLATFORM-GAPS WIN-05、SECURITY 平面圖保護；人員不標示樓層（自動與手動皆不做），樓層只用於標記、繪圖、任務。只有文件，尚無程式碼。
- 傷患回報（MIST 與 9-Line MEDEVAC 快速填寫表）的設計（ADR-012，提議）：`docs/CASUALTY-REPORT.md`、PRD §3.12、ARCHITECTURE §4.6、TAK-COMPATIBILITY #17–#19、ROADMAP 1.2、TEST-PLAN AC-16、SECURITY 傷患資料。圖示點選填寫、輸出英文標準文字、Mesh 精簡格式每則 ≤ 200 位元組；ATAK MEDEVAC CoT 依實機錄製實作。只有文件，尚無程式碼。
- Rust 核心 workspace（`core/`）：`nextak-model` 位置回報模型、`nextak-tak` CoT XML 編解碼（未知 detail 原樣保留）與模型映射、`nextak-ffi` Flutter 綁定；12 項單元測試。
- Flutter App（`apps/nextak/`，Android、iOS、Windows）：MapLibre 地圖、CoT 往返測試按鈕、widget 測試、Dart↔Rust 綁定測試、裝置上的 integration test。
- `cot_smoke` 冒煙測試工具：以 TCP 向 TAK 相容伺服器收發 CoT；支援 8089 TLS ＋ 用戶端 `.p12`（`--cert`、`--ca`），CI 產出 Windows 版 `cot_smoke.exe`；`--raw`、`--chat`、`--marker`、`--dm`、`--stale`、`--duration`、`--listen-only`、`--nextak-detail` 互通測試選項（實驗性）。
- GitHub Actions CI：Rust、Flutter 測試與 Android、Windows、iOS 建置。
- TAK 測試床步驟（`services/testbed/README.md`）、ADR-010、PLATFORM-GAPS WIN-04。
- 倉庫目錄骨架：`apps/`、`core/`、`services/`、`packages/`、`adapters/`、`tests/`、`docs/`、`tools/`。
- `.gitignore`：Flutter、Rust、Android、iOS、Windows，並排除金鑰、憑證、Data Package、真實位置資料與離線圖資。
- `AGENTS.md` 開發規則，含設置文件同步規則。
- `LICENSE`：專有授權（ADR-009；已由 ADR-014 改為 GPL-3.0-or-later）。
- 文件：SETUP、PLATFORM-GAPS、PRD、ARCHITECTURE、TAK-COMPATIBILITY、SECURITY、ROADMAP、DECISIONS、TEST-PLAN。
