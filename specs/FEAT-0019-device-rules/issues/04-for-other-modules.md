# 04: 給別的模組：公開的 view、事件、跟著資產

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02；FEAT-0005 的票 01（outbox 和訂閱）。只動 smc-backend。

**What to build:** `compliance.pub_device_rule_set`、`compliance.pub_device_rule` 和授權；事件 `smc.compliance.device-rule-set-changed`；訂 `core` 的資產事件，讓規則集跟著資產換區域、併入。

## 不能動的

- 兩個 view 自己寫出 `app.zones` 的條件（DC-19）；只授權給 `connectivity` 的帳號。
- 事件的內容只有識別碼、布林和數字；規則的內容不進事件。
- 事件和改資料在同一個交易（FEAT-0005 的 outbox）。
- `core.pub_data_source` 多 `address_space_id` 是 `core` 的 migration，寫在這張票裡、放在 `core` 的資料夾。

## Backend

- [ ] AC-0019-42 誰讀得到 view：用 `connectivity` 的帳號、範圍放進全部區域，兩個 view 讀得到〈例子〉的規則集和十二條規則；範圍裡沒有那台設備的區域時一列都沒有；用 `vuln` 的帳號是 permission denied。
- [ ] AC-0019-43 view 的內容：`pub_device_rule_set` 有 `address_space_id`，就是那個資料來源設定的位址空間；`pub_device_rule` 有比對要用的每一欄和 `match_hash`；已經不在了的規則不在 `pub_device_rule` 裡。
- [ ] AC-0019-44 事件什麼時候發：`contentRevision` 變了的那一批發一個 `smc.compliance.device-rule-set-changed`（實體 `device-rule-set`），內容是 `assetId`、`zoneId`、`isCurrent`、`contentRevision`，沒有別的。同一個檔案再傳一次、只有名稱或被用到幾次變的批次，一個都不發。
- [ ] AC-0019-45 其他會發的時候：對不到變成對得到；兩份規則集換了哪一份是目前的（兩份各發一個）；規則集有了或沒了 `sourceGoneAt`。
- [ ] AC-0019-46 資產換區域：`smc.core.asset-zone-changed` 之後，規則集和它每一條規則的 `zoneId` 是新的區域，發一個事件。原本看得到它的人（範圍只有舊的區域）之後看不到。
- [ ] AC-0019-47 資產併入別台：`smc.core.asset-merged` 之後，規則集的 `assetId` 是併進去的那一台；那一台原本就有規則集時，照 `collectedAt` 重新決定哪一份是目前的。
- [ ] AC-0019-48 重複和順序：同一個資產事件收到兩次、兩個事件順序顛倒，結果和各收到一次、照順序一樣。資產退場（`smc.core.asset-lifecycle-changed`）之後規則集還在、內容沒變。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0019 smc-backend` 的輸出。
