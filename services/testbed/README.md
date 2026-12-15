# TAK 測試床（Phase 0.3）

目的：用官方 TAK Server 與 ATAK-CIV 實機，驗證 NexTAK 的 CoT 互通（ROADMAP 0.3、0.4；AC-05）。
狀態：**改用產品負責人既有的 TAK Server（§3A）。2026-12-14 已通過 T1～T4、T7（位置 CoT 雙向，8089 與 8090 TLS），結果見 `docs/TAK-COMPATIBILITY.md` §4；T5、T6 與標記、聊天尚未測**。架設完成後把結果寫進 `docs/SETUP.md` §5 與 `docs/TAK-COMPATIBILITY.md` §4。

> 授權（ADR-014）：NexTAK 已改為 GPL-3.0-or-later，TAK Server（GPLv3）的設定範本、腳本與 Docker 設定可以放進本目錄，須保留原著作權聲明並記入 `docs/SETUP.md` §7。
> 憑證、金鑰、密碼與資料包仍**禁止提交**（`docs/SECURITY.md` §1）。

## 1. 架構

```
┌──────────────┐      8089 TLS（正式）        ┌──────────────────────┐
│ ATAK-CIV 手機 │ ───────────────────────────▶ │ 官方 TAK Server 5.x  │
└──────────────┘                              │ （Docker，測試機）    │
┌──────────────┐  8087 明文 TCP（僅測試網路）  │                      │
│ NexTAK       │ ───────────────────────────▶ │ 8443 管理介面        │
│ cot_smoke 工具│                              │ 8446 憑證註冊        │
└──────────────┘                              └──────────────────────┘
```

- 第一步用明文 8087 驗證 CoT 格式互通（不牽涉憑證）。
- 第二步 NexTAK 以 8089 TLS ＋ 客戶端憑證連線（`cot_smoke --cert/--ca`，已對本機 OpenSSL 假伺服器驗證）。

## 2. 需要準備

| 項目 | 說明 |
|---|---|
| 測試機 | Linux（Ubuntu 22.04／24.04）或 macOS，4 核、8 GB RAM 以上，已裝 Docker ＋ Docker Compose |
| tak.gov 帳號 | 下載官方 TAK Server Docker 版（免費註冊） |
| Android 手機 | 安裝 ATAK-CIV（Google Play），與測試機在同一個網路 |
| 本倉庫 | 用 `cot_smoke` 工具與 NexTAK App 測試 |

## 3A. 使用既有的 TAK Server（目前採用）

產品負責人已有一台運作中的 TAK Server，Phase 0.3 先用它對測，不另外架設。需要的東西：

| 項目 | 說明 |
|---|---|
| 伺服器位址與埠 | 8089（TLS）必備；這台伺服器的 8090 也設定成 TLS 串流（ATAK 用的是 8090）。8087／8088 明文未開放，公網伺服器也不應為測試開放 |
| NexTAK 專用使用者憑證 | 在伺服器上另外產生一組（例如 `nextak-test`），匯出成資料包或 `.p12` ＋ truststore `.p12` |
| ATAK-CIV 手機 | 已連上同一台伺服器，作為對測的另一端 |

憑證檔與密碼只放在測試用電腦（倉庫以外的資料夾），不提交、不貼在聊天訊息。資料包 `.zip` 解開後通常有：使用者 `.p12`、truststore `.p12`（伺服器 CA）、`*.pref`（內含伺服器位址與埠）。

### 連線限制

雲端開發環境與 Claude 桌面版的隔離 Linux 環境都只能連特定網站，連不到測試伺服器。實際連線測試要在測試者的 Windows 電腦上執行 `cot_smoke.exe`（可由 Claude 透過 Remote Control 代為執行）。

### 在 Windows 執行 cot_smoke（免安裝 Rust）

1. 到 GitHub Actions 最新一次 CI，下載 artifact `cot_smoke-windows-x64`，解開得到 `cot_smoke.exe`。
2. 在 PowerShell：

```powershell
$env:NEXTAK_CERT_PASS = Read-Host -AsSecureString "憑證密碼" | ConvertFrom-SecureString -AsPlainText
.\cot_smoke.exe <伺服器>:8089 NEXTAK-SMOKE 25.0 121.5 --cert C:\tak-test\nextak-test.p12 --ca C:\tak-test\truststore.p12
```

- truststore 密碼與使用者憑證不同時，另設 `NEXTAK_CA_PASS`。
- 伺服器憑證裡沒有你連線用的 IP 或名稱時，交握會出現 `NotValidForName`：改用 `--server-name <憑證上的名稱>`，或加 `--no-verify-hostname`（仍驗證 CA，只略過名稱比對）。
- 互通測試選項：`--raw` 印出收到事件的原始 XML（他人位置除外）；`--chat <文字>` 送一則 GeoChat 到 All Chat Rooms；`--marker` 放一個標記，60 秒後移動、120 秒後送出刪除。聊天與標記格式為實驗性，依實測結果修正。
- 進階選項：`--dm <uid> <呼號>`（搭配 `--chat` 改為私訊）、`--stale <秒>`、`--duration <秒>`（自動結束）、`--uid <值>`（固定 uid，讓 ATAK 私訊視窗跨次沿用）、`--listen-only`（只接收，當第二個接收端）、`--nextak-detail`（搭配 `--marker`，在標記加上 `__nextak` 自訂 detail；接收端會印出「完整保留」或「有變動」）。
- 明文埠測試：`.\cot_smoke.exe <伺服器>:8087 NEXTAK-SMOKE 25.0 121.5`（不加任何 TLS 選項）。

## 3B. 自行架設官方 TAK Server（Docker，備用）

1. 登入 tak.gov → Products → TAK Server，下載 `takserver-docker-<版本>-RELEASE-<n>.zip`（5.x），核對網站上的檢查碼。
2. 解壓到倉庫**以外**的目錄，例如 `~/tak-testbed/`。依壓縮檔內官方文件（TAK Server Configuration Guide 的 Docker 章節）建置 `takserver-db` 與 `takserver` 兩個映像並啟動。
   - 社群也有自動化腳本（例如 GitHub `Cloud-RF/tak-server`，MIT 授權），會完成資料庫、設定與憑證產生；可選用，但同樣放在倉庫外執行。
3. 產生測試用 CA、伺服器憑證、管理員憑證（`admin`）與兩組使用者憑證（`atak-test`、`nextak-test`）。**所有憑證只留在測試機，不提交**（`.gitignore` 已排除 `*.p12`、`**/certs/`）。
4. 用瀏覽器匯入 `admin.p12`，開 `https://<測試機>:8443` 確認管理介面可登入。
5. 在 `CoreConfig.xml` 的 `<network>` 中開一個明文 TCP 輸入（僅限測試網路）：
   `<input _name="stdtcp" protocol="tcp" port="8087"/>`，重新啟動 TAK Server。
6. 防火牆只對測試網路開放：8087、8089、8443、8446。

## 4. 驗證步驟

| # | 步驟 | 預期結果 |
|---|---|---|
| T1 | ATAK 匯入 `atak-test` 憑證，以 8089 SSL 連上伺服器 | ATAK 顯示連線成功（綠燈） |
| T2 | 在 `core/` 執行 `cargo run -p nextak-tak --example cot_smoke -- <測試機>:8087 NEXTAK-SMOKE 25.0 121.5` | 工具每 5 秒送出位置 |
| T3 | 觀察 ATAK 地圖 | 出現呼號 `NEXTAK-SMOKE` 的友軍圖示，位置正確 |
| T4 | 在 ATAK 移動自己或放一個標記 | `cot_smoke` 印出 `← <呼號> [類型] uid @ 座標`，可正確解碼 |
| T5 | 停止 `cot_smoke` 一分鐘 | ATAK 上的圖示依 stale 時間變灰或消失 |
| T7 | 以 8089 TLS ＋ `nextak-test` 憑證重做 T2～T4（`--cert`、`--ca`） | 交握成功，收發結果與明文相同 |
| T8 | `cot_smoke ... --raw --chat "nextak test" --marker` 跑滿 130 秒 | ATAK 聊天室收到 `nextak test`；地圖出現 `NEXTAK-MARK`，60 秒後移動，120 秒後消失 |
| T9 | 同時在 ATAK 發聊天、放標記並刪除 | `cot_smoke` 印出 `remarks：<文字>` 與原始 XML，可比對 ATAK 實際格式 |
| T10 | `--chat "中文測試" --dm <ATAK uid> <ATAK 呼號>`，並由 ATAK 私訊回覆中文 | ATAK 收到私訊；`cot_smoke` 讀出中文內文 |
| T11 | `--stale 30 --duration 60` 後停止 | ATAK 上的 NexTAK 圖示在 stale 時間後變灰或消失 |
| T12 | 一個 `cot_smoke --nextak-detail --marker` 送出，另一個 `--listen-only --raw` 接收 | 接收端印出「__nextak：完整保留」 |
| T6 | 錄製 ATAK 送出的事件，去識別化後存入 `tests/fixtures/`（`*.sanitized.cot.xml`） | 作為之後的回歸測試資料 |

每一項結果（日期、TAK Server 版本、ATAK 版本、手機型號）寫入 `docs/TAK-COMPATIBILITY.md` §4。

## 5. 第二套伺服器（選用）

ROADMAP 0.3 也列了 OpenTAKServer，用來確認相容性不只對單一實作。它沒有官方 Docker 映像，安裝方式待 0.3 實作時評估；FreeTAKServer 有官方容器映像（GHCR），可作為替代。兩者都只作外部對測對象。

## 6. 清除

```bash
docker compose down -v   # 在 TAK Server 的解壓目錄執行，連同資料庫一併刪除
```

測試用憑證與錄製檔若不再需要，直接刪除，不要上傳。
