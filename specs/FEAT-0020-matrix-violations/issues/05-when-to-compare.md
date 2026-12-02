# 05: 什麼時候比、比對的紀錄

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03、票 04；FEAT-0019 的票 04（事件）。只動 smc-backend。

**What to build:** 把設備排進去比的七種起因；背景工作；`comparison_run`；`createMatrixComparisonRun`、`getMatrixComparisonRun`、`listMatrixComparisonRuns`；訂 `compliance` 的規則集事件和 `core` 的資產事件。

## 不能動的

- 每一件事只記「要比」，和造成它的修改在同一個交易；真的比在背景。
- 一台一個交易；一台失敗不擋別台。
- 背景工作用系統身分，明確把全部區域放進範圍（AUTHZ-17）。
- 訂閱者不照事件的內容做事，回頭讀現在的資料。

## Backend

- [ ] AC-0020-45 規則進來就比：上傳〈例子〉的規則、放行之後不做別的事，等背景工作做完：有一次比對，`trigger` 是 `rules`；`getDeviceComparison` 有數字，`matrixVersion` 是矩陣現在的版本，`isPending` 是 false。
- [ ] AC-0020-46 矩陣核准：核准一份變更的那一筆交易結束時，每一台有在比的設備 `isPending` 是 true，多一次比對，`trigger` 是 `matrix`、`deviceCount` 是全部的台數。做完之後每一台的 `matrixVersion` 是新的版本。
- [ ] AC-0020-47 對照表換了：只有那一台被排進去，`trigger` 是 `device-zone-map`。
- [ ] AC-0020-48 區域或網段變了：在機房底下新增一個區域「資料庫」，登記 `198.51.100.128/27`。指紋檢查的下一輪把每一台排進去（`trigger` 是 `zones`）；做完之後 `r-102` 的目的落點是資料庫，不是機房。什麼都沒變的那一輪不排任何一台。
- [ ] AC-0020-49 資產的事件：設備換區域之後，它的比對和每一條規則的結果的 `zoneId` 是新的區域（範圍只有舊區域的人讀 `getDeviceComparison` 是 404），違規的 `zoneId` 沒有變。資產退場：它的比對、規則的結果、違規都拿掉，發現解決。回到使用中：重新比。併入別台：舊的那一台的都拿掉，併進去的那一台重新比。
- [ ] AC-0020-50 手動：`createMatrixComparisonRun` 帶 `assetId` 回 202 和一次比對（`trigger` 是 `manual`、`deviceCount` 是 1、有 `requestedBy`）；不帶時 `deviceCount` 是呼叫者資料範圍內有在比的台數。設備在範圍外、或沒有規則：422 `matrix-comparison-run.asset-not-found`。上一次要求的還沒做完又要求：409 `matrix-comparison-run.already-running`。
- [ ] AC-0020-51 一次比對的數字：做完之後 `isFinished` 是 true、有 `finishedAt`，比了幾台、幾條規則、幾條違規的規則、多了和拿掉幾筆違規、登記和解決幾筆發現，和實際發生的一樣；結束時寫一筆稽核紀錄（種類 `matrix-comparison-run`）。`listMatrixComparisonRuns` 新的在前，`trigger` 和 `isFinished` 篩得對；`getMatrixComparisonRun` 不存在的識別碼回 404 `matrix-comparison-run.not-found`。
- [ ] AC-0020-52 不會重複、不會寫一半：兩個背景工作同時跑，每一台只被比一次。讓其中一台比到一半丟出例外：那一台的結果和違規一筆都沒有寫進去、它還在等，其他台照常做完。
- [ ] AC-0020-53 在等的時候又被要求：同一台 `isPending` 的時候又來兩個事件，只比一次。服務重啟之後還在等的會被比。同一個事件收到兩次，結果和收到一次一樣。
- [ ] AC-0020-54 每天一次：把時間撥到設定的那個時刻，每一台被排進去，`trigger` 是 `daily`。
- [ ] AC-0020-55 沒變就不改寫：什麼都沒變的重新比，每一條規則的結果那一列的 `updatedAt` 沒有變；違規只更新 `lastConfirmedAt` 和版本。附上假資料 300 台、合計 30 萬條規則全部比一次花多久（只是量，沒有門檻）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0020 smc-backend` 的輸出。
- AC-0020-55 的時間，和量的時候資料庫的大小。
