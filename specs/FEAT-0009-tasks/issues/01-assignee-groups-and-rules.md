# 01: 可以指派的群組和指派規則

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0002 的票 01（區域）、FEAT-0004 的票 01（人和群組）和票 02（Console 的外殼）；稽核的那一條等 FEAT-0003 的票 01（做出來之前對著介面寫）；`If-Match` 是 FEAT-0002〈平台要先做的事〉第 2 項。

**What to build:** 這是 `workflow` 模組的第一張票。平台管理者在「設定 › 任務指派」登記哪幾個身分提供者的群組可以收任務，並寫指派規則：什麼區域、什麼資產類型、哪個負責單位的任務派給哪個群組。規則有順序；最後是一條不能刪的預設規則，一開始指到內建的「待分派」。這張票只做設定，還沒有任務；規則怎麼比在票 02。

## 不能動的

- 契約：只實作 `listAssigneeGroups`、`createAssigneeGroup`、`updateAssigneeGroup`、`listAssignmentRules`、`createAssignmentRule`、`updateAssignmentRule`、`deleteAssignmentRule`、`reorderAssignmentRules`，不改契約。
- `workflow` 只用 `core` 公開的 view 和函數（DC-13）；不讀 `core` 的資料表。這張票請 `core` 多開一個 view（`core.pub_user_group`，在 `core` 的 migration）；另外還需要什麼，停下來說明。
- 群組用身分提供者給的那個字認，完全相同才算（FEAT-0004）；SMC 不驗它存不存在。
- 預設規則和內建的「待分派」由 migration 建立；程式不靠名稱認它們。
- 這三張設定的表不屬於任何區域，不加 row policy。
- 改順序是一個交易：不是全部換好，就是全部沒換。

## Backend

- [ ] AC-0009-01 migration 之後：`listAssigneeGroups` 有一個內建的「待分派」（`isBuiltIn` 是 `true`、沒有 `groupRef`、`knownMemberCount` 是 0）；`listAssignmentRules` 有一條預設規則（`isDefault` 是 `true`、條件是空的、指到「待分派」），排在最後。
- [ ] AC-0009-02 `createAssigneeGroup` 回 201 和 `ETag`。同一個 `groupRef` 再登記一次回 409 `assignee-group.ref-taken`，沒有留下資料。`listAssigneeGroups` 照名稱排，可以依有沒有在用篩選，可以分頁；`knownMemberCount` 是登入過的人裡最後一次登入時在這個群組的人數。
- [ ] AC-0009-03 `updateAssigneeGroup` 帶 `If-Match`：改得了名稱、停用和啟用；版本不符 412，沒帶 428；不存在回 404 `assignee-group.not-found`。停用「待分派」回 409 `assignee-group.built-in`；停用預設規則指到的群組回 409 `assignee-group.default-rule-group`。兩種都沒有改到資料。
- [ ] AC-0009-04 `createAssignmentRule` 回 201：新的規則排在現有的規則之後、預設規則之前。沒有任何條件回 422 `assignment-rule.condition-empty`；條件裡的區域不存在回 422 `assignment-rule.zone-not-found`；群組不存在回 422 `assignment-rule.group-not-found`；群組已經停用回 409 `assignment-rule.group-disabled`。被拒絕的沒有留下資料。
- [ ] AC-0009-05 `updateAssignmentRule` 帶 `If-Match`：改得了名稱、條件（整個換掉）、群組、有沒有在用，檢查和新增時一樣。預設規則只改得了名稱和群組：帶了條件或 `isEnabled` 回 409 `assignment-rule.default-rule`。不存在回 404 `assignment-rule.not-found`。
- [ ] AC-0009-06 `deleteAssignmentRule` 回 204，後面的規則往前遞補，`position` 仍然從 1 連續。刪預設規則回 409 `assignment-rule.default-rule`。
- [ ] AC-0009-07 `reorderAssignmentRules` 回 204，`listAssignmentRules` 照新的順序、預設規則仍然在最後。送來的清單少一條、多一條不存在的、同一條出現兩次、或包含預設規則，都回 422 `assignment-rule-order.mismatch`，順序沒有變。
- [ ] AC-0009-08 一條規則指到的群組被停用之後，那條規則的 `hasProblem` 是 `true`；群組再啟用就回到 `false`。
- [ ] AC-0009-09 稽核：七個會改變狀態的操作各交出一筆，修改交出有變動的欄位的改前和改後，改順序交出原本和新的順序；被拒絕的不交出。八個操作各有 401 和 403：只有 `workflow:read` 的人看得到兩張清單，改不了。
- [ ] AC-0009-10 `core.pub_user_group`：別的模組的資料庫帳號讀得到「哪個人（`subject`）在哪個群組」；讀不到 `core.user_group` 這張表。

## Frontend

- [ ] AC-0009-11 「設定 › 任務指派 › 群組」：名稱、身分提供者的群組、登入過的成員數、有沒有在用；成員數是 0 的有提示「還沒有這個群組的人登入過，請確認名稱」。登記、改名、停用只有 `workflow:admin` 看得到；「待分派」沒有停用的按鈕。每個錯誤碼顯示對應的訊息。
- [ ] AC-0009-12 「設定 › 任務指派 › 規則」：照順序的清單，每一條的條件寫成一句話（例如「區域是甲或它的下層，而且每一台都是防火牆」），旁邊是派給哪個群組；指到停用的群組的標出來。可以上下移，移完送出整份順序；預設規則固定在最後、不能移。新增和修改的表單選區域、類型、負責單位和群組。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0009` 的輸出（兩個 repo）。
- AC-0009-11、AC-0009-12 的截圖：要有一條指到停用群組的規則。
- `workflow` 模組用到 `core` 的哪幾個 view，授權寫在哪一支 migration；`core.pub_user_group` 開了哪幾欄。
