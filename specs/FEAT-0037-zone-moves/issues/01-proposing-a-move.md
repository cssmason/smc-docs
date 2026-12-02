# 01: 搬移本身：提出、清單、退回、撤回，和區域樹的鎖

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0002 的票 01、02（區域樹、停用和恢復）；FEAT-0003 的票 01（寫稽核紀錄）；FEAT-0004 的票 01（登入的人是誰）。只動 smc-backend。

**What to build:** `core.zone_move` 這張表；`createZoneMove`、`listZoneMoves`、`getZoneMove`（這一張先不帶影響）、`rejectZoneMove`、`withdrawZoneMove`；規格〈規則和錯誤碼〉的那一組檢查，寫成提出、看影響、確認三個地方共用的一段；區域樹的鎖，以及 FEAT-0002 的 `createZone`、`retireZone`、`reactivateZone` 在交易一開始拿它。

## 不能動的

- 提出不改區域樹的任何東西。
- 「提出的人」取自交易的 `app.actor`，不取自請求。
- 被擋下的請求不留下任何資料，也不記稽核（AUTHZ-52）。
- 一次只有一件在等，由資料庫的唯一索引保證，不只靠程式先查。
- 區域樹的檢查（FEAT-0002 的那個資料庫檢查）不拿掉。

## Backend

- [ ] AC-0037-01 `createZoneMove`，規格〈例子〉第 2 步：201、`state` 是 `proposed`、`zone` 是新竹、`previousParent` 是辦公室、`newParent` 是機房、`isToTopLevel` 是 false、`reason` 和 `proposedBy`（甲）有值、沒有 `decidedBy`、`blockedBy` 是空的；回應有 `ETag`。新竹的上層還是辦公室。新竹實驗室停用之後提出同一件也是 201（停用的下層跟著走）。
- [ ] AC-0037-02 最上層：新竹帶 `isToTopLevel: true` 是 201、沒有 `newParent`；一個內網的最上層區域搬到「內網」底下是 201、沒有 `previousParent`。
- [ ] AC-0037-03 `newParentId` 和 `isToTopLevel: true` 都給、兩個都沒給、只給 `isToTopLevel: false`：422 `zone-move.target-invalid`。
- [ ] AC-0037-04 規則一條一個案例，各回規格那張表的狀態碼和 `code`：區域不存在（`zone-move.zone-not-found`）；搬「未分區」、搬到「未分區」底下；搬停用的區域；新的上層不存在、是停用的；搬到自己、搬到自己底下的區域（`zone-move.into-own-subtree`）；搬到現在的上層、最上層的再搬到最上層（`zone-move.same-parent`）；對外和內網不同；搬完超過第 8 層（先建一條到第 8 層的線）。同時違反兩條時回表上前面的那一條（兩個案例）。每一種之後清單沒有多一筆。
- [ ] AC-0037-05 一次一件：有搬移在等時再提出（同一個區域、別的區域）是 409 `zone-move.pending-exists`；那一件被退回、撤回或確認之後可以再提出。兩個請求同時提出，一個 201、一個 409。
- [ ] AC-0037-06 `listZoneMoves`：新的在前；`state` 給兩個值；`zoneId`；`pageSize` 和 `pageToken` 翻到底不漏不重；`totalSize`；每一筆都沒有 `impact`。
- [ ] AC-0037-07 `getZoneMove`：`ETag` 就是 `version`；不存在的識別碼 404 `zone-move.not-found`。
- [ ] AC-0037-08 `blockedBy`：等確認的搬移，新的上層被停用之後是 `zone.parent-retired`，恢復之後是空的；在搬的區域底下加區域加到搬完會超過第 8 層，是 `zone.too-deep`；搬的區域被停用是 `zone.retired`。決定過的搬移永遠是空的。
- [ ] AC-0037-09 `rejectZoneMove`：乙帶說明退回，`rejected`、`decidedBy` 是乙、有 `decidedAt` 和 `decisionComment`；新竹的上層沒有變。甲退回自己提出的：403 `zone-move.own-proposal`，搬移沒有變。沒帶 `If-Match` 428，舊的版本 412。
- [ ] AC-0037-10 `withdrawZoneMove`：甲撤回，`withdrawn`、有 `decidedAt`、沒有 `decidedBy`。乙撤回：403 `zone-move.not-proposer`。
- [ ] AC-0037-11 已經決定的搬移再退回、再撤回：409 `zone-move.not-proposed`，提出的人自己來也是 409。
- [ ] AC-0037-12 權限：這一張的五個操作，沒登入 401；只有 `core:read` 的人 403。有 `core:admin`、資料範圍是空的的人看得到每一件搬移和它們的區域名稱。
- [ ] AC-0037-13 稽核：提出、退回、撤回各一筆，種類 `zone-move`、帶新竹。提出那一筆有區域、原本和要去的上層、理由的長度，沒有理由的文字；退回那一筆有說明。
- [ ] AC-0037-14 資料庫（測試的輔助類別）：`decided_by` 寫成提出的人被 `CHECK` 拒絕；第二筆 `proposed` 被唯一索引拒絕；`to_parent_id` 等於 `zone_id` 被拒絕。
- [ ] AC-0037-15 區域樹的鎖：另一條連線拿著它的時候，`createZone`、`retireZone`、`reactivateZone` 都等它，放掉之後才回來；鎖在交易結束時放掉，不用另外放。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0037 smc-backend` 的輸出。
- migration 的內容（表、三條 `CHECK`、唯一索引、鎖的函數）。
