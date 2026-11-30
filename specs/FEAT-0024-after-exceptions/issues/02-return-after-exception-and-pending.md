# 02: 例外結束之後發現回來；申請中

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01；FEAT-0022 的票 02（`exception.scope_finding`）。只動 smc-backend。

**What to build:** 發現不再有例外時：算新的期限、放回原本的任務或照新的發現放。「申請中」：`pendingExceptionRequestId` 那幾個欄位、任務的 `pendingExceptionFindingCount`、`hasPendingException` 兩個條件，讀的是 `exception.pub_pending_named_finding`（這個 view 在票 05；這一張可以先用測試的資料）。

## 不能動的

- 送出申請不改期限、不改處置（TASK-Q12）。
- 「申請中」不存在 `workflow`：讀的時候問。
- 回來的發現是同一筆：起算的時刻不動，不算「又出現了」。
- 至少幾天是設定值，不寫死。

## Backend

- [ ] AC-0024-10 回到原本的任務：F1 在 12 月 3 日有例外（還剩 7 天）、12 月 15 日不再有例外。F1：`disposition` 是 `none`、`dueAt` 是 12 月 22 日、`returnedFromExceptionAt` 有值、`dueDays` 還是 30、`countedFromAt` 沒變、`isRecurring` 是 false。T1（還沒結束）：F1 回到裡面，是原本那一筆（`state` 是 `open`、沒有 `releaseReason`、有 `returnedFromExceptionAt`），沒有多一筆；`openFindingCount` 2、`exceptedFindingCount` 0、到期日變成 12 月 22 日；紀錄多一筆 `findings-returned`。
- [ ] AC-0024-11 至少 7 天：F2 有例外時還剩 1 天，12 月 20 日回來：`dueAt` 是 12 月 27 日。有例外之前已經逾期 3 天的：回來時到期是那一刻加 7 天。`smc.workflow.min-days-after-exception` 是 0 時：還剩 1 天的回來後 1 天到期，已經逾期的回來就逾期。
- [ ] AC-0024-12 任務已經結束：T2 在 F2 有例外時結束了。F2 回來：不會把 T2 打開；自動開是關的，F2 在「還沒有任務」裡（`hasTask=false`、`isExcepted=false` 找得到）。自動開是開著的、而且到了門檻：開一張新的任務。有一張符合鑰匙、還沒結束的別的任務：加進那一張。V1 在 3 月 16 日回來：到期是 4 月 8 日。
- [ ] AC-0024-13 等確認的任務：F1 回來時 T1 是 `pending-confirmation`：T1 回到 `in-progress`，紀錄寫原因。T1 被取消了：F1 照新的發現放，不回到 T1。
- [ ] AC-0024-14 有例外的期間變了：嚴重度從高變成重大（政策 7 天）：回來時先照新的嚴重度重算（原本的到期變成第一次看到加 7 天），還剩的用它減開始有例外的那一刻，不到 7 天補到 7 天。區域變了：不回原本的任務，照新的區域放。
- [ ] AC-0024-15 期限的算法（單元測試）：剩 23 天、剩 7 天、剩 1 天、逾期 3 天、嚴重度變了、區域變了，六種各一個案例，結果是規格〈例外結束之後〉寫的。
- [ ] AC-0024-16 申請中：甲在 12 月 1 日送出（指名 F1）。`listTaskFindings` 和 `listTrackedFindings` 的 F1 有 `pendingExceptionRequestId` 和 `pendingExceptionSubmittedAt`；T1 的 `pendingExceptionFindingCount` 是 1；F1 的 `dueAt`、`isOverdue` 和沒有申請時一樣。甲被退回：還在。甲被駁回、收回、核准：下一次讀就沒有了。兩張申請都指名 F1：給最早送出的那一張。
- [ ] AC-0024-17 只認指名的：一張範圍是區域、在等的申請蓋得到 F2：F2 沒有申請中的欄位。草稿不算。
- [ ] AC-0024-18 篩選：`listTrackedFindings` 帶 `hasPendingException=true` 只回 F1；`listTasks` 帶 `hasPendingException=true` 只回 T1；加上 `isOverdue=true`：時鐘是 12 月 11 日、甲還在等時回 T1（它逾期了，而且有申請中）。兩個筆數操作帶同樣的條件數字一樣。
- [ ] AC-0024-19 處理任務的人看得到：沒有資料範圍、在 `net-ops` 的人讀 T1 的發現，看得到 F1 的申請中；他讀不到 `exception.pub_pending_named_finding` 裡別的發現的任何東西（操作只回他看得到的發現的）。
- [ ] AC-0024-20 誰能讀、拒絕之後：帶 `hasPendingException` 的四個操作沒登入 401、沒有 `workflow:read` 403。發現回來的那一筆交易失敗時，任務、發現的那一列、紀錄都沒有變，下一次重做結果一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0024 smc-backend` 的輸出。
