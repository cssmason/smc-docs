# 03: 試算：一次試算、弱點、資產

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01；FEAT-0029 的票 01、03（引擎、弱點的分數）；FEAT-0030 的票 01、02（資產的公式、那張表）；FEAT-0031 的票 03（一筆發現算幾分）。只動 smc-backend。

**What to build:** `scoring.formula_trial` 和 `scoring.formula_trial_weakness`；背景的工作（排隊、一次跑一個、重啟接著做）；試算裡 `scoring` 自己算的兩段：每個弱點、每一台資產；三個操作：`startScoringFormulaChangeTrial`、`getScoringFormulaChangeTrial`、`listScoringFormulaChangeTrialWeaknesses`；`hasCurrentTrial`；送出時自己開的那一次。別的模組的三段在票 04：這一張先讓它們是空的，介面留好。

## 不能動的

- 試算什麼都不改：不寫 `scoring.weakness_score`、`scoring.asset_score`、`core` 的任何東西，不發事件。
- 用草稿的數字算一個弱點的程式，和核准之後重算用的是引擎裡同一個函數。
- 試算不套往下降的緩衝；已知被利用的至少是「高」照舊。
- 每一份修改只留最後一次試算。
- 數字是全公司的，只有筆數；會動的弱點的清單沒有資產和發現。
- 同一時間全系統只跑一個試算。

## Backend

- [ ] AC-0032-28 開始：作者對自己的草稿、有 `scoring:write` 的人對 `proposed` 的那一份開始試算：202，`state` 是 `queued`，`isAutomatic` false，`baseNumber` 是現行的那一版。別人的草稿是 404。內容不合是 422 `scoring-formula-change.content-invalid`。
- [ ] AC-0032-29 一份一個：同一份已經有一個在排隊或在跑，再開是 409 `scoring-formula-change-trial.running`。已經核准或退回的是 409 `scoring-formula-change-trial.change-decided`。
- [ ] AC-0032-30 排隊：兩份不同的修改先後開始試算，後開的在前一個完成之前是 `queued`；測試推背景的工作，兩個照先後完成。
- [ ] AC-0032-31 取代：同一份修改開始第二次試算之後，`getScoringFormulaChangeTrial` 回的是第二次的（排隊中，沒有數字），`hasCurrentTrial` 是 false；第一次的數字和它的弱點不在了。第二次完成之後讀到第二次的數字。
- [ ] AC-0032-32 弱點那一段：`weaknessCount` 是有分數的弱點數；`scoreChangedWeaknessCount`、`severityChangedWeaknessCount` 照草稿的數字和存著的比。沒有評分的弱點四組裡有一組的分數或嚴重度不一樣就算一個。被緩衝撐著的弱點（先做出一個）在任何草稿下都算換了嚴重度。
- [ ] AC-0032-33 資產那一段：`assetCount` 是有分數的資產數；`scoreChangedAssetCount`、`levelChangedAssetCount`、`assetLevelMoves` 照草稿的數字重算每一台、和存著的比。只動重大的門檻、分數落在新舊門檻之間的資產：分數沒變、等級有變，算在 `levelChangedAssetCount` 裡。只動資產的係數的草稿：弱點那一段是 0，資產那一段不是。
- [ ] AC-0032-34 例外的效果照算：有誤判的發現的資產、有補償控制的發現的資產，試算用的是「算得進去的」那一套（FEAT-0031）；只改 `residualRiskScores` 的草稿只讓有補償控制的資產動。
- [ ] AC-0032-35 會動的弱點：`listScoringFormulaChangeTrialWeaknesses` 只列分數或嚴重度會變的；順序是升了幾級由多到少、分數差得多的在前、識別碼；可以分頁；`movement` 可以帶好幾個。每一筆有弱點的編號和名稱、現在的和會是的。沒有評分的弱點有四組。試算還沒完成、或沒有試過：404 `scoring-formula-change-trial.not-found`。
- [ ] AC-0032-36 過期：內容在試算開始之後換過；現行的公式換了版；把時鐘撥過 `smc.scoring.trial-max-age`（預設 7 天）。三種各自讓 `isOutdated` 變成 true、`hasCurrentTrial` 變成 false；數字還讀得到。
- [ ] AC-0032-37 送出時自己開：送出時沒有算數的試算，自己開一個，`isAutomatic` 是 true，`startedBy` 是送出的人；已經有算數的就不開。
- [ ] AC-0032-38 重啟：試算跑到一半時停掉服務（測試丟掉那個工作），啟動之後它重新排進去、做完，數字和一次做完的一樣。
- [ ] AC-0032-39 失敗：一段丟出例外時 `state` 是 `failed`，`hasCurrentTrial` 是 false，log 一行只有識別碼；之後開得了新的。
- [ ] AC-0032-40 什麼都不改：一次試算前後，`scoring.weakness_score`、`scoring.asset_score`、`core.subject_severity`、`core.finding` 逐列相同，outbox 沒有多任何一列。刪掉草稿時試算和它的弱點一起刪。開始試算留一筆稽核紀錄。
- [ ] AC-0032-41 要附的數字（不當門檻）：照量測〈公式的修改〉的做法在 smc-backend 量：2 萬個弱點算一遍多久；30 萬台資產算一遍多久。和 SQL 這一層量到的並排（0.3 秒；6 到 7.5 秒）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0032 smc-backend` 的輸出。
- AC-0032-41 的數字和量的方法。
