# 02: 送出、收回、核准、退回：一條新的控制項生效

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；平台的前置工作第 2 項（POST 也認 `If-Match`）。只動 smc-backend。

**What to build:** 一份變更從草稿走到生效：作者送出，另一個有核准權限的人核准或退回，作者在決定之前可以收回。核准的那一刻，新的控制項才出現在規則庫，是第 1 版。自己送出的自己不能決定；核准的人核准的是他讀到的那一版；決定過的不再變。這張票做完，規則庫裡有東西了。

## 不能動的

- 契約：只實作 `submitControlChange`、`withdrawControlChange`、`approveControlChange`、`rejectControlChange`，並讓 `listControls`、`getControl`、`listControlVersions` 回得出資料；不改契約。
- 狀態和可以走的路以 `spec.md`〈變更〉的圖為準；被退回的不能回到草稿。
- 決定的人從交易的 `Actor` 拿，不從請求拿。「不是作者」在程式檢查，資料表另外有一條 `CHECK`；兩層都要。
- 核准時的五件事在同一筆交易（`spec.md`〈變更〉）：有一件寫不進去，就全部沒有發生。
- 好幾個拒絕的理由同時成立時回哪一個，照 `spec.md`〈變更〉的「檢查的順序」。
- 「同一個編號同時只有一份在等核准」由只管 `proposed` 的唯一索引擋最後一道；後端把它轉成 409，不是 500。

## Backend

- [ ] AC-0011-12 `submitControlChange`：回 200 和 `ETag`，`state` 是 `proposed`、有 `submittedAt`、`version` 多一。之後有 `compliance:read` 的每個人 `getControlChange` 和 `listControlChanges` 都看得到它。`listControls` 還是沒有那條控制項。
- [ ] AC-0011-13 送出時再檢查一次：兩份草稿寫同一個新編號，第一份送出成功，第二份送出回 409 `control.code-taken`，它還是草稿。
- [ ] AC-0011-14 `withdrawControlChange`：回 200，`state` 回到 `draft`、沒有 `submittedAt`；別人又看不到它了；作者可以換掉內容再送出。
- [ ] AC-0011-15 只有作者：別人（有 `compliance:write`）對一份等核准的變更做 `withdrawControlChange`、`replaceControlChange`、`deleteControlChange`、`submitControlChange`，都回 403 `control-change.not-author`，變更沒有變。對別人的草稿做 `submitControlChange` 是 404。
- [ ] AC-0011-16 `approveControlChange`（新增的）：回 200 和 `ETag`；變更的 `state` 是 `approved`，有 `decidedBy`、`decidedAt`、`controlId`，`resultVersion` 是 1。`getControl` 回那條控制項：編號、`status` 是 `active`、`activeVersion` 是 1、`definition` 是變更裡寫的、有 `effectiveAt`、`hasPendingChange` 是 `false`。`listControlVersions` 有一筆：第 1 版、`proposedBy` 是作者、`approvedBy` 是核准的人、`changeId` 是那份變更。
- [ ] AC-0011-17 職責分離：作者（同時有 `compliance:approve`）核准自己送出的變更回 403 `control-change.own-proposal`，退回也是；變更還是 `proposed`，沒有多出控制項。
- [ ] AC-0011-18 核准的是看到的那一版：沒帶 `If-Match` 回 428。核准的人讀了變更之後，作者收回、換掉內容、再送出；核准的人帶著原本的 `ETag` 核准回 412，什麼都沒生效。退回也一樣。
- [ ] AC-0011-19 `rejectControlChange`：回 200，`state` 是 `rejected`，有 `decidedBy`、`decidedAt`、`decisionComment`；沒有多出控制項。核准和退回沒寫 `comment` 都回 400，什麼都沒有變；核准的 `comment` 也讀得回來。
- [ ] AC-0011-20 決定之後不再變：核准過的再核准、再退回，退回過的再核准，都回 409 `control-change.not-proposed`；草稿拿去核准也是。核准的和退回的拿去換掉、刪掉、送出回 409 `control-change.not-draft`，收回回 409 `control-change.not-proposed`。
- [ ] AC-0011-21 `listControls`：生效的控制項照編號排、可以分頁；`q` 找編號或名稱（全形半形、大小寫不分）；`ruleType`、`severity` 可以給好幾個；`status` 沒給時只有 `active`；`hasPendingChange`；`sort` 的三種排法。每一筆有 `activeVersion`、`isBoundEverywhere`、`boundZoneCount`。
- [ ] AC-0011-22 資料庫自己擋的三件事（測試的輔助類別、`compliance` 的模組帳號）：`created_by` 是交易裡的人；把一份變更的 `decided_by` 寫成它的 `created_by` 被拒絕；同一個編號第二份 `proposed` 被拒絕。兩個請求同時核准同一份變更：一個成功，另一個回 409 或 412，控制項只有一條、版本只有一筆。
- [ ] AC-0011-23 稽核：送出、收回、核准、退回各交出一筆（種類 `control-change`，狀態從什麼變成什麼；退回帶原因）。核准另外交出一筆種類 `control` 的：新增、帶第 1 版的內容和變更的識別碼。被拒絕的不交出。`getControl`、`listControlVersions` 各留下一筆讀取紀錄；`listControls`、`listControlChanges` 不留。
- [ ] AC-0011-24 這張票的四個操作各有 401 和 403：沒有 `compliance:approve` 的人核准和退回都是 403 `auth.forbidden`，資安人員也是。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0011 smc-backend` 的輸出。
- `control_change` 的 `CHECK` 和兩個唯一索引寫成什麼；唯一索引擋下時後端回的是哪個代碼（哪一個測試）。
- 「檢查的順序」在程式的哪裡。
- 核准那一筆交易寫了哪幾張表。
