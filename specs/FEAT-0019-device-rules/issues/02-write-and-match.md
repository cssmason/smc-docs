# 02: 寫入：規則集、整台換新、對到資產

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01；FEAT-0007 的票 06（`core` 找資產的兩個函數）。只動 smc-backend。

**What to build:** 連接器寫入的那一側：兩張表和它們的 migration、算預覽的數字、寫進來源紀錄、一批裡沒出現的規則、規則集的數字、對到資產、收到時「比現有的舊」那一步。讀的操作在票 03：這一張的測試先用它需要的最少的讀法（可以和票 03 一起做）。

## 不能動的

- 一批裡有任何一列被拒絕的那一台，這一次不把沒出現的規則記成不在了。
- 記下 `source_gone_at` 的那一步在寫完整批之後、同一個交易裡。
- 沒出現的規則是記下 `source_gone_at`，不刪（DC-117）。
- `collectedAt`、`hitCount`、`lastHitAt` 不在 `raw` 裡，不算內容變了。
- 規則集換區域是改規則集那一列，規則的區域由外鍵帶下去；不自己一條一條改。

## Backend

- [ ] AC-0019-16 第一次：上傳〈例子〉的十二列，預覽 `newCount` 是 12、其他都是 0；放行之後有一份規則集，`deviceName` 是 `fw-edge-01`，規則 12 條、允許 11、拒絕 1、其他 0、關著的 1、會拿去比的 10、有讀不出來的 2、不在了的 0，`contentRevision` 是 1，`deviceZones` 是 `dmz`（1、3）、`trust`（4、3）、`untrust`（3、2）。
- [ ] AC-0019-17 同一個檔案再傳一次：預覽 `unchangedCount` 是 12；放行之後 `contentRevision` 還是 1，每一條規則的 `id` 沒變、`lastSeenAt` 變晚了，outbox 沒有多事件。
- [ ] AC-0019-18 規則的內容變了：隔天的檔案裡 `r-105` 的服務改成 `tcp/3389;tcp/22`，其他一樣（`collectedAt` 都晚一天）。預覽 `changedCount` 是 1、`unchangedCount` 是 11；放行之後 `r-105` 的服務是 tcp/22、tcp/3389，`id` 沒變，`contentRevision` 是 2，規則集的 `collectedAt` 是新的。
- [ ] AC-0019-19 只有顯示的東西變了：`r-104` 換到第 2 條、改了名稱和註解，其他一樣。它算進 `changedCount`，讀回來是新的位置和名稱；`contentRevision` 不變，outbox 沒有多事件。只有 `hitCount` 變的那一條算進 `unchangedCount`，讀回來是新的數字。
- [ ] AC-0019-20 少了一條：檔案沒有 `r-110`。預覽 `goneCount` 是 1；放行之後 `r-110` 有 `sourceGoneAt`，規則集的規則是 11 條、不在了的 1 條、`contentRevision` 加一。下一個檔案又有 `r-110`：同一個 `id`，`sourceGoneAt` 沒了，規則回到 12 條。
- [ ] AC-0019-21 別台不動：同一個來源另外有 `fw-core-01` 的規則。只傳 `fw-edge-01` 的檔案，`fw-core-01` 沒有任何一條變成不在了。上傳時說「這是完整清單」：`fw-core-01` 的規則集有 `sourceGoneAt`，它每一條規則也有；預覽的 `goneCount` 把它們算進去。
- [ ] AC-0019-22 有一列被拒絕的那一台不算完整：檔案有兩台各二十列好的，`fw-edge-01` 另外有一列少了 `services`，而且兩台各少了原本有的一條。放行之後 `fw-edge-01` 少的那一條**沒有**被記成不在了，另一台少的那一條有。把被拒絕的那一列換成少了 `deviceName`：兩台少的那一條都沒有被記成不在了。
- [ ] AC-0019-23 舊的檔案：現有的是 11 月 30 日取的。上傳 11 月 29 日取的檔案：每一列都被拒絕（`invalid-format`，`detail` 說 `collectedAt` 比現有的舊），批次 `failed`，規則一條都沒變。上傳一樣是 11 月 30 日那個時間的檔案不算舊。
- [ ] AC-0019-24 同一台各列的時間不一樣：規則集的 `collectedAt` 是最晚的那個。
- [ ] AC-0019-25 對到資產：照序號、設備名稱、管理位址的順序各試一種，規則集的 `assetId` 是那台資產、`zoneId` 是它的區域、`isMatched` 和 `isCurrent` 是 true。三種都找不到（或有兩台符合）時 `assetId` 沒有、區域是內建的「未分區」、`isMatched` 和 `isCurrent` 是 false。找到的那一台已經併入別台時，用它併進去的那一台。
- [ ] AC-0019-26 兩個來源給同一台：`collectedAt` 晚的那一份 `isCurrent` 是 true，另一份是 false。晚的那一份的來源不再回報它（完整清單裡沒有那一台）之後，換成另一份。一樣晚的時候是比較晚收到的那一份。
- [ ] AC-0019-27 重對：對不到的規則集，清冊多了那台資產之後十分鐘內變成對得到（`smc.core.asset-created`）；同一個來源下一批送來時也重對。
- [ ] AC-0019-28 做到一半重啟：寫到一半讓工作停掉、重新啟動，批次做完之後的結果和一次做完一樣；停掉的那一刻沒有任何規則被記成不在了。
- [ ] AC-0019-29 兩張表都有 row policy：交易的範圍裡沒有那台設備的區域時，兩張表都讀不到它的列；規則集換區域之後，它每一條規則的 `zone_id` 是新的（只對規則集下了一句 UPDATE）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0019 smc-backend` 的輸出。
