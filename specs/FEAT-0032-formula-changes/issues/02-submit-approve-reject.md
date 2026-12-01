# 02: 送出、收回、核准、退回

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01。核准要看試算的那一條（AC-0032-22）要票 03；核准之後的重算在票 05，這一張只到「新的一版生效、重算的紀錄多一列」。只動 smc-backend。

**What to build:** 四個操作：`submitScoringFormulaChange`、`withdrawScoringFormulaChange`、`approveScoringFormulaChange`、`rejectScoringFormulaChange`；核准時 `scoring.formula` 多一列；`getScoringFormula` 多 `changeId` 和 `isRecalculating`。

## 不能動的

- 自己提的不能自己核准、也不能自己退回。後端每一次都檢查，資料庫的 `CHECK` 是第二道。
- 一次只有一份在等核准。
- 核准的人核准的是他讀到的那一版（`If-Match`）。
- 沒有「完成而且沒過期」的試算就不能核准。
- 核准在一個交易裡：公式的新的一列、修改的狀態、重算的紀錄、稽核紀錄，要嘛都有、要嘛都沒有。
- 生效就是核准的那一刻；沒有排定的日期，沒有收回核准。
- 被退回和核准過的修改只能讀。

## Backend

- [ ] AC-0032-14 送出：作者送出草稿，狀態變成 `proposed`，`submittedAt` 有值。不是作者是 403 `scoring-formula-change.not-author`；不是草稿是 409 `scoring-formula-change.not-draft`。
- [ ] AC-0032-15 送出時再檢查：內容和現行的一樣是 422 `scoring-formula-change.no-change`；`baseNumber` 已經不是現行的是 409 `scoring-formula-change.stale`；狀態都沒有變。
- [ ] AC-0032-16 一次一份：已經有一份 `proposed` 時，另一份送出是 409 `scoring-formula-change.pending-exists`。兩個人同時送出各自的草稿（兩條連線），只有一份變成 `proposed`。
- [ ] AC-0032-17 收回：作者收回 `proposed` 的那一份，變回 `draft`，又只有他看得到；之後別的草稿送得出去。不是作者是 403；不在等核准是 409 `scoring-formula-change.not-proposed`。
- [ ] AC-0032-18 核准：有 `scoring:approve`、不是作者的人，帶 `If-Match` 和一段話核准：200，狀態 `approved`，`resultNumber` 是現行的加 1，`decidedBy`、`decidedAt`、`decisionComment` 有值。沒帶 `If-Match` 是 428，帶舊的是 412；沒有寫話是 400。
- [ ] AC-0032-19 核准之後的公式：`getScoringFormula` 回新的那一版：`number` 加 1、`definition` 是那一份的內容、`changeId` 是那一份、`effectiveAt` 是核准的時刻。第 1 版的回應沒有 `changeId`。前一版的那一列還在。
- [ ] AC-0032-20 自己不能決定自己的：同時有兩個角色的人核准自己提的是 403 `scoring-formula-change.own-proposal`，退回自己提的也是；狀態不變。
- [ ] AC-0032-21 核准時再檢查：不在等核准是 409 `scoring-formula-change.not-proposed`；現行的已經不是它對著的那一版是 409 `scoring-formula-change.stale`；內容不合（測試直接改資料庫裡的內容）是 422。
- [ ] AC-0032-22 核准要有試算：沒有試過、試算還在排隊或在跑、試算過期、試算失敗，核准都是 409 `scoring-formula-change.trial-required`，狀態不變。
- [ ] AC-0032-23 上一次還沒做完：有一列原因是 `formula`、狀態是 `running` 的重算時，核准是 409 `scoring-formula-change.recalculation-running`。
- [ ] AC-0032-24 一個交易：讓寫重算紀錄的那一步失敗（測試替換那個元件），核准回 500，公式沒有新的一列、修改還是 `proposed`、沒有稽核紀錄。
- [ ] AC-0032-25 退回：不是作者的人帶 `If-Match` 和原因退回：狀態 `rejected`，之後換掉、送出、核准、退回都是 409，試算是 409 `scoring-formula-change-trial.change-decided`。退回之後別的草稿送得出去。
- [ ] AC-0032-26 分數關著（`smc.scoring.enabled` 是 false）：送出、核准照常，公式換版；沒有重算的紀錄，`isRecalculating` 是 false。
- [ ] AC-0032-27 稽核：送出、收回、核准、退回各一筆（種類 `scoring-formula-change`，狀態從什麼變成什麼；核准和退回帶那段話）。核准另外一筆，種類 `scoring-formula`：第幾版變成第幾版、每個改了的設定的改前改後、修改的識別碼、那一份試算的數字；「誰」是核准的人。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0032 smc-backend` 的輸出。
