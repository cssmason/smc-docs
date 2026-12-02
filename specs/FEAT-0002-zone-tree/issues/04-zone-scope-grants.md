# 04: 指派和收回資料範圍

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；收回另外被平台的前置工作第 2 項（`If-Match`）擋住。

**What to build:** 平台管理者在「設定 › 資料範圍」把區域指派給人、收回來，並且查得到一個人有哪些區域、一個區域有誰看得到。指派和收回在對方的下一個操作就生效。沒有人能改自己的資料範圍。

## 不能動的

- 契約：只實作 `listZoneScopeGrants`、`createZoneScopeGrant`、`deleteZoneScopeGrant`。
- 對象只有 `user`，用平台認人的識別碼認（`app.actor` 的值）；不做群組（FEAT-0004 的票 06），收到 `group` 回 422 `zone-scope-grant.subject-kind-not-supported`。
- `granted_by` 取自交易的 `app.actor`，不取自請求的內容。
- 票 01 的「每個請求重算資料範圍」不改；這張票只是多了一個寫入指派的入口。

## Backend

- [ ] AC-0002-41 `createZoneScopeGrant` 回 201 和 `ETag`；被指派的人下一個請求的 `listZones` 就看得到那個區域和它底下的區域。
- [ ] AC-0002-42 沒有人能改自己的資料範圍：`subjectRef` 是自己時，`createZoneScopeGrant` 和 `deleteZoneScopeGrant` 都回 403 `zone-scope-grant.own-scope`，資料沒有變（識別碼要完全相同）。
- [ ] AC-0002-43 同一個人已經有這個區域的指派回 409 `zone-scope-grant.exists`；區域不存在回 422 `zone-scope-grant.zone-not-found`；兩種都沒有留下資料。
- [ ] AC-0002-44 `listZoneScopeGrants`：帶 `subjectRef` 回那個人的指派；帶 `zoneId` 回那個區域和它每一層上層的指派；可以分頁。
- [ ] AC-0002-45 `deleteZoneScopeGrant` 回 204；沒帶 `If-Match` 回 428、版本不符回 412；指派不存在回 404 `zone-scope-grant.not-found`；收回之後對方的下一個請求就看不到那些區域。
- [ ] AC-0002-46 三個操作各有 401 和 403（沒有 `core:admin`）。
- [ ] AC-0002-47 稽核：`createZoneScopeGrant` 和 `deleteZoneScopeGrant` 各交出一筆，內容有誰給（收回）了誰哪個區域。`listZoneScopeGrants` 的讀取紀錄由平台依契約去記，這張票不做。（MVP-1 的出場條件 ②）
- [ ] AC-0002-55 對象的種類是 `group` 時回 422 `zone-scope-grant.subject-kind-not-supported`，沒有留下資料。契約的列舉已經有 `group`（FEAT-0004 加的），真的指派給群組是 FEAT-0004 的票 06；那張票做完時這一條標「已刪除」。

## Frontend

- [ ] AC-0002-48 「設定 › 資料範圍」有兩種查法：輸入一個人的識別碼看他的指派；選一個區域看誰看得到，並標出是直接指派還是從哪個上層來的。
- [ ] AC-0002-49 可以指派（選區域、輸入識別碼）和收回（先確認）；`zone-scope-grant.own-scope`、`zone-scope-grant.exists` 各顯示對應的訊息。
- [ ] AC-0002-50 載入中、沒有結果、後端出錯、沒有權限各有畫面。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0002` 的輸出。
- AC-0002-48、AC-0002-49 的截圖（含改自己的範圍被拒絕的畫面）。
