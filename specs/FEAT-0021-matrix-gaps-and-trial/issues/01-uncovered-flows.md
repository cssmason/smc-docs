# 01: 沒有政策管的流量

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0020 的票 03（比矩陣）和票 06（矩陣上每一格幾筆）。只動 smc-backend。

**What to build:** `listUncoveredFlows`、`summarizeUncoveredFlows`；`summarizeZoneMatrixViolations` 的每一對多 `uncoveredRuleCount`；`uncovered_flow` 多兩個索引。

## 不能動的

- 只算、只列歸在呼叫者資料範圍內區域的。
- 合起來的服務照 FEAT-0018 的寫法整理，用那一段，不另外寫。
- 規則的內容不進 log。

## Backend

- [ ] AC-0021-01 清單：規格〈例子〉的資料，`listUncoveredFlows` 有兩筆（`r-110`、`c-201`）；每一筆的最上層那一對是內網 → 對外服務區、位置是機房 → 對外服務區、歸在對外服務區、`pairCount` 是 1、`pairs` 是那一對、服務是那條規則的。最近比出來的在前。
- [ ] AC-0021-02 寬的規則：FEAT-0020 的 `w-1`（內網整個到內網整個）有一筆，最上層是內網 → 內網，`pairCount` 是 17，`pairs` 有 17 對；超過 20 對的規則 `pairs` 只有 20 對、`pairCount` 是實際的數字。
- [ ] AC-0021-03 條件：`assetId`、`ruleId`、`sourceWithinZoneId`（給機房找得到兩筆，給辦公室找不到）、`isSourceOutside`、`destinationWithinZoneId`、`isDestinationOutside`、`zoneId` 和 API-39 的三個各自篩得對。
- [ ] AC-0021-04 資料範圍：範圍只有對外服務區的人看得到兩筆；範圍只有機房的人一筆都看不到（`totalSize` 是 0）。
- [ ] AC-0021-05 預設封鎖時是空的：矩陣的 `defaultPolicy` 核准改成 `block`、重新比完之後，這張清單是空的；那兩條規則在違規的清單裡。
- [ ] AC-0021-06 判斷不了的時候留著：`r-110` 下一批的來源變成讀不出來的名稱，它那一筆還在；改回來之後還是同一筆。規則關掉或來源不再回報：那一筆拿掉。
- [ ] AC-0021-07 矩陣上的數字：`summarizeZoneMatrixViolations` 來源和目的都給 [外面、對外服務區、內網]，內網 → 對外服務區的 `uncoveredRuleCount` 是 2，其他是 0；來源給 [機房、辦公室]、目的給 [對外服務區]：2 和 0。範圍只有機房的人問：都是 0。
- [ ] AC-0021-08 這一對現在放行什麼：`summarizeUncoveredFlows` 問內網 → 對外服務區，回 2 條規則、2 台設備、服務是 tcp/443 和 tcp/8443、`isAnyService` 是 false、`isServiceListCapped` 是 false、`pairs` 是機房 → 對外服務區（2 條）。問機房 → 對外服務區一樣；問辦公室 → 對外服務區是 0 條、沒有服務。加上一條放行任意服務的規則之後 `isAnyService` 是 true。相接的埠（tcp/8000-8050 和 tcp/8051-8100 來自兩條規則）併成一段。
- [ ] AC-0021-09 錯誤、權限、紀錄：端點的寫法不對、區域不存在、兩邊都是外面，回 422 `uncovered-flow-summary.content-invalid`，`errors` 用 FEAT-0018 的代碼。兩個操作沒登入 401、沒有 `connectivity:read` 403。`listUncoveredFlows` 留一筆讀取紀錄（種類 `device-rule`）；`summarizeUncoveredFlows` 不留。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0021 smc-backend` 的輸出。
