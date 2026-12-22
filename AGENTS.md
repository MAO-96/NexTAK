# AGENTS.md — NexTAK 開發規則

本文件是所有開發者與 AI 開發代理（Claude、Codex 等）的共同規則。開始任何工作前必須讀完本文件與相關規格。

## 1. 開始前

1. 讀 `docs/PRD.md`、`docs/ARCHITECTURE.md`、`docs/DECISIONS.md`。
2. 涉及 TAK 互通時，讀 `docs/TAK-COMPATIBILITY.md`。
3. 涉及建置、工具、平台設定時，讀 `docs/SETUP.md` 與 `docs/PLATFORM-GAPS.md`。
4. 涉及 Mesh 或通訊時，讀 `docs/COMMS.md` 與 `docs/MESHTASTIC.md`；涉及傷患回報時，讀 `docs/CASUALTY-REPORT.md`；涉及雲端場次、伺服器或訂閱時，讀 `docs/CLOUD.md`；涉及手錶、網頁指揮所或影像時，讀 `docs/WATCH-WEB-VIDEO.md`；看進度讀 `docs/ROADMAP.md`。

## 2. 設置文件同步規則（強制）

**任何建置、環境、工具鏈、相依套件、簽署、權限、平台設定或伺服器設定的變更，必須在同一個變更（同一個 PR）內更新：**

- `docs/SETUP.md`：寫下新步驟、工具與版本、設定值，讓另一個人從零照著做能重現。
- `docs/PLATFORM-GAPS.md`：若 iOS 或 Windows 因此與 Android 行為不同或缺少功能，新增或更新一列。

沒有同步更新文件的 PR 不得合併。審查時以此為第一個檢查項目。

## 3. 平台優先順序

- **Android 為主要平台**，所有功能先在 Android 達到驗收標準。
- iOS、Windows 共用同一套核心，必須可建置與啟動；功能缺漏可以接受，但**每一項缺口都必須記錄**在 `docs/PLATFORM-GAPS.md`（缺什麼、原因、影響、是否有計畫補上）。
- 每項變更都要檢查三平台影響，並在 PR 說明中寫出。

## 4. 授權規則（GPL-3.0-or-later）

NexTAK 以 **GPL-3.0-or-later** 開源（`LICENSE`、`NOTICE.md`，依 `docs/DECISIONS.md` ADR-014）；唯一例外是 `services/nextak-room-server/`，採 **AGPL-3.0-or-later**（ADR-030）。App 與 `core/` 不得相依該目錄的程式。

- **第三方授權標示只放一個地方**（Mao 2026-12-15）：授權要求的第三方標示只列在 `NOTICE.md`「第三方元件」清單（元件名稱、版本、授權），以及 App 內的授權頁。README、說明文件、PR 與 commit 訊息不寫第三方元件的來源敘述。第三方檔案本身的著作權與授權標頭照授權要求保留。
- 某個功能改為 NexTAK 依公開協定規格自行撰寫的版本、不再含該元件後，就從 `NOTICE.md` 清單移除。
- 新增或移除第三方元件時，同時更新 `NOTICE.md` 清單與 `docs/SETUP.md` §7（版本與建置用）。
- **iOS**：含第三方 GPL 元件的功能不得進入 iOS 建置（App Store 與 GPL 衝突，見 ADR-014 §3、`docs/PLATFORM-GAPS.md` IOS-08）；iOS 版改用 NexTAK 自有元件。以 cargo feature 或平台條件排除，並在 PR 說明寫出。
- **Reticulum**（ADR-015，`docs/COMMS.md` §7.2）：Reticulum、LXMF 官方 Python 實作採 Reticulum License，Sideband 採 CC BY-NC-SA，與 GPL 不相容，不得加為相依或打包進 App。NexTAK 的 Reticulum 功能使用獨立的 Rust 實作（見 SETUP §7），以互通測試驗證。Python `rnsd` 只能在測試機上做互通對測。
- 新增相依套件時，在 `docs/SETUP.md` §7 記錄名稱、版本、授權。**禁止 GPL-2.0-only**（與 GPLv3 不相容）；AGPL、閉源或只有二進位的函式庫需產品負責人核准；其餘相容授權見 ADR-014 §4。
- 外部貢獻須簽 CLA（ADR-014 §6，待確認後啟用）。
- 衍生版本不得使用 NexTAK 名稱與標誌（`NOTICE.md`）；只能稱「TAK 相容」，不得自稱官方 TAK 產品。
- TAK 相容項目以實機錄製與 `docs/TAK-COMPATIBILITY.md` 實測結果為準。
- 圖資下載、快取、匯出必須符合來源授權。不得對 `tile.openstreetmap.org` 或 Google 圖磚做離線批次下載。

## 4A. 公開內容規則

倉庫是公開的，所有文件都會被外部讀到。

- 文件只寫 NexTAK 自己的需求、設計與決策；不寫其他產品的功能對照、價格比較或設計來源說明；這類研究紀錄不進倉庫。
- 互通與授權所需的事實照常記錄：TAK 協定、ATAK、Meshtastic 等互通對象，以及授權條款要求的著作權與來源標示（§4、`docs/SETUP.md` §7）。
- 不寫私人資訊：個人電子郵件、自有伺服器的公網 IP 或網域、帳號，一律用 `203.0.113.x`、`example.com` 等保留值代替。

## 5. 安全規則

- 禁止提交測試金鑰、憑證、`.p12`、Data Package、真實使用者位置或任何敏感資料。
- 測試用封包必須先去識別化（座標平移或替換、uid 與 callsign 改寫）後才能放進 `tests/fixtures/`。
- 涉及安全、權限、加密、資料隔離的修改須額外人工審查，PR 標記 `security`。

## 6. 工作方式

- 每項工作一個獨立任務與分支，不直接推送 `main`。
- 每項功能附帶適當測試。
- 不自行變更產品需求；需求疑問記錄並詢問產品負責人。
- **不將未驗證功能標示為完成。** 驗收以可重現的測試結果為準，不以 UI 完成或程式碼存在為準。
- 記錄技術選型與變更原因：重要決策新增一筆 ADR 到 `docs/DECISIONS.md`。
- 重大架構變更須由產品負責人確認。
- 更新 `CHANGELOG.md` 的 Unreleased 段落。
- TAK 相容項目完成實測後，更新 `docs/TAK-COMPATIBILITY.md` 的狀態與測試日期。

## 7. 模組邊界

- CoT 與 TAK 協定只出現在 `core/` 的 TAK 閘道 crate；其他模組使用 NexTAK 自有模型。
- Transport Adapter 只處理位元組與連線狀態，不解析 CoT。
- 地圖引擎與地圖物件分離：地圖物件模型不得依賴 MapLibre 型別。
- 權限判斷集中在 Rust 核心與伺服器，UI 不做唯一的權限檢查。
- 介面文字不得寫死：一律放進 `apps/nextak/lib/l10n/` 的 ARB，英文與繁體中文同時加；Rust 核心只回傳錯誤碼與資料，不產生使用者看得到的文字（ADR-017）。

## 8. 進度狀態

統一使用：Backlog → Ready → In Progress → Testing → Review → Done

## 9. 文件語言

文件以繁體中文撰寫；程式碼、識別碼、commit 訊息可用英文。
