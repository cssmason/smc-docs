# 04: 核准和退回一批；核准之後評估一次

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03。FEAT-0011 的票 02（核准一份變更）、04（修改和版本）；FEAT-0014 的票 01（核准之後重評）。只動 smc-backend。

**What to build:** `approveControlChangeSet`、`rejectControlChangeSet`。核准時整批在一筆交易裡生效，接著開一筆評估。

## 不能動的

- 每個成員生效時做的事，用 FEAT-0011 核准一份變更的那一段程式（建立或多一版、控制項的 `version` 加一、那一條的稽核紀錄），不另外寫一份。
- 整批一筆交易：有一個成員不能生效，就什麼都不生效。
- 成員照編號的順序生效。
- 一批只開一筆評估，寫著 `changeSetId`，不寫 `controlId`。要評哪些設備由背景工作算（FEAT-0014），不在核准的請求裡算。
- 核准的人不能是作者：程式檢查一次，批次上的 `CHECK` 是第二層。
- 不看資料範圍：批次沒有區域規則。

## Backend

- [ ] AC-0017-37 核准：另一個有 `compliance:approve` 的人帶 `If-Match` 和說明核准規格〈例子〉的批次，回 200，狀態 `approved`。`GR-CFG-002` 是第 2 版，嚴重度 `high`、`maxIdleMinutes` 的預設值 10；`GR-CFG-003` 和 `GR-FW-001` 存在、生效中、第 1 版；`GR-CFG-001` 還是第 1 版。三個成員都是 `approved`，`decidedBy` 是他、`decisionComment` 是那一句，`resultVersion` 各是 2、1、1。`listControlVersions` 讀 `GR-CFG-002` 的第 2 版：`changeId` 是那一筆成員，送的人是批次的作者，核准的人是他。
- [ ] AC-0017-38 一起生效或都不生效：批次送出之後，測試用輔助類別直接在資料表放一條編號是 `GR-FW-001` 的控制項（不經過變更）。核准回 409 `control-change-set.entries-blocked`，`errors` 是 `/entries/3` 的 `control.code-taken`；批次還是 `proposed`，`GR-CFG-002` 還是第 1 版，`GR-CFG-003` 不存在，沒有多出評估。
- [ ] AC-0017-39 自己不能決定：作者同時有 `compliance:approve`，核准或退回自己的批次，都回 403 `control-change-set.own-proposal`，批次沒有變。資料庫這一層：直接把批次的 `decided_by` 寫成作者，被 `CHECK` 拒絕。
- [ ] AC-0017-40 核准的是他讀到的那一版：核准的人讀了批次之後，作者收回再送出；他拿原本的 `If-Match` 核准，回 412。沒帶 `If-Match` 是 428；沒有寫說明是 400。三種之後批次都沒有變。
- [ ] AC-0017-41 狀態不對：對草稿、已核准、已退回的批次核准或退回，回 409 `control-change-set.not-proposed`。同一批同時核准兩次：一個 200，另一個 409 或 412；`GR-CFG-002` 只多一版，評估只多一筆。
- [ ] AC-0017-42 評估一次：核准之後 `listEvaluationRuns` 正好多一筆，`trigger` 是 `control`、`changeSetId` 是這一批、沒有 `controlId`；批次的 `evaluationRunId` 是它。跑完之後：`GR-CFG-002` 適用的每一台各有一筆用新的預設值評的結果；`GR-CFG-003` 的結果標著只觀察，它不合格的那一台沒有多出發現；同時適用兩條的那一台只被評一次（`deviceCount` 算一台）。
- [ ] AC-0017-43 不看資料範圍：一個區域都沒有、有 `compliance:approve` 的人核准得了例子的批次。
- [ ] AC-0017-44 退回：帶說明退回，回 200，狀態 `rejected`；三個成員都是 `rejected`、帶同一句說明。規則庫沒有變，沒有多出評估。之後用同一份檔案再建一批，建得起來、也送得出去。
- [ ] AC-0017-45 核准時再檢查一次：批次在 11 月 26 日送出；把時鐘撥到 12 月 27 日再核准，回 422 `control-change-set.content-invalid`，`errors` 是 `/entries/2/definition/observeUntil` 的 `control.observe-until-invalid`。什麼都沒生效，批次還是 `proposed`。
- [ ] AC-0017-46 誰能做：兩個操作沒登入 401；沒有 `compliance:approve` 是 403，即使他有 `compliance:write`。對別人還沒送出的草稿是 404。
- [ ] AC-0017-47 稽核：AC-0017-37 之後多四筆。一筆種類 `control-change-set`：說明、評估的識別碼。三筆種類 `control`，各指到一條控制項：兩條新增的帶內容，`GR-CFG-002` 帶改前和改後；「誰」都是核准的人，內容裡有成員和批次的識別碼。沒有多出種類是 `control-change` 的紀錄。退回多一筆，帶說明。
- [ ] AC-0017-48 核准之後同一份檔案再送：檔案 A 的四筆回 422 `control-change-set.no-change`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0017 smc-backend` 的輸出。
- 一次量測，只附數字：200 筆的一批（100 筆修改、100 筆新增）核准那一個請求多久，其中稽核紀錄花多久。規格寫的是 SQL 這一層、不含稽核：28 毫秒。
