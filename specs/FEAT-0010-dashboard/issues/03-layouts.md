# 03: 總覽的版面

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 平台的前置工作第 1、2 項（`report` 模組的骨架、這個請求的角色），見 `spec.md`〈平台要先做的事〉；FEAT-0004 的票 03（角色的對應）；稽核的那一條等 FEAT-0003 的票 01。只動 smc-backend。

**What to build:** 每個人登入後看到哪些小工具、怎麼排。每個內建的角色有一個預設的版面；一個人沒有存過自己的，看到的就是他的角色的預設。他可以存自己的一份、隨時回到預設；平台管理者可以改每個角色的預設。這是 `report` 模組的第一批資料表和操作。版面裡只有小工具的種類和分法，沒有任何數字。

## 不能動的

- 契約：只實作 `getDashboard`、`saveDashboard`、`resetDashboard`、`listDashboardDefaults`、`saveDashboardDefault`；不改契約。
- 一種小工具可以配哪些分法，以 `domains/widgets.md`〈清單〉的「可以分」為準。
- `report` 只依賴 `core` 公開的型別，不讀別的模組的資料表和 view。這個請求的角色向 `core` 要。
- 哪個角色算數看資料裡的先後（`rank`），程式裡不寫角色的代碼（AUTHZ-06）。
- `report.dashboard` 的 row policy 照 `app.actor` 寫，用「只算一次」的寫法；不另外寫不經過 policy 的查詢。
- 回到預設不刪掉那一列、不把版本歸零。
- 角色包含哪些權限以 `security/authorization.md`〈內建的角色〉為準，由 `core` 的 migration 放進資料庫；四個預設的版面由 `report` 的 migration 放，內容照 `spec.md`〈內建的預設〉。

## Backend

- [ ] AC-0010-27 權限：migration 之後四個內建的角色都多 `report:read` 和 `report:write`，平台管理者另外多 `report:admin`。
- [ ] AC-0010-28 內建的預設：migration 之後 `security-analyst`、`platform-admin`、`task-handler`、`read-only` 各有一個預設的版面，小工具、分法、順序和先後照 `spec.md`〈內建的預設〉。
- [ ] AC-0010-29 `getDashboard`，沒有存過自己版面的人：回他的角色的預設，`isPersonal` 是 `false`，`defaultRoleCode` 是那個角色，`version` 是 0，沒有 `updatedAt`，帶 `ETag`。
- [ ] AC-0010-30 好幾個角色：同時是資安人員和平台管理者的人看到資安人員的預設（先後小的）。角色都沒有預設的人，`widgets` 是空的、沒有 `defaultRoleCode`。資安人員的角色被收回之後，下一個請求看到的是平台管理者的預設。
- [ ] AC-0010-31 `saveDashboard` 回 200 和 `ETag`：之後 `getDashboard` 回存的那一份，順序照送的，`isPersonal` 是 `true`，`defaultRoleCode` 仍然是他的角色的那一個，`version` 多一，有 `updatedAt`。
- [ ] AC-0010-32 存的規則：種類和分法都一樣的放兩次回 422 `dashboard.widget-repeated`；同一種配不同的分法可以。分法不在那一種小工具「可以分」裡的回 422 `dashboard.breakdown-not-allowed`，十二種小工具各驗一種不行的分法。空的清單存得進去。超過 12 個、不認得的種類或分法回 400。被拒絕之後 `getDashboard` 回的和之前一樣。
- [ ] AC-0010-33 版面不看這個人有沒有那個模組的權限：沒有 `workflow:read` 的人存得進任務的小工具。
- [ ] AC-0010-34 `If-Match`：沒帶回 428，帶的不是現在的版本回 412，兩種都沒有改到東西。兩個請求都帶版本 0 來存，後到的那一個得到 412。
- [ ] AC-0010-35 `resetDashboard` 回 204：之後 `getDashboard` 回角色的預設，`isPersonal` 是 `false`，`version` 比之前大。沒有存過的人回 404 `dashboard.not-personal`。回到預設之後再存，版本接著往上；帶著回到預設之前的版本來存，回 412。
- [ ] AC-0010-36 別人的讀不到：甲存了自己的版面，乙的 `getDashboard` 還是角色的預設。用 `report` 的模組帳號、`app.actor` 是乙時，直接查 `report.dashboard` 讀不到甲的那一列，也改不到；沒有設 `app.actor` 時是 0 筆。
- [ ] AC-0010-37 `listDashboardDefaults`：四個預設照先後排、可以分頁；每一個有角色的代碼、先後、小工具、版本、最後修改的時間。還沒有人改過的沒有 `updatedBy`。
- [ ] AC-0010-38 `saveDashboardDefault` 回 200 和 `ETag`，`updatedBy` 是呼叫的人；兩種 422 和 `saveDashboard` 一樣；沒有預設的角色代碼回 404 `dashboard-default.not-found`；`If-Match` 照 API-50。
- [ ] AC-0010-39 預設改了之後：沒有存過自己版面的那個角色的人，下一個請求就看到新的；存過的人看到的還是自己的，他的 `version` 沒有動。
- [ ] AC-0010-40 稽核：`saveDashboardDefault` 交出一筆，對象的種類是 `dashboard-default`、對象是角色的代碼，帶改前和改後的小工具；被拒絕的不交出。`saveDashboard`、`resetDashboard` 不交出。
- [ ] AC-0010-41 五個操作各有 401 和 403：沒有 `report:write` 的人存不了、也回不了預設；沒有 `report:admin` 的人看不到也改不了角色的預設。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0010 smc-backend` 的輸出。
- `report` 的 migration 建了哪幾張表；`report.dashboard` 的 policy 寫成什麼；檢查 policy 寫法的工具有沒有通過。
- `core` 因為這張票多了什麼（三個權限、四個角色多的權限），在哪一支 migration。
- 「一種小工具可以配哪些分法」在程式的哪裡，和 `domains/widgets.md` 怎麼對（哪一個測試）。
