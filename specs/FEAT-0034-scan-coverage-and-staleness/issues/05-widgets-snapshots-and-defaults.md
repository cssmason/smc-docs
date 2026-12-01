# 05: 小工具、快照和預設

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02、04；FEAT-0010 的票 03、05、06（版面、角色的預設、每天的快照和 `MetricSource`）；FEAT-0015 的票 05（比率的小工具在 `report` 那一邊的做法）；FEAT-0033 的票 04（`vuln` 的 `MetricSource`）。只動 smc-backend。

**What to build:** 三種小工具在 `report` 那一邊認得（種類、可以分的分法，其中一種是比率）；`vuln` 的 `MetricSource` 多給涵蓋的四個部分和太久沒確認而結束的筆數；`report` 的 migration 改內建的預設。

## 不能動的

- 小工具的數字就是那個操作帶那一組條件的結果（`domains/widgets.md`）；`report` 不自己算。
- `assets-not-scanned` 不另外存快照：它是涵蓋的兩個部分加起來，存兩份就會有對不起來的一天。
- 內建的預設只改還沒有人動過的。
- 一個版面最多 12 格：migration 之後每一個預設都不超過。

## Backend

- [ ] AC-0034-62 三種小工具認得：版面存得進 `scan-coverage`、`assets-not-scanned`、`vulnerability-findings-lapsed`。可以分的分法照 `domains/widgets.md`：第一種是區域、類型、關鍵度；第二種多一個 `coverage`；第三種是嚴重度、區域。別的分法被擋下（照 FEAT-0010）。
- [ ] AC-0034-63 數字：規格〈例子〉1 月 25 日管理者：涵蓋率是 9 台裡 2 台、登入的是 1 台；沒被掃到的 7；太久沒確認而結束的 0。3 月 2 日之後第三個是 1，3 月 10 日之後是 0。每一個都等於它的操作帶那一組條件直接問的結果。
- [ ] AC-0034-64 沒有 `vuln:read` 的人：版面裡有這三種時（角色的預設帶的），照 FEAT-0010 對「看不到這一種」的做法；存自己的版面時加不進去。
- [ ] AC-0034-65 快照：每天那一趟之後，`scan-coverage` 存了每個區域、每一種類型的四個部分（`recent`、`stale`、`never`，和 `authenticated`），`vulnerability-findings-lapsed` 存了每個區域、每一級嚴重度的值；值是 0 的不存。〈例子〉1 月 25 日：機房的伺服器 `stale` 是 2；對外服務區的伺服器 `recent` 是 1、`authenticated` 是 1；台北的交換器和桌上型電腦 `never` 各 1。`assets-not-scanned` 沒有自己的列。
- [ ] AC-0034-66 快照是那一刻的：`MetricSource` 被問到時先重算涵蓋再交出去；測試在重算之後、快照之前讓一台滑出 30 天，快照裡它是 `stale`。
- [ ] AC-0034-67 內建的預設：migration 之後 `platform-admin` 的預設多「掃描的涵蓋率」和「沒被掃到的資產」（9 格），`read-only` 的最前面是「掃描的涵蓋率」（12 格），`security-analyst` 的沒有變（12 格）。有人改過的預設（`updated_by` 不是空的）沒有被動。
- [ ] AC-0034-68 來源過期：送掃描結果的來源有一個過期時，前兩種小工具的 `sources` 標得出來（和 FEAT-0033 的三種一樣）；資料的時間是 `countedAt`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0034 smc-backend` 的輸出。
