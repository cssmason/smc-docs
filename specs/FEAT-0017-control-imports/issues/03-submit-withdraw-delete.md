# 03: 送出、收回、刪除；成員不能單獨動

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01、02。FEAT-0011 的票 02（送出和核准）。FEAT-0011〈平台要先做的事〉第 2 項（POST 也認 `If-Match`）；平台的前置工作第 2、3 項（advisory lock 的編號有地方登記、409 能帶 `errors`）。只動 smc-backend。

**What to build:** `submitControlChangeSet`、`withdrawControlChangeSet`、`deleteControlChangeSet`。成員的狀態由資料庫跟著批次改。FEAT-0011 的六個操作對成員回 409 `control-change.in-set`。

## 不能動的

- 成員對批次的外鍵是兩欄，`(change_set_id, state)` 對 `control_change_set (id, state)`，`ON UPDATE CASCADE`、`ON DELETE CASCADE`。改狀態只改批次那一列；不要另外寫一句去改成員的 `state`。寫法照 `docs/measurements/2026-11-23-postgres18/d14-setup.sql`。
- 改批次狀態的那一段不要先把成員讀進 Hibernate：它們的 `state` 是資料庫改的。改完要用成員就重新讀。
- 送出之前先拿送出批次用的那一把 advisory lock（交易結束才放）。單獨一份變更的送出不拿。
- 「同一條控制項只有一份在等」靠 FEAT-0011 的兩個唯一索引。送出之前逐筆看一次是為了說得出是哪幾筆；那一句被索引拒絕時，一樣回 409 `control-change-set.entries-blocked`，不是 500。
- 模組裡沒有「單獨刪掉一個成員」「把成員移出批次」的路。資料庫不擋這兩件事。
- 送出不開試算。

## Backend

- [ ] AC-0017-25 送出：作者送出規格〈例子〉的批次，回 200，狀態 `proposed`、有 `submittedAt`、`version` 多一；三個成員用 `getControlChange` 讀都是 `proposed`。三個成員的 `getControlChangeTrial` 都是 404：沒有開試算。規則庫沒有變。
- [ ] AC-0017-26 送出時有成員被擋住：批次建好之後，`GR-CFG-002` 經過另一份變更核准多了一版，另外有一份單獨的變更要新增 `GR-CFG-003`、正在等核准。送出回 409 `control-change-set.entries-blocked`，`errors` 是 `/entries/1` 的 `control-change.stale` 和 `/entries/2` 的 `control.code-taken`；批次和三個成員都還是 `draft`。另外兩種各測一次：現有的控制項有另一份在等核准，是 `control-change.pending-exists`；控制項被退役，是 `control.retired`。
- [ ] AC-0017-27 送出時內容不再成立：把時鐘撥到 12 月 27 日再送出例子的批次，回 422 `control-change-set.content-invalid`，`errors` 是 `/entries/2/definition/observeUntil` 的 `control.observe-until-invalid`；都還是 `draft`。
- [ ] AC-0017-28 批次在等核准時：對 `GR-CFG-002` 送出另一份單獨的變更，回 409 `control-change.pending-exists`；送出一份新增 `GR-CFG-003` 的單獨變更，回 409 `control.code-taken`；另一批帶著 `GR-CFG-002` 的送出，回 409 `control-change-set.entries-blocked`，那一筆是 `control-change.pending-exists`。這三種起草都可以。
- [ ] AC-0017-29 同時送出：兩批各有二十幾個成員，共用一條現有的控制項和一個新的編號，而且在兩批裡的位置一頭一尾相反；兩個請求同時送出，重複五十次。每一次都是一批 200、另一批 409 `control-change-set.entries-blocked`；沒有 500，沒有哪一個請求等超過一秒。成功的那一批成員都是 `proposed`，另一批都是 `draft`。
- [ ] AC-0017-30 收回：作者收回，回 200，狀態 `draft`、成員都是 `draft`；之後對 `GR-CFG-002` 的另一份變更送得出去。對草稿、已核准、已退回的批次收回，回 409 `control-change-set.not-proposed`。
- [ ] AC-0017-31 刪除：作者帶 `If-Match` 刪掉草稿，回 204；批次是 404，三個成員的 `getControlChange` 也是 404；其中一個成員原本有一份試算，一起不見。等核准的、已決定的批次，回 409 `control-change-set.not-draft`。沒帶 `If-Match` 是 428，版本不對是 412。
- [ ] AC-0017-32 只有作者：另一個有 `compliance:write` 的人對等核准的批次收回，回 403 `control-change-set.not-author`；他對別人的草稿送出或刪除，回 404。三個操作沒登入 401、沒有 `compliance:write` 403。
- [ ] AC-0017-33 成員不能單獨動：作者對草稿的成員叫 `replaceControlChange`、`deleteControlChange`、`submitControlChange`，對等核准的成員叫 `withdrawControlChange`；另一個有 `compliance:approve` 的人對等核准的成員叫 `approveControlChange`、`rejectControlChange`：六個都是 409 `control-change.in-set`，批次和成員都沒有變。另一個人對等核准的成員叫 `withdrawControlChange`，是 403 `control-change.not-author`：先看是誰。
- [ ] AC-0017-34 成員可以單獨試算：作者對草稿的一筆成員叫 `startControlChangeTrial`，回 202；`getControlChangeTrial` 讀得到它。別人對這一筆是 404。
- [ ] AC-0017-35 成員跟著批次（資料庫這一層，用測試的輔助類別）：直接把一個成員的 `state` 改成 `approved`，被外鍵拒絕；直接改批次的 `state`，三個成員跟著。送出、收回、送出、退回之後，每一步三個成員的 `state` 都等於批次的。
- [ ] AC-0017-36 稽核：送出、收回、刪除各多一筆，種類 `control-change-set`，帶狀態從什麼變成什麼；沒有多出種類是 `control-change` 的紀錄。AC-0017-26 被擋下的沒有紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0017 smc-backend` 的輸出。
- AC-0017-29 另外不拿 advisory lock 跑一次，附兩種的結果：有幾次是死結、最久等多久。規格寫的是 SQL 這一層量到的。
