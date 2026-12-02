# 02: 涵蓋的數字

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01；FEAT-0010 的票 01（筆數操作的做法和 `CountResult`）；FEAT-0015 的票 02（比率操作的做法）；FEAT-0026 的票 05（`core.pub_asset` 的關鍵度）；FEAT-0006 的票 01（`core.pub_data_source`）。只動 smc-backend。

**What to build:** `vuln.zone_scan_coverage`（每個區域、每一種類型、每一級關鍵度一列，五個數字）和 `vuln.scan_coverage_state`；整份重算的那一句和背景的工作 `vuln.scan-coverage`；`getScanCoverageRate`、`listScanCoverageRates`、`countAssetScanCoverage`。

## 不能動的

- 存的數字是整份重算的，一個交易：不要一筆一筆跟著改。它會隨著日子過去自己變，沒有哪一筆寫入可以觸發。
- 三個操作都讀存的數字；不要在某個條件下改成現算，那樣兩個請求的數字會不是同一刻的。
- 「最近」和「很久」怎麼分、哪些資產算在用，只有一段程式，票 03 的清單用同一段。
- 回應的 `countedAt` 是算的時間，不是回答的時間。
- 工作沒有登入的人：身分是工作的名稱，範圍明確給全部的區域（AUTHZ-17）；沒有給範圍時它一列都算不到，不是「預設全部」。
- log 只有列數和時間。

## Backend

- [ ] AC-0034-13 兩張表：`vuln.zone_scan_coverage` 的區域、類型、關鍵度合起來唯一，空的類型和空的關鍵度也算一個值（同一個區域不會有兩列「沒有類型、未分級」）；標準的 row policy，沒有設 `app.zones` 時一列都讀不到。`CHECK` 擋得下：負的數字、三類加起來不等於在用的、登入的比最近的多。`vuln.scan_coverage_state` 只有一列。
- [ ] AC-0034-14 重算是一個交易：刪掉舊的、放進新的、寫下算的時間和用的天數。重算的交易還沒結束時，另一個連線讀到的是整份舊的；結束之後是整份新的。
- [ ] AC-0034-15 算哪些資產：只算 `core.pub_asset` 裡在用的（`active`）；可能已不存在、已經退場、已經併入別台的不算，不管有沒有被掃過。每一台剛好在三類裡的一類；對不到資產的主機不在任何一個數字裡。
- [ ] AC-0034-16 什麼時候算：照間隔（`smc.vuln.scan.coverage-refresh`，預設一小時）；一批掃描結果放行、做完之後一次；啟動時上一次已經超過間隔就算一次。正在算的時候再被要求兩次：算完只再算一次。
- [ ] AC-0034-17 兩個實例同時要算：只有一個在算，另一個不等、不報錯（advisory lock）；兩個都跑完之後表是對的。
- [ ] AC-0034-18 存的等於現算的：下面每一件事之後重算一次，五個數字在三種分法、和不分的時候，都等於把 `core.pub_asset` 和 `vuln.asset_scan` 接起來現算的：一批掃描結果、資產多一台、退場、恢復、換類型、換關鍵度、換區域、兩台合併、時鐘往後撥到一台滑出 30 天。
- [ ] AC-0034-19 時間的邊界：最後一次掃剛好 30 天前算最近，多一秒算很久沒掃；最後一次登入掃一樣。改了 `smc.vuln.scan.recent-days` 之後，下一次重算照新的天數，回應的 `windowDays` 跟著變。
- [ ] AC-0034-20 `getScanCoverageRate`：規格〈例子〉1 月 25 日管理者讀：9、2、1、3、4，`windowDays` 30，`countedAt` 是重算的時間，`hasAny` 是 true。2 月 5 日、2 月 15 日重算之後的五個數字和規格的表一樣。
- [ ] AC-0034-21 `getScanCoverageRate` 的條件：`assetType=server` 是 4、1、1、2、1；`criticality=critical` 是 3、0、0、2、1；`withinZoneId` 是內網是 6、1、0、2、3；`zoneId` 是辦公室是 1、1、0、0、0（不含下層）；環境和雲端照 API-39。條件之間是「而且」。
- [ ] AC-0034-22 範圍：只看得到對外服務區的人是 1、1、1、0、0；看不到任何區域的人五個數字都是 0、`hasAny` 是 false；`zoneId`、`withinZoneId` 是看不到的區域照 API-39。在用的資產是 0 時回應沒有比率可算，五個數字都是 0。
- [ ] AC-0034-23 `sources`：送掃描結果的來源有幾個、幾個過期、最久沒更新的那一個最後一次成功的時間，和 FEAT-0033 的筆數操作回的一樣。
- [ ] AC-0034-24 `listScanCoverageRates` 的三種分法：〈例子〉的三列，每一組的五個數字和順序都和規格的表一樣；沒有類型的、未分級的那一組沒有 `key`；區域的每一組有 `name`；「內網」不在裡面；`totalSize` 是 6、6、5。條件和 `getScanCoverageRate` 的一樣（`scripts/check.sh` 會比）。
- [ ] AC-0034-25 `listScanCoverageRates` 的順序和分頁：預設比率低的在前、一樣時沒被最近掃到的多的在前；`sort=-uncoveredCount` 依類型時伺服器第一，其餘的順序不變；兩種排法在同分時都照規格寫的順序（區域照名稱、類型和關鍵度照代碼、沒有 `key` 的在一樣的裡面最後）。可以分頁；每一頁帶 `countedAt` 和 `windowDays`。沒有給 `groupBy` 是 400。
- [ ] AC-0034-26 `countAssetScanCoverage`：〈例子〉帶 `coverage=never`、`coverage=stale` 是 7；依 `coverage` 分是 `never` 4、`stale` 3；依區域分是台北 2、未分區 2、機房 2、新竹 1；依類型、依關鍵度分的數字和例子對得起來。`countedAt` 是重算的時間。條件和清單的一樣（`scripts/check.sh` 會比）。
- [ ] AC-0034-27 數字和清單對得起來：重算之後、中間沒有變動時，`countAssetScanCoverage` 的總數等於同一組條件的 `listAssetScanCoverage` 的 `totalSize`（條件各種組合抽幾組）；`getScanCoverageRate` 的 `recentCount` 等於清單帶 `coverage=recent` 的 `totalSize`，`assetCount` 等於不帶條件的。（清單在票 03；這一條在兩張票都好了之後才過。）
- [ ] AC-0034-28 三個操作沒登入是 401、沒有 `vuln:read` 是 403，而且在看條件之前就回；都不留讀取紀錄。重算寫一行 INFO 的 log（幾列、多久），沒有稽核。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0034 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測並排：30 萬台資產重算一次多久；三個操作在五種範圍、三種分法各多久；現算的那一句在全部區域多久（量測是 0.24 到 0.29 秒，這是存起來的理由）。
- 兩把 advisory lock 的編號記在哪裡。
