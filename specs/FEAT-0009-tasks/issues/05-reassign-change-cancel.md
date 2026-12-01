# 05: 改派、修改、取消

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 02、04；稽核的那一條等 FEAT-0003 的票 01。

**What to build:** 規則不會每次都派對。資安人員可以把任務改派給別的群組、寫下理由；補了規則之後，也可以讓一張任務照現在的規則重新派一次。任務的標題、說明和資產可以改；不用做了的任務可以取消，取消的不算做完。這些都只有任務的區域在自己資料範圍內的人做得了。

## 不能動的

- 契約：只實作 `assignTask`、`updateTask`、`cancelTask`，不改契約。
- 這三個操作都要任務的區域在呼叫者的資料範圍內；只因為群組而看得到的人回 403 `task.zone-scope-required`（票 04 已經有測試，這張票做的時候不能弄壞）。
- 改派之後：指定的人清掉，狀態回到 `open`。等確認的任務不能改派。
- 改了任務的資產，不重新比規則；只有 `assignTask` 帶 `isByRules` 才會。
- 資產的檢查和開任務時是同一段程式，不寫第二份。
- 任務的區域不能改。

## Backend

- [ ] AC-0009-57 `assignTask` 帶 `assigneeGroupId`：任務換到那個群組，`assignment.rule` 沒有了、`isByDefaultRule` 是 `false`、`reason` 是寫的理由、`assignedBy` 是呼叫的人；原本指定的人清掉；原本是 `in-progress` 的回到 `open`。紀錄多一筆，有原本和新的群組。
- [ ] AC-0009-58 `assignTask` 帶 `isByRules`：照現在的規則重新比一次，任務換到比出來的群組，`assignment.rule` 是那一條規則。原本落到預設規則的任務，補了一條符合的規則之後這樣做，就派到新規則的群組、`isByDefaultRule` 變成 `false`。
- [ ] AC-0009-59 `assignTask` 的錯誤：`assigneeGroupId` 和 `isByRules` 兩個都給或都沒給回 422 `task-assignment.target-invalid`；群組不存在回 422 `task-assignment.group-not-found`；群組已經停用回 409 `task-assignment.group-disabled`；結果還是同一個群組回 409 `task-assignment.unchanged`；任務在等確認回 409 `task-assignment.pending-confirmation`；結束的任務回 409 `task.finished`；沒帶 `If-Match` 是 428，版本不符是 412。都沒有改到資料。
- [ ] AC-0009-60 `updateTask` 帶 `If-Match`：改得了標題、說明（帶 `null` 清掉）、資產的清單（整份換掉；帶空的清單就一台都沒有）。新的資產照開任務時的規則檢查，不符合回 422 `task.asset-not-found`。改了資產之後任務的群組不變。結束的任務回 409 `task.finished`。紀錄多一筆「改了內容」。
- [ ] AC-0009-61 `cancelTask`：要有理由；還沒結束的任務變成 `cancelled`，`closeReason` 是 `cancelled`，有 `closedAt`。已經取消的再取消一次回 200、不多記一筆；`closed` 的任務回 409 `task.finished`。取消的任務不在預設的清單裡，`state` 帶 `cancelled` 才列得出來。
- [ ] AC-0009-62 稽核：改派交出理由、原本和新的群組、是人指定的還是照規則；修改交出有變動的欄位的改前和改後；取消交出理由。都帶任務的區域；被拒絕的不交出。三個操作各有 401 和 403。

## Frontend

- [ ] AC-0009-63 明細上的三個動作（有資料範圍的人才看得到）：「改派」可以選一個群組或選「照規則重新派」，要填理由、先確認；「修改」是和開任務同一張表單，區域不能改；「取消」要填理由、先確認。等確認的任務沒有「改派」，旁邊說明要先確認或退回。版本不符時提示「別人剛改過」，填的內容還在。做完之後紀錄裡看得到這一筆。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0009` 的輸出（兩個 repo）。
- AC-0009-63 的截圖。
