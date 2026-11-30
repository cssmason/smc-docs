# 04: 處理的人：看得到派給自己群組的任務、回報、留言、確認

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 02；平台的前置工作第 1 項（把這個請求的群組放進交易），見 `spec.md`〈平台要先做的事〉；FEAT-0004 的票 03（角色的對應）；稽核的那一條等 FEAT-0003 的票 01。

**What to build:** 處理任務的人通常不是資安人員，也沒有任何區域的資料範圍。這張票給他們一個角色和一條看得到任務的路：任務派給哪個群組，那個群組的人就看得到它、看得到要改哪幾台。他們可以說「我來做」、回報開始了、留言、回報做完。回報做完的任務要另一個有資料範圍的人確認才結束；沒做好就退回。任務的每一步都在它的紀錄裡。

## 不能動的

- 契約：只實作 `reportTaskProgress`、`reviewTask`、`setTaskAssignee`、`clearTaskAssignee`、`createTaskComment`、`listTaskActivities`，以及 `listTasks` 的 `isAssignedToMyGroups`、`isAssignedToMe`；不改契約。
- 兩條看得到的路都寫在 `workflow.task` 的 row policy：區域在 `app.zones` 裡，或群組是 `app.groups` 裡的群組之一，兩個條件都用「只算一次」的寫法。不另外開一條不經過 policy 的查詢給處理的人。
- 「這個人所在的群組」用這個請求的群組（平台給的），不用 `core.user_group`。`core.user_group`（透過票 01 的 `core.pub_user_group`）只用在兩個地方：群組裡有幾個登入過的人、指定的人是不是在這個群組。
- 狀態的轉換照 `spec.md`〈任務的狀態〉的表；表裡沒有的回 409。
- 只因為群組而看得到任務的人，回應裡沒有區域的名稱，也讀不到那個區域的任何其他資料。
- 留言和理由只當文字存、只當文字回；寫了不能改。
- 角色包含哪些權限以 `security/authorization.md`〈內建的角色〉為準，由 `core` 的 migration 放進資料庫。

## Backend

- [ ] AC-0009-42 角色：migration 之後多一個內建的角色 `task-handler`，包含 `core:read`、`workflow:read`、`workflow:write`；平台管理者多 `workflow:read`、`workflow:write`、`workflow:admin`，資安人員多 `workflow:read`、`workflow:write`，唯讀多 `workflow:read`。
- [ ] AC-0009-43 依群組看得到：一個沒有任何資料範圍、在群組甲的人，`listTasks` 列得出派給群組甲的任務，`getTask` 回它的全部內容和資產的名稱，`isInScope` 是 `false`。派給別的群組的任務不在清單裡、`totalSize` 不計入、`getTask` 回 404。`isAssignedToMyGroups=true` 對有資料範圍的人只留下派給他的群組的那幾張。
- [ ] AC-0009-44 馬上生效：任務改派給別的群組之後，原本那個群組的人下一個請求對它得到 404。一個人的群組換了（下一次登入或向身分提供者確認之後），他看得到的任務跟著換。
- [ ] AC-0009-45 資料庫這一層：用 `workflow` 的模組帳號、沒有區域、`app.groups` 只有群組甲時，直接查 `task`、`task_asset`、`task_activity` 只讀得到派給群組甲的任務的列；把其中一張的群組改成別的群組，被資料庫擋下。兩個設定都沒有時三張表都是 0 筆。
- [ ] AC-0009-46 只因為群組而看得到的人做不了要資料範圍的事：`updateTask`、`setTaskPriority`、`assignTask`、`reviewTask`、`cancelTask` 都回 403 `task.zone-scope-required`，任務和它的紀錄都沒有變。
- [ ] AC-0009-47 `reportTaskProgress`：`open` 可以回報開始了或做完了；`in-progress` 可以回報做完了；`pending-confirmation` 可以收回成 `in-progress`。其餘的回 409 `task-progress.state-not-allowed`；結束的任務回 409 `task.finished`。回報做完之後任務的 `reportedDoneBy` 是回報的人，而且不算逾期（`isOverdue` 是 `false`，就算過了到期的時刻）。群組的成員和資料範圍內的人都可以回報；帶的留言在紀錄裡。
- [ ] AC-0009-48 `reviewTask`：`confirmed` 把等確認的任務變成 `closed`，`closeReason` 是 `completed`，有 `closedAt`。`returned` 把它變回 `in-progress`，要有留言，沒有回 422 `task-review.comment-required`；退回之後過了到期的時刻的任務又是逾期。任務不在等確認回 409 `task-review.not-pending`。
- [ ] AC-0009-49 確認的人不能是回報做完的人：同一個人回報做完又去確認或退回，回 403 `task-review.own-report`，任務沒有變；另一個有資料範圍的人做得了。資安人員替處理的單位回報做完之後，他自己也確認不了。
- [ ] AC-0009-50 指定一個人：群組的成員對自己 `setTaskAssignee` 成功，對別人回 403 `task-assignee.only-self`；資料範圍內的人可以指定群組裡任何一個登入過的人；指定的人不在這個群組、或沒有登入過，回 422 `task-assignee.not-in-group`。`clearTaskAssignee` 回 204；群組的成員拿掉別人回 403；沒有指定的人回 404 `task-assignee.not-found`。`listTasks` 帶 `isAssignedToMe=true` 只列指定給呼叫者的。
- [ ] AC-0009-51 `createTaskComment` 回 201：看得到這張任務、有 `workflow:write` 的人都可以留，結束的任務也可以；只有 `workflow:read` 的人回 403；看不到任務的人回 404。內容原樣存、原樣回，以 `=` 或 `<` 開頭的也一樣。
- [ ] AC-0009-52 `listTaskActivities`：由新到舊、可以分頁；開了、派了、指定了人、回報、確認或退回、留言各有一筆，每一筆有誰、什麼時候、說了什麼、改了什麼。看不到任務的人回 404。紀錄只能新增：沒有任何操作會改或刪一筆。
- [ ] AC-0009-53 稽核：回報、確認或退回、指定和拿掉人各交出一筆；留言交出「多了一則留言」和它的識別碼，內容不在裡面。被拒絕的不交出。六個操作各有 401 和 403。

## Frontend

- [ ] AC-0009-54 只有「任務處理人員」這個角色的人：主選單只有「任務」，一進來是「派給我的群組」；沒有「開任務」的按鈕；沒有任何任務時顯示說明，不是一片空白。清單有「派給我的群組」「我的」「全部」三個檢視。
- [ ] AC-0009-55 明細上的動作照這個人做得了什麼顯示：群組的成員看得到「我來做」「開始了」「做完了」；有資料範圍的人另外看得到確認、退回和其他管理的動作；回報做完的人自己看不到確認的按鈕。退回要填還缺什麼。只因為群組而看得到的人，資產只顯示名稱和類型、不是連結，區域不顯示名稱。
- [ ] AC-0009-56 紀錄：一條由新到舊的時間線，每一筆寫成一句話（誰、做了什麼、理由），留言照原樣顯示成文字；最下面是留言的框。等確認的任務在最上面標出來是誰在什麼時候回報做完的。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0009` 的輸出（兩個 repo）。
- 截圖：處理的人看到的清單和明細、資安人員看到的同一張明細、確認和退回的對話框、時間線。
- `workflow.task` 的 policy 寫成什麼（migration 的那幾行）；檢查 policy 寫法的工具有沒有通過。
- `core` 因為這張票多了什麼（一個角色、三個角色多的權限），在哪一支 migration。
