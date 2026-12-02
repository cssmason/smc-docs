# 05: 任務跟著它的發現：解決、回報之後、離開

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 04。FEAT-0009 的票 04（回報和確認）、05（改派、取消）、06（跟著資產變）。FEAT-0010 的票 06（每天的快照）只擋 AC-0016-64。只動 smc-backend。

**What to build:** 由發現開的任務之後怎麼變：發現解決一筆少一筆、都解決了自己結束；回報做完之後等評估，又看到的自己退回；發現換區域、任務被取消時離開任務。對任務的幾個操作在這種任務上的不同。

## 不能動的

- 任務的優先度、到期日、筆數、結束，都是從它的發現算出來的：每次有發現變了就把那張任務重算一次，先鎖住任務那一列再數（`d13-setup.sql` 的 `recount_task`）。不要在各個地方各自加一減一而不重算。
- 讓由發現開的任務結束的只有一件事：沒有還在的發現了。沒有任何 HTTP 操作能把它變成 `closed`。
- 「回報之後還看到」比的是 `core` 的 `source_observed_at` 和任務上回報的時刻，不是 `last_seen_at`。
- 看等確認的任務、每天對一遍，這兩個定時的工作各自可以用設定關掉，測試直接叫它做一次。它們用系統身分，範圍明確給全部區域。
- 三個新的 409 在「看不看得到、有沒有範圍、結束了沒」之後才檢查，而且什麼都不改。
- 手動開的任務一點都沒有變。

## Backend

- [ ] AC-0016-49 解決一筆：規格〈例子〉裡 F6 加進 T1 之後，F1 解決（sw-01 重評合格）。T1 的 `openFindingCount` 變成 2、`findingCount` 還是 3；到期日從 12 月 1 日變成 12 月 10 日，`due` 寫的是 F2 的；`listTaskFindings` 裡 F1 的 `state` 是 `resolved`、有 `resolvedAt`，排在還在的後面。任務的紀錄多 `findings-resolved`（1 筆）和 `due-changed`（從哪一天到哪一天、`cause` 是 `findings-resolved`）。
- [ ] AC-0016-50 都解決了自己結束：T4 只有 F5。F5 解決之後 T4 是 `closed`，`closeReason` 是 `no-open-findings`，有 `closedAt`；任務的紀錄多 `closed-by-findings`；稽核紀錄多一筆，「誰」是訂閱者的名稱。任務原本是 `open`、`in-progress`、`pending-confirmation` 三種各測一次，結果一樣。
- [ ] AC-0016-51 結束之後不會被打開：T4 結束之後，同一把鑰匙又登記一筆發現。T4 還是 `closed`、裡面沒有多東西；那一筆照規則去了別的地方（自動開著就是一張新任務，關著就在等）。
- [ ] AC-0016-52 在同一張任務裡解決了又出現：T1 還沒結束，F1 解決之後又不合格。`listTaskFindings` 裡 F1 還是同一筆（同一個 `id`），`state` 回到 `open`、`isRecurring` 是真的、到期日從又出現的那一刻算；`findingCount` 沒有多。
- [ ] AC-0016-53 人不能確認：T1 回報做完之後，另一位資安人員用 `reviewTask` 送 `confirmed`，回 409 `task-review.finding-task`，任務還是 `pending-confirmation`、紀錄沒有多。送 `returned` 加上留言可以，任務回到 `in-progress`。
- [ ] AC-0016-54 算出來的不能改：對 T1 用 `setTaskPriority` 回 409 `task-priority.derived`；用 `updateTask` 帶 `assetIds` 回 409 `task.findings-derived`。兩次之後任務和紀錄都沒有變。用 `updateTask` 只改標題和說明可以。
- [ ] AC-0016-55 回報做完：處理的人（只在群組裡）對 T1 回報做完，狀態是 `pending-confirmation`，`reportedDoneAt` 是那一刻；到期日過了它也不算逾期（`isOverdue` 是假的，`listTasks` 用 `isOverdue=true` 篩不到它）。
- [ ] AC-0016-56 回報之後還看到：T1 回報做完之後，F2 再登記一次，`sourceObservedAt` 比回報的時刻晚。叫一次看等確認的那個工作：T1 回到 `in-progress`；任務的紀錄多 `returned-by-findings`，寫 1 筆；稽核紀錄多一筆，「誰」是那個工作的名稱。`getTask` 的 `seenAfterReportCount` 是 1；`listTaskFindings` 裡 F2 的 `isSeenAfterReport` 是真的、F6 是假的。處理的人再回報一次之後，兩筆都是假的。
- [ ] AC-0016-57 不該退回的不退回：回報之後 F2 再登記，`sourceObservedAt` 比回報的時刻早（評估用的是舊的設定）；另一個案例是完全沒有給 `sourceObservedAt`。兩種各叫一次那個工作：T1 都還是 `pending-confirmation`，沒有多紀錄。
- [ ] AC-0016-58 等太久：用測試的輔助類別把 T1 回報的時刻改到八天前，`isConfirmationStale` 是真的，`listTasks` 和 `countTasks` 用 `isConfirmationStale=true` 都找得到它、只有它。改到六天前是假的。手動開的任務等確認再久也是假的。
- [ ] AC-0016-59 換區域：T1 還沒結束，sw-02 搬到新竹、重評還是不合格。`listTaskFindings` 裡 T1 的 F2 是 `released`、原因 `zone-changed`；T1 的筆數和到期日重算，紀錄多 `findings-released`。F2 現在在新竹的 T2 裡（同一把鑰匙在新竹的那一張），到期日從它原本起算的時刻、照新竹的政策算。T1 因此沒有還在的發現時，它自己結束。
- [ ] AC-0016-60 取消：資安人員取消 T1（要寫理由）。T1 是 `cancelled`；它還在的發現在 `listTaskFindings` 裡是 `released`、原因 `task-cancelled`；在 `listTrackedFindings` 裡它們回到沒有 `task`，各自的到期日沒有變。自動開是開著的也一樣：它們沒有馬上得到新任務。稽核紀錄的那一筆寫有幾筆發現回到沒有任務。之後其中一筆的嚴重度變了，它才照規則再放一次。
- [ ] AC-0016-61 改派：把 T1 改派給資安設備組（要寫理由）。之後登記的 F6 還是加進 T1。用 `isByRules` 重新照規則派，T1 回到網路維運組。
- [ ] AC-0016-62 任務的清單和筆數：`listTasks` 每一列有 `kind`；由發現開的有 `findingCount` 和 `openFindingCount`，手動開的沒有。`kind=finding`、`kind=manual`、`subjectId`（GR-CFG-001 的識別碼，找到 T1、T2、T3）各自有用；`countTasks` 帶同樣的條件，數字和清單的總筆數一樣。
- [ ] AC-0016-63 手動開的任務沒有變：`createTask` 開出來的 `kind` 是 `manual`、沒有 `finding`；改優先度、帶資產修改、回報做完之後由另一個人確認，都和 FEAT-0009 一樣成功。
- [ ] AC-0016-64 每天的快照和內建的預設：`workflow` 交給 FEAT-0010 那個介面的數字多一個 `findings-without-task`，每個區域自己的值，帶嚴重度。放進〈例子〉的五筆、開任務之前，台北是高 3 筆、重大 1 筆，新竹是高 1 筆；開了之後都是 0，沒有列。資安人員那一份內建的總覽預設多一格「還沒有任務的發現」：migration 只加在沒有人改過的預設上，有人改過的那一份不動。
- [ ] AC-0016-65 跟著資產變：sw-02 在 `core` 改名之後，T1 的發現清單上是新的名稱（FEAT-0009 那個跟著資產變的訂閱者現在管的是 `task_item`）。任務結束之後才改名的不跟著變。資產併入別台時，有發現的那一列不被換成另一台、也不和別的列併成一筆：那筆發現由評估解決（它的鍵裡有資產），留下來的那一台有它自己的發現。手動開的任務的列照 FEAT-0009 原本的做法。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0016 smc-backend` 的輸出。
- 一次量測，只附數字：2,000 張等確認的任務時，看一次要多久（規格寫的是 SQL 這一層的數字）。
