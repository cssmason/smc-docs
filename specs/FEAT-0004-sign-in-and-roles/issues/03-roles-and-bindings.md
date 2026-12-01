# 03: 角色的清單，把群組或人對到角色

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；畫面另外等 02。

**What to build:** 平台管理者在「設定 › 角色」看到有哪些角色、每個角色能做什麼，把身分提供者的群組（必要時一個人）對到角色，也能收回。對應一改，那些人的下一個請求就照新的算。沒有人改得了自己的角色。每一次給和收回都留下紀錄。

## 不能動的

- 契約：只實作 `listRoles`、`listRoleBindings`、`createRoleBinding`、`deleteRoleBinding`。
- 角色是內建的：沒有新增、修改、刪除角色的操作，也不要加。
- `grantedBy` 取自交易的 `app.actor`，不取自請求。
- 部署設定指名的群組不是一筆對應：不存進資料表，也不出現在對應的清單。

## Backend

- [ ] AC-0004-23 `listRoles` 回內建的角色，照代碼排，每個帶它的權限；有設定指名的群組時，「平台管理者」帶 `deploymentGroup`。可以分頁。
- [ ] AC-0004-24 `createRoleBinding` 可以給群組、也可以給人：回 201 和 `ETag`，`grantedBy` 是呼叫的人；對象是人時帶 `subjectName`。
- [ ] AC-0004-25 `listRoleBindings` 由新到舊，可以依角色、對象的種類、對象篩選，可以分頁；部署設定指名的群組不在裡面。
- [ ] AC-0004-26 `deleteRoleBinding` 帶 `If-Match`：成功回 204；版本不符 412；沒帶 428；不存在回 404 `role-binding.not-found`。
- [ ] AC-0004-27 給了群組一個角色之後，那個群組的人下一個請求就有它的權限；收回之後下一個請求就沒有。
- [ ] AC-0004-28 沒有人能改自己的角色：對象是自己、或是自己所在的群組時，`createRoleBinding` 和 `deleteRoleBinding` 都回 403 `role-binding.own-binding`，資料沒有變。
- [ ] AC-0004-29 同一個對象已經有這個角色回 409 `role-binding.exists`；角色不存在回 422 `role-binding.role-not-found`；對象是沒登入過的人回 422 `role-binding.subject-not-found`。
- [ ] AC-0004-30 稽核：`createRoleBinding`、`deleteRoleBinding` 各交出一筆，內容有對象的種類、識別碼和角色；被拒絕的不交出。
- [ ] AC-0004-31 四個操作各有沒登入的 401 和沒有權限的 403。
- [ ] AC-0004-32 內建角色包含的每個權限都是契約裡有的；每個內建角色都包含 `core:read`；契約裡有、沒有任何角色拿到的權限會被列出來。

## Frontend

- [ ] AC-0004-33 「設定 › 角色」：角色的清單，展開看權限和說明；每個角色底下列出它的對應，以及部署設定指名的群組（標明這裡改不了）。
- [ ] AC-0004-34 新增對應：選群組時輸入群組的識別碼，顯示這個群組有幾個登入過的人，0 個時提醒可能打錯；選人時用名字找，只找得到登入過的人。
- [ ] AC-0004-35 收回要先確認；`role-binding.own-binding`、`role-binding.exists` 各顯示對應的訊息。
- [ ] AC-0004-36 載入中、這個角色還沒有對應、後端出錯各有畫面。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0004` 的輸出（兩個 repo）。
- AC-0004-33、AC-0004-34 的截圖。
