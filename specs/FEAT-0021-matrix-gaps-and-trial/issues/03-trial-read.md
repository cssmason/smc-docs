# 03: 試算：讀

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02。只動 smc-backend。

**What to build:** `getZoneMatrixChangeTrial`、`listZoneMatrixChangeTrialResults`。

## 不能動的

- 總數是全部設備的；清單和 `addedViolationCount`、`removedViolationCount` 只算歸在呼叫者資料範圍內的。兩種不要混。
- 範圍外的和不存在的回一樣的 404。

## Backend

- [ ] AC-0021-23 讀一次試算：`getZoneMatrixChangeTrial` 回契約寫的每一欄；還在算的時候 `comparedCount` 小於 `deviceCount`、`finishedAt` 沒有；沒試算過的變更回 404 `zone-matrix-change-trial.not-found`；別人的草稿回 404 `zone-matrix-change.not-found`。`listZoneMatrixChangeTrialResults` 對這兩種情況回的一樣。
- [ ] AC-0021-24 總數和範圍內的：資料範圍只有機房的人讀變更甲的試算，`totalAddedViolationCount` 是 2、`totalRemovedViolationCount` 是 1、`totalKeptViolationCount` 是 2，和範圍是全部的人看到的一樣；他的 `addedViolationCount` 是 0、`removedViolationCount` 是 1。範圍是全部的人兩組數字一樣。
- [ ] AC-0021-25 清單：`listZoneMatrixChangeTrialResults` 會多的排在會少的前面；每一筆有 `effect`、設備、規則的鍵和名稱、違反哪一格、多放行的服務、位置、歸在哪個區域；會少的那一筆有 `violationId`，是現在那一筆違規。
- [ ] AC-0021-26 清單的條件：`effect`、`assetId`、`zoneId` 和 API-39 的三個各自篩得對；分頁和 `totalSize` 照慣例。
- [ ] AC-0021-27 清單的範圍：範圍只有機房的人只看得到 `r-105` 那一筆（會少的）；範圍只有對外服務區的人只看得到會多的那兩筆。
- [ ] AC-0021-28 核准之後還讀得到：變更核准之後，兩個操作回的是核准之前最後那一次試算，內容沒有變。
- [ ] AC-0021-29 權限和紀錄：兩個操作沒登入 401、沒有 `connectivity:read` 403。`listZoneMatrixChangeTrialResults` 留一筆讀取紀錄（種類 `device-rule`）；`getZoneMatrixChangeTrial` 不留。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0021 smc-backend` 的輸出。
