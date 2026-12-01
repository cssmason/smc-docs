# 02: 任務的筆數

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0009 的票 02、票 03、票 04（任務的清單、逾期、依群組看得到）。只動 smc-backend。

**What to build:** 總覽上任務的數字從這裡來。任務的清單旁邊多一個筆數操作：收和清單完全一樣的參數，回呼叫者看得到的任務裡符合的有幾張，可以依群組、區域、優先度或狀態分開數。任務的清單多一個條件「幾天內到期」，「快到期」的小工具才寫得出固定的條件。

## 不能動的

- 契約：只實作 `countTasks` 和 `listTasks` 的 `dueWithinDays`；不改契約。
- 條件變成查詢只有一個地方：清單、清單的總筆數、筆數操作用同一段程式。
- 兩條看得到的路（區域在範圍裡，或派給自己的群組）都靠 `workflow.task` 的 row policy（FEAT-0009）；筆數操作不另外寫條件，也不走不經過 policy 的路。
- 逾期、要升級、幾天內到期都是數的那一刻算的，不存成欄位，不靠排程。
- 不加索引：量過，清單本來的三個就夠（`spec.md`〈筆數操作〉）。
- 筆數操作不產生讀取紀錄。回應裡沒有任何一張任務的內容。

## Backend

- [ ] AC-0010-15 `listTasks` 的 `dueWithinDays`：只回還沒開始或處理中、還沒逾期、到期的時刻在「現在加上這麼多個 24 小時」以內的任務。等確認的、已經逾期的、已經結束的不在裡面。和其他條件一起帶時都要符合，`totalSize` 跟著變。小於 1 或大於 90 回 400。
- [ ] AC-0010-16 `countTasks` 不帶參數：`total` 是呼叫者看得到的未完成任務數（還沒開始、處理中、等確認），等於不帶參數的 `listTasks` 的 `totalSize`。`countedAt` 是數的時間；回應沒有 `sources`。
- [ ] AC-0010-17 數字等於清單：同一個人、同樣的參數，`countTasks` 的 `total` 等於 `listTasks` 的 `totalSize`。`domains/widgets.md` 裡用 `countTasks` 的八種小工具的條件各驗一次；另外 `state`、`priority`、`zoneId`、`withinZoneId`、`zoneEnvironment`、`zoneCloudProvider`、`assigneeGroupId`、`isAssignedToMe`、`dueBefore`、`dueAfter`、`number` 各驗一次。
- [ ] AC-0010-18 數到底：符合的任務超過一萬張時，`listTasks` 的 `totalSize` 是 10000、`isTotalSizeCapped` 是 `true`，`countTasks` 的 `total` 是實際的張數。
- [ ] AC-0010-19 `groupBy` 的四種：`assignee-group`（`key` 是群組的識別碼，`name` 是名稱）、`priority`、`state`（`key` 是代碼）、`zone`（`key` 是區域的識別碼；算的是區域自己的任務，不含下層）。每一種都要：每一組的筆數加起來等於 `total`；每一組的筆數等於清單多帶那個值時的 `totalSize`；筆數多的在前，一樣多時照 `key`。
- [ ] AC-0010-20 兩條路都算：一個沒有資料範圍、在群組甲的人，`total` 是派給群組甲的任務裡符合的張數。`groupBy=zone` 時那些任務的區域各是一組，沒有 `name`。有資料範圍的人，範圍內的區域那一組有 `name`；他因為群組才看得到的任務，區域那一組沒有。
- [ ] AC-0010-21 兩條路都看不到的任務不算進 `total`，也不在任何一組裡。任務改派給別的群組之後，原本那個群組的人下一次數就少一張。
- [ ] AC-0010-22 逾期是數的那一刻算的：一張任務過了到期的時刻，`isOverdue=true` 的 `total` 多一；回報做完之後少一；被退回之後又多一。過了寬限期，`isEscalationDue=true` 的 `total` 多一。
- [ ] AC-0010-23 `hasAny`：在請求指的區域裡（`zoneId`、`withinZoneId`、`zoneEnvironment`、`zoneCloudProvider`；都沒帶就是他看得到的全部）有任何一張呼叫者看得到的任務就是 `true`，不管狀態和其他條件；一張都沒有時是 `false`。
- [ ] AC-0010-24 `groupLimit` 和 `groupCount`：不帶時最多給 10 組，可以給 1 到 100；`groupCount` 是有任務的組數，不受它影響。沒有帶 `groupBy` 時回應沒有 `groups` 和 `groupCount`。
- [ ] AC-0010-25 不留紀錄、不帶內容：不產生讀取紀錄和稽核紀錄。回應裡沒有任務的編號、標題、說明或資產。
- [ ] AC-0010-26 401 和 403（沒有 `workflow:read`）。契約沒列的參數回 400 `request.unknown-parameter`；`groupBy` 不是契約寫的值回 400。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0010 smc-backend` 的輸出。
- 「條件變成查詢」的那一段在哪個檔案；清單、總筆數、筆數操作各從哪裡呼叫它。
- 一次量測，只附數字：10 萬張任務（一成五未結束）、400 個區域、200 個群組，資安人員（20 個區域）和處理的人（2 個群組）各一次：`countTasks` 不帶參數、`isOverdue=true`、依群組分各多久（從 HTTP 量，經過 JPA）。超過 100 毫秒的那一個標出來。
