# NexTAK 房間伺服器（ROOM-SERVER）

- 狀態：伺服器與用戶端連線程式已完成並通過主機測試；App 介面尚未接上（ADR-030、ROADMAP 2.7）。
- 程式：`services/nextak-room-server/`（AGPL-3.0-or-later）、`core/nextak-room/`（線上格式與用戶端，GPL-3.0-or-later）。
- 架設步驟：SETUP §5.9。

## 1. 用途

一個「房間」是一場活動的共享空間：有名稱、人數上限、狀態與一到八個陣營。玩家拿到入場資格後連線，只看得到自己陣營與主辦方；主辦方看得到全部。

房間採一般傳輸加密（TLS），**伺服器讀得到轉送中的內容**。端對端加密場次（CLOUD.md §5）是另一種場次，尚未實作；伺服器不解析 `data`，之後可沿用同一協定承載密文。

## 2. 兩個介面

| 介面 | 預設位址 | 給誰 | 驗證 |
|---|---|---|---|
| 玩家介面 | `127.0.0.1:8470` | 手機，經反向代理以 TLS 443 對外 | 每人一組入場資格 |
| 管理介面 | `127.0.0.1:8471` | 決定誰能入場的上層服務或自架者的腳本 | 固定管理權杖（至少 32 字元） |

管理介面不可對外開放。誰能入場（收費、報名、一次性代碼等）由上層決定，房間伺服器只負責發給資格與執行隔離；上層只透過管理介面使用，不連結伺服器程式碼。

## 3. 管理介面

所有請求帶 `Authorization: Bearer <管理權杖>`，內容為 JSON。錯誤回應為 `{"code": "…"}`。

| 方法與路徑 | 內容 | 說明 |
|---|---|---|
| `POST /v1/rooms` | `{name, capacity, factions: [{id, name}]}` | 建立房間，初始為 `standby`。回傳 201 與房間現況 |
| `GET /v1/rooms`、`GET /v1/rooms/{room}` | — | 房間現況：`id, name, state, capacity, factions, players, players_online`。`players` 是已入場人數（含暫時斷線） |
| `PATCH /v1/rooms/{room}` | `{name?, capacity?, state?}` | `state` 為 `standby`、`active`、`ended`。`ended` 不能復原，並立即中斷所有連線 |
| `DELETE /v1/rooms/{room}` | — | 刪除房間與所有成員資料，回傳 204 |
| `GET /v1/rooms/{room}/members` | — | 成員清單：`id, name, role, faction, online` |
| `POST /v1/rooms/{room}/members` | `{name, role, faction?, ref?}` | 發給入場資格，回傳 201 與 `{member, credential}`。`role` 為 `player` 或 `organizer`；省略 `faction` 即待分配 |
| `DELETE /v1/rooms/{room}/members/{member}` | — | 移出房間，資格立即失效，回傳 204 |
| `POST /v1/rooms/{room}/assign` | `[{member, faction}]` | 分陣營或換邊，`faction` 為 `null` 即改回待分配。全部成功或全部不變 |

- `credential` 只在發給時回傳一次，資料庫只存 SHA-256。
- `ref` 是上層自己的代號（例如一筆入場紀錄）。以相同 `ref` 重送會回傳同一名成員並**換發新資格**：人數不會重複計算，舊資格立即失效。用於回應遺失後重試，或玩家換手機。上層不可對同一個 `ref` 同時送出兩個請求後都採用，只有最後一次的資格有效。
- 人數上限只計玩家，檢查與新增在同一把鎖內完成，同時入場不會超收。
- 狀態碼：400 `BAD_REQUEST`／`FACTION_UNKNOWN`、401 `UNAUTHORIZED`、404 `ROOM_NOT_FOUND`／`MEMBER_NOT_FOUND`、409 `ROOM_FULL`、410 `ROOM_ENDED`、500 `INTERNAL`。

## 4. 玩家介面

`GET /v1/connect` 升級為 WebSocket，帶 `Authorization: Bearer <入場資格>`。資格無效回 401、房間已結束回 410，兩者重試都不會成功。同一資格只允許一條連線，新的取代舊的。

每個文字訊框是一個 JSON 物件，格式定義在 `core/nextak-room/src/wire.rs`，單則上限 64 KiB。

**伺服器 → 用戶端**

| `op` | 意義與用戶端該做的事 |
|---|---|
| `hello` | 每次連線的第一則。清除先前的成員與內容，記下 `epoch`；接著會收到看得到的成員與保留內容 |
| `member` | 成員新增或變更 |
| `gone` | 成員不再看得到，移除其位置與所有內容 |
| `faction` | 自己換了陣營。清除先前收到的**全部**成員與內容，改用新的 `epoch`，並重送自己的位置 |
| `state` | 房間狀態改變 |
| `msg` | 轉送的內容。`from` 由伺服器填寫，用戶端應以它判斷寄件者，不採信內容自稱的身分 |
| `error` | 上一則未被接受，連線保留 |
| `bye` | 即將關閉。`REMOVED`、`ROOM_ENDED` 不應重連；`TOO_SLOW` 可重連；`REPLACED` 表示已在別處連線，不應自動重連 |

**用戶端 → 伺服器**：`send`，欄位為 `epoch`、`to`、`key`、`ttl_s`、`data`。

- `to.scope`：`faction`（玩家只能送自己的陣營；待分配時只有主辦方收到）、`member`、`organizers`、`room`（只有主辦方）。主辦方一律另外收到一份，**包含玩家之間的私訊**，App 必須讓玩家知道。
- `key`＋`ttl_s`：伺服器在記憶體保留該內容，供晚到或重連的人取得；同寄件者同 `key` 以新蓋舊。`ttl_s` 為 0 則不保留並清除舊的（例如刪除標記）。
- `epoch` 與目前不符時回 `STALE_FACTION` 並丟棄，避免換邊瞬間把給舊隊友的話送進新陣營。

## 5. 隔離保證

以下由伺服器執行，並有自動測試（`src/hub_tests.rs`）：

1. 玩家收不到其他陣營的成員資料、位置與訊息，也不能送過去。
2. 換邊的操作回傳後，該玩家不會再收到舊陣營的新內容；已排隊但尚未送出的也一併丟棄。已經送達手機的內容無法收回，由 App 依 `faction` 清除。
3. 換邊的人先前留在舊陣營的內容不會帶進新陣營。
4. 被移出的人與已結束的房間，資格立即失效。

## 6. 資料與限制

- 寫入磁碟（SQLite）：房間設定、成員呼號、角色、陣營、`ref`、資格雜湊。**位置、訊息與標記只在記憶體**，重新啟動即消失。
- 結束的房間保留 7 天後自動刪除，可用 `NEXTAK_ROOM_KEEP_DAYS` 調整。
- 每名成員：瞬間最多 200 則、之後每秒 20 則；保留內容最多 256 筆、共 1 MiB。
- 接收太慢（累積 4,000 則或 4 MiB）會被中斷，重連即取得最新內容。
- 目前是單一程序，不支援多台分散。尚未做大量人數的壓力測試。
- ATAK 等 TAK 用戶端尚不能加入房間（ROADMAP 2.6）。

## 7. App 怎麼使用房間

App 把房間當成另一種 TAK 連線，因此地圖上的隊友、聊天、標記、圖形、路線、演練與緊急警報在房間裡都能用。同一時間只能連房間或 TAK Server 其中一個；Mesh 不受影響。

- **內容**：`data` 是一則 CoT XML（單則上限 60 KiB）。伺服器不解讀。
- **身分**：在房間裡的 uid 是 `NXR-<成員代碼>-<陣營序號>`，待分配時序號為 `x`；換陣營就換 uid。裝置原本的 uid 不會送進房間。
- **核對寄件者**：收到的內容必須和伺服器填寫的 `from` 相符，冒用他人身分的內容直接丟棄。
- **只送目前身分建立的內容**：先前在別處或別的陣營建立的標記、圖形與路線留在自己手機，不會自動送進目前的陣營。
- **收件範圍**：玩家的內容送給自己的陣營，私訊送給指定成員。主辦方的內容送給全場，但自己的位置只給其他主辦方。
- **換陣營**：立即清除隊友、隊友軌跡、收到的圖形與聊天紀錄。
- **斷線**：自動重連。資格失效、被移出、房間結束或資格轉到另一支手機時停止重連，並顯示原因。

### 入場 QR Code

內容是 `https://<發碼服務>/j#<入場碼>`。入場碼放在 `#` 之後，用瀏覽器開啟時不會送到伺服器。App 只接受 `https://`（本機測試可用 `http://127.0.0.1`），並以下列請求換取入場資格：

```http
POST https://<發碼服務>/v1/redeem
Content-Type: application/json

{"code": "<入場碼>", "device": "<這支手機的隨機秘密>", "callsign": "WOLF"}
```

```json
{"room_url": "https://room.example.com", "credential": "<入場資格>", "session": "早場", "venue": "測試場地"}
```

`device` 只用來讓同一支手機在網路中斷後重試同一張碼。錯誤以 `{"code": "..."}` 回覆：`CODE_INVALID`、`CODE_USED`、`ROOM_FULL`、`ROOM_ENDED`。自架者可依此格式自行製作發碼服務。

入場資格與 `device` 存在系統的安全儲存區；場次名稱與呼號存在 `room/room.json`，「清除本機資料」會一併清除。
