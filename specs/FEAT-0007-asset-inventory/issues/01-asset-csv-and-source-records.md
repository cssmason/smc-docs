# 01: 資產的 CSV 和來源紀錄

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0006 的票 02（一批資料走的路）和票 03（上傳）；FEAT-0002 的票 03（位址空間）。只動 smc-backend。

**What to build:** 第一個真的連接器。平台管理者登錄一個資產的來源、上傳它匯出的 CSV，每一列變成 `core.asset_source_record` 的一筆：來源說的原樣留著，對應後的欄位整理成同一種寫法。這張票只到來源紀錄為止，還沒有資產；它實作 FEAT-0006 定的兩個介面，讓那條路第一次有真的資料走過。

## 不能動的

- 契約不改。`addressSpaceId` 已經在 `NewDataSource`、`DataSourcePatch`、`DataSource` 裡。
- 連接器是純的轉換：不碰資料庫、不連外面。欄位和整理的規則照 `spec.md`〈資產的 CSV〉的表。
- 來源欄位照 DC-113；內容沒變時只動 `last_seen_at` 和 `ingest_run_id`（DC-115）。
- 來源紀錄不屬於任何區域，也不出現在任何 API 的回應裡（票 04 才透過資產讀它）。
- 位址用 `core` 的 `IpAddress` 讀，不自己寫解析。
- FEAT-0006 的兩個介面如果不夠用，停下來說明要改什麼：改的是 `core` 那一個地方，不在這張票繞過去。

## Backend

- [ ] AC-0007-01 `listConnectors` 多一個 `asset-csv`：產生 `asset` 的紀錄、收上傳、可以對應的欄位照 spec 的表，只有 `recordKey` 是必要的。
- [ ] AC-0007-02 資料來源的 `addressSpaceId`：登錄和修改時可以給，回應帶得出來；不存在回 422 `data-source.address-space-not-found` 而且沒有留下資料；沒給就是預設的位址空間；修改時帶 `null` 改回預設的。
- [ ] AC-0007-03 上傳一份 CSV、放行、批次結束之後，每一列是 `core.asset_source_record` 的一筆：來源欄位照 DC-113（鍵是 `recordKey` 的值），對應後的欄位照 spec 的表；`raw` 是那一列的原樣，包含沒有對應到的欄位。
- [ ] AC-0007-04 整理：序號變大寫；兩種 UUID 有沒有連字號、大括號都變成標準的小寫寫法；MAC 不管原本用什麼分隔都變成小寫、冒號分隔；完整的網域名稱變小寫、去掉最後的點；`hostname` 裡有點時第一段是主機名稱，`fqdn` 沒給時整個值當成完整的網域名稱；`addresses` 和 `macs` 用分號或空白隔開的每一個都讀得到，第一個位址是主要位址。
- [ ] AC-0007-05 拒絕：沒有鍵是 `missing-field`；名稱、識別碼、位址一個都沒有是 `missing-field`；位址、MAC、UUID、`updatedAt` 讀不成是 `invalid-format`；超過長度是 `over-limit`。被拒絕的那一列沒有變成來源紀錄，查得到是第幾列、哪個欄位；`detail` 裡沒有那一列的內容。
- [ ] AC-0007-06 同樣的內容再上傳一次：批次的「沒變」等於筆數，來源紀錄的 `updated_at` 和 `version` 沒動，`last_seen_at` 和 `ingest_run_id` 更新了。改了一列的一個欄位再上傳：那一筆算「修改」，`version` 加一。
- [ ] AC-0007-07 完整清單：這次沒出現的來源紀錄記下 `source_gone_at`，沒有被刪；下一次又出現時 `source_gone_at` 清掉。不是完整清單的批次不動沒出現的紀錄。
- [ ] AC-0007-08 預覽的新增、修改、沒變、不再回報四個數字，和放行之後批次記下的一樣。被擋下、取消、失敗的批次沒有留下任何來源紀錄，也沒有紀錄被標成不再回報。
- [ ] AC-0007-09 別的模組的資料庫帳號讀不到 `core.asset_source_record`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0007 smc-backend` 的輸出。
- 連接器和寫入的一側各在哪個檔案；FEAT-0006 的兩個介面有沒有因為這張票改過，改了什麼。
- 測試用的 CSV 只用保留位址（`AGENTS.md` 底線 7）和編出來的序號、主機名稱。
