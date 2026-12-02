# 01: 有例外的發現離開任務

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0016 的票 01 到 05（`workflow.tracked_finding`、訂閱者 `workflow.finding-tasks`、任務和它裡面的發現）；FEAT-0022 的票 05（`core` 的處置和事件）。只動 smc-backend。

**What to build:** `workflow.finding-tasks` 多訂 `smc.core.finding-disposition-changed`；發現變成有例外時在任務這一邊做的事；`TrackedFinding`、`TaskFinding`、任務多的欄位；`isExcepted` 這個條件；「還沒有任務」不含有例外的。

## 不能動的

- 訂閱者不照事件的內容做事：收到就回頭讀 `core.pub_finding`。同一個事件做兩次結果一樣。
- `workflow` 不讀 `exception` 的表來決定處置：處置只認 `core` 說的。
- 任務重算只有 FEAT-0016〈任務跟著它的發現〉的那一段。
- 這一張的測試不靠 `exception`：直接用 `core` 的入口改處置。

## Backend

- [ ] AC-0024-01 有例外：F1 的處置變成 `excepted`（12 月 3 日）之後，`listTrackedFindings` 的 F1：`disposition` 是 `excepted`、有 `exceptionRequestId` 和 `pausedAt`、`isOverdue` 是 false、沒有 `task`；`dueAt` 還是 12 月 10 日。
- [ ] AC-0024-02 離開任務：`listTaskFindings` 的 T1 裡 F1 的 `state` 是 `released`、`releaseReason` 是 `excepted`、有 `exceptionRequestId`。T1：`openFindingCount` 1、`exceptedFindingCount` 1、到期日從 12 月 10 日變成 12 月 26 日；紀錄多一筆，原因是 `findings-excepted`，寫明到期日從什麼變成什麼，「誰」是訂閱者的名稱。
- [ ] AC-0024-03 任務自己結束：T3 只有 V1；V1 有例外之後 T3 變成 `closed`，結束的原因是 `no-open-findings`，`exceptedFindingCount` 1。T3 原本是 `pending-confirmation` 時也一樣結束。一張有一筆解決、一筆有例外的任務：結束，兩個數字各是 1。
- [ ] AC-0024-04 不算逾期：一筆已經逾期 3 天的發現變成有例外：`isOverdue` 變成 false；它的任務如果只因為它而逾期，不再逾期。時鐘往後撥 30 天，它還是不逾期。
- [ ] AC-0024-05 不在「還沒有任務」裡：F3（沒有任務）有例外之後，`listTrackedFindings` 帶 `hasTask=false`、`isExcepted=false` 沒有它；帶 `isExcepted=true` 有它；不帶 `isExcepted` 兩種都有。`countTrackedFindings` 帶同樣的條件數字一樣；小工具 `findings-without-task` 的數字少 1。
- [ ] AC-0024-06 不會被放進任務：有例外的發現符合一張現有任務的鑰匙時不被加進去；自動開是開著的也不替它開。`createFindingTaskBatch` 和它的試算挑到它：回 200，那一筆在 `skipped` 裡，原因是 `excepted`。
- [ ] AC-0024-07 換了一張、解決了：處置還是 `excepted`、`disposition_ref` 換成另一張：只有 `exceptionRequestId` 變，`pausedAt` 和記下的「還剩多久」不變，任務不動。有例外的發現解決了：那一列刪掉，任務裡那一筆留著 `released`。
- [ ] AC-0024-08 訂閱者重做不出錯：同一個事件送兩次；先收到「沒有例外」再收到「有例外」（順序顛倒，`core` 現在說的是有例外）；處理到一半失敗重來：任務、發現的那一列、紀錄都和只做一次一樣。訂閱者沒有給範圍時什麼都讀不到（不是「預設全部」）。
- [ ] AC-0024-09 量和誰能讀：`workflow.tracked_finding` 的索引條件多「沒有例外」之後，FEAT-0016 那張表的六個數字重量一次附在票上；五千筆發現同時變成有例外，訂閱者追上要多久。帶 `isExcepted` 的清單和筆數沒登入 401、沒有 `workflow:read` 403、範圍外的看不到。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0024 smc-backend` 的輸出；AC-0024-09 的數字和機器。
