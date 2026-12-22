# NexTAK

**Next Generation Tactical Awareness Kit**
*Any Device. Any Network. Anywhere.*

NexTAK 是獨立開發、跨平台、離線優先的態勢感知、地理資訊、智慧通訊與團隊協作平台。它與 TAK 生態系（ATAK、iTAK、WinTAK、TAK Server）在協定層雙向互通，但不是官方 TAK 客戶端。NexTAK 以 GPL-3.0-or-later 開源。

- 主要平台：**Android**。iOS 與 Windows 共用同一套核心，功能缺口記錄於 [docs/PLATFORM-GAPS.md](docs/PLATFORM-GAPS.md)。
- 地圖：MapLibre ＋ 開源圖資，可匯入 ATAK 地圖來源與圖資包，支援自選區域與縮放層級離線下載。
- 開發狀態：Phase 0（可行性驗證）。已有原型：Rust CoT 核心、Flutter App 骨架（三平台 CI 建置）、`cot_smoke` 測試工具；協定層已與官方 TAK Server 5.7 和 ATAK 雙向實測通過。正式功能尚未開始。

## 文件

| 文件 | 用途 |
|---|---|
| [AGENTS.md](AGENTS.md) | 開發規則（人與 AI 代理共同遵守） |
| [NOTICE.md](NOTICE.md) | 著作權、授權與商標聲明 |
| [docs/SETUP.md](docs/SETUP.md) | 建置環境、工具版本、簽署、測試床設定 |
| [docs/PLATFORM-GAPS.md](docs/PLATFORM-GAPS.md) | iOS、Windows 相對 Android 的功能缺口 |
| [docs/PRD.md](docs/PRD.md) | 產品需求 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 系統架構 |
| [docs/TAK-COMPATIBILITY.md](docs/TAK-COMPATIBILITY.md) | TAK 功能覆蓋矩陣與實測紀錄 |
| [docs/COMMS.md](docs/COMMS.md) | 通訊架構：Mesh 後端三選一、可讀文字副本、Reticulum 多實體層 |
| [docs/MESHTASTIC.md](docs/MESHTASTIC.md) | 內建 Meshtastic 設計 |
| [docs/CASUALTY-REPORT.md](docs/CASUALTY-REPORT.md) | 傷患回報（MIST、9-Line）快速填寫表 |
| [docs/CLOUD.md](docs/CLOUD.md) | 可選的官方雲端場次伺服器、端對端加密、訂閱方案 |
| [docs/WATCH-WEB-VIDEO.md](docs/WATCH-WEB-VIDEO.md) | 手錶、網頁指揮所、即時影像、車機 |
| [docs/SECURITY.md](docs/SECURITY.md) | 安全規格 |
| [docs/ROADMAP.md](docs/ROADMAP.md) | 開發路線 |
| [docs/DECISIONS.md](docs/DECISIONS.md) | 架構決策紀錄 |
| [docs/TEST-PLAN.md](docs/TEST-PLAN.md) | 測試與驗收 |
| [CHANGELOG.md](CHANGELOG.md) | 版本變更 |

## 目錄

| 目錄 | 內容 |
|---|---|
| `apps/` | Flutter App（Android、iOS、Windows） |
| `core/` | Rust 共用核心（模型、儲存、TAK 閘道、傳輸） |
| `adapters/` | 通訊媒介 Transport Adapter（Meshtastic 等） |
| `packages/` | 共用 Dart／Flutter 套件 |
| `services/` | 伺服器端服務與 TAK 測試床設定 |
| `tests/` | 整合與互通測試、去識別化封包 |
| `tools/` | 建置腳本、授權掃描、圖資工具 |
| `docs/` | 規格與設置文件 |

## 授權

NexTAK 是自由軟體，以 [GNU General Public License v3.0 或更新版本](LICENSE)（GPL-3.0-or-later）授權，著作權與商標聲明見 [NOTICE.md](NOTICE.md)，授權決策見 [ADR-014](docs/DECISIONS.md)。房間伺服器 `services/nextak-room-server/` 採 AGPL-3.0-or-later（ADR-030）。

- 第三方元件依其各自授權，清單見 [NOTICE.md](NOTICE.md)。
- 「NexTAK」名稱與標誌不在 GPL 授權範圍內，衍生版本不得使用。
- 「TAK」、「ATAK」、「iTAK」、「WinTAK」為其各自權利人之名稱，NexTAK 僅描述為「TAK 相容」。
- iOS 版本因 App Store 條款與 GPL 衝突，可能缺少部分功能，見 [docs/PLATFORM-GAPS.md](docs/PLATFORM-GAPS.md) IOS-08。
