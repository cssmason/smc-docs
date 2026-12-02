# 01: 規則庫的資料，和起草一條新的控制項

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 平台的前置工作第 1 項（一次回好幾個錯），見 `spec.md`〈平台要先做的事〉；FEAT-0002 的票 01（資料範圍）；FEAT-0002〈平台要先做的事〉第 2 項（`If-Match`）；FEAT-0004 的票 03（角色的對應）；稽核的那一條等 FEAT-0003 的票 01，讀取紀錄等票 04。只動 smc-backend。

**What to build:** `compliance` 模組的第一批資料表，和一份變更在送出之前的全部：訂規則的人起草一條新的控制項，寫明要求什麼、有哪些參數；可以整份換掉、可以刪掉；草稿只有他自己看得到。不合規則的內容在存的那一刻就被擋下，一次說出每一個不合的地方。這張票做完還沒有任何控制項生效：送出和核准在票 02。區域規則在票 05，這張票的變更不帶 `zoneRules`。

## 不能動的

- 契約：只實作 `createControlChange`、`getControlChange`、`replaceControlChange`、`deleteControlChange`、`listControlChanges`、`listControls`、`getControl`、`listControlVersions`；不改契約。
- 作者是資料庫從交易的 `app.actor` 填的（`created_by`），不從請求拿。
- 哪個方向可以配哪個型別、值怎樣算合格，以 `spec.md`〈控制項的內容〉和〈參數的方向〉為準，後端只有一個地方實作，是不碰資料庫的計算。
- 網段用 `io.smc.core.Cidr`，不自己解析。
- 內容不合規則時一律是 422 `control-change.content-invalid` 加 `errors`，`pointer` 和 `code` 照 `spec.md`〈規則和錯誤碼〉的第二張表；找得到的一次都列出來。
- 別人的草稿和不存在的變更回同一個 404（API-24）。
- `compliance.control_version` 只增不改：模組的帳號對它只有新增和讀取。
- 角色包含哪些權限以 `security/authorization.md`〈內建的角色〉為準，由 `core` 的 migration 放進資料庫。

## Backend

- [ ] AC-0011-01 權限和角色：migration 之後，資安人員多 `compliance:read`、`compliance:write`；唯讀和平台管理者多 `compliance:read`；多一個內建的角色 `rule-approver`，帶 `core:read`、`report:read`、`report:write`、`compliance:read`、`compliance:approve`。
- [ ] AC-0011-02 `createControlChange` 起草一條新的控制項（`kind` 是 `revision`，有 `code` 和 `definition`）：回 201 和 `ETag`；`state` 是 `draft`、`isNewControl` 是 `true`、`version` 是 0、沒有 `controlId`；`createdBy` 是呼叫的人。`definition` 讀回來和送的一樣：清單裡重複的只剩一個、網段是標準的寫法、沒送的欄位不出現。這時候 `listControls` 沒有它。
- [ ] AC-0011-03 草稿只有作者看得到：別人 `getControlChange` 得到 404 `control-change.not-found`，`replaceControlChange`、`deleteControlChange` 也是 404；別人的 `listControlChanges` 沒有它、`totalSize` 也不算。作者自己的清單有它：`isMine=true` 有、`isMine=false` 沒有。
- [ ] AC-0011-04 結構：`revision` 的 `controlId` 和 `code` 都沒給、兩個都給、新增的沒有 `definition`、新增的給了 `baseVersion`，各回 422 `control-change.content-invalid`，`errors` 的 `pointer` 和 `code`（`control-change.part-required`、`control-change.part-not-allowed`）照規格的表；什麼都沒存。
- [ ] AC-0011-05 參數的定義：名稱重複（`control.parameter-repeated`）、方向和型別配不起來（`control.parameter-strictness-mismatch`；四種型別各驗一個不能配的方向）、預設值不是剛好一個屬性、預設值的屬性和型別不合、網段讀不成（主機的位元不是 0、遮罩太長、不是位址），各回 422，`pointer` 指到那個參數的那一欄、`code` 照表。一次有三個地方不合，`errors` 就有三筆。
- [ ] AC-0011-06 編號：已經有控制項在用的編號回 409 `control.code-taken`（這張票還做不出生效的控制項，用測試的輔助類別先放一條）；格式不合契約的、超過 20 個參數的回 400。
- [ ] AC-0011-07 `replaceControlChange`：回 200 和新的 `ETag`，內容整份換掉（上一份有、這一份沒送的 `description` 不見了），`version` 多一；新增的草稿可以換編號。規則和 AC-0011-04、AC-0011-05 一樣。沒帶 `If-Match` 回 428，帶的不是現在的版本回 412，兩種都沒有改到。
- [ ] AC-0011-08 `deleteControlChange`：回 204，之後 `getControlChange` 是 404、清單裡沒有它；`If-Match` 照 API-50。
- [ ] AC-0011-09 `listControlChanges`：新的在前面、可以分頁；`state`、`kind`、`isMine` 三個篩選；每一筆沒有內容，有 `hasDefinition`、`zoneRuleCount`、`controlCode`、`controlName`（新增的是變更裡寫的編號和名稱）。
- [ ] AC-0011-10 `listControls`、`getControl`、`listControlVersions`：沒有任何控制項時清單是空的、`totalSize` 是 0；不存在的識別碼，後兩個回 404 `control.not-found`。
- [ ] AC-0011-11 稽核和權限：建立、換掉、刪掉各交出一筆稽核紀錄（種類 `control-change`，建立和換掉帶控制項內容的改前改後）；被拒絕的不交出。`getControlChange` 留下一筆讀取紀錄。這張票的八個操作各有 401 和 403：沒有 `compliance:write` 的人起草不了，沒有 `compliance:read` 的人什麼都讀不到。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0011 smc-backend` 的輸出。
- `compliance` 的 migration 建了哪幾張表；`control_version` 對模組的帳號開了哪些權限。
- `core` 因為這張票多了什麼（三個權限、一個角色、三個角色多的權限），在哪一支 migration。
- 「方向配型別」「值合不合格」的計算在程式的哪裡，單元測試涵蓋哪幾種情況。
