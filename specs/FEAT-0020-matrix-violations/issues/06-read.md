# 06: 讀：設備的比對、規則的結果、違規、矩陣上每一格幾筆

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03、票 04。只動 smc-backend。

**What to build:** `listDeviceComparisons`、`getDeviceComparison`、`listRuleComparisons`、`listMatrixViolations`、`getMatrixViolation`、`summarizeZoneMatrixViolations`。

## 不能動的

- 設備的比對和規則的結果跟著設備的區域管；違規跟著它歸屬的區域管。兩種不要混。
- 範圍外的和不存在的回一樣的 404（AUTHZ-13）；數字只數呼叫者看得到的。
- 權限由契約產生的介面帶著，controller 不寫。
- 規則的內容從 `compliance.pub_device_rule` 讀，不複製到這個模組。

## Backend

- [ ] AC-0020-56 設備的清單：`listDeviceComparisons` 的每一筆有契約寫的欄位；違規的規則最多的排最前面；分頁用 `nextPageToken`，`totalSize` 照 API-35。
- [ ] AC-0020-57 設備的清單的條件：`hasViolation`、`hasUndetermined`、`hasUnmappedDeviceZone`、`isPending`、`zoneId`，和 API-39 的三個，各自篩得對；一起給是「而且」。
- [ ] AC-0020-58 一台設備：`getDeviceComparison` 回〈例子〉的數字、`unmappedDeviceZones`（對照表對完是空的；拿掉 `trust` 之後有 `trust`）、`reach`（外面、對外服務區、內網）、`mapRevision`。資產存在但沒有規則集：404 `device-comparison.not-found`。
- [ ] AC-0020-59 規則的結果：`listRuleComparisons` 照設備、再照規則在設備上的順序排。`assetId`、`outcome`（可以給好幾個）、`reason` 各自篩得對：`reason` 給 `source-address-unreadable` 找得到 `r-108`（它是 `violating`）和 `r-112`；`outcome` 給 `undetermined` 找得到 `r-106` 和 `r-112`。
- [ ] AC-0020-60 設備的區域：設備在呼叫者的範圍外時，它不在 `listDeviceComparisons` 裡（`totalSize` 不計入）、它的規則不在 `listRuleComparisons` 裡、`getDeviceComparison` 是 404。
- [ ] AC-0020-61 違規的清單：`listMatrixViolations` 的每一筆有契約寫的欄位，最近比出來的在前，分頁和 `totalSize` 照慣例。
- [ ] AC-0020-62 標出區域對：〈例子〉比完之後清單有三筆；每一筆的 `cellSource`、`cellDestination`、`sourceLocation`、`destinationLocation`（區域的端點帶代碼和名稱，外面的 `kind` 是 `outside`）、`policy`、`excessServices` 和〈例子〉的第二張表一樣。（MVP-5 的第二個出場條件）
- [ ] AC-0020-63 違規的條件：`assetId`、`ruleId`；`sourceWithinZoneId` 給辦公室找得到 `r-105`；`isSourceOutside` 給 true 找得到 `r-108`、`r-109`；`destinationWithinZoneId` 給內網找得到 `r-105`、`r-109`；`isDestinationOutside`、`basis`、`state`、`hasFinding`、`zoneId` 和 API-39 的三個各自篩得對。
- [ ] AC-0020-64 違規歸屬的區域：資料範圍只有機房的人，清單只有 `r-105` 那一筆（`totalSize` 是 1），另外兩筆的 `getMatrixViolation` 是 404 `matrix-violation.not-found`。範圍只有台北的人看得到 `r-109` 那一筆，雖然它違反的那一格訂在內網。這兩個人都沒有 `fw-edge-01` 所在區域的範圍：`getDeviceComparison` 是 404，但違規上看得到設備的名稱。
- [ ] AC-0020-65 一筆違規：`getMatrixViolation` 回規則在設備上的寫法（`rule`：兩邊的位址、服務、設備的區域、三個只給人看的欄位、被用到幾次）、`allowedServices`（那一格放行的；封鎖時是空的）、兩邊的落點、原因和註記、`enforcement`、`collectedAt`、`isRulesStale`。
- [ ] AC-0020-66 矩陣上每一格幾筆：`summarizeZoneMatrixViolations` 照規格〈矩陣上每一格幾筆〉的三個例子，數字一樣；回 `matrixVersion`、`enforcement`、`pendingDeviceCount`；每一格另外有 `ruleCount`、`deviceCount`。一個端點的寫法不對或區域不存在：422 `zone-matrix-violation-summary.content-invalid`。41 個來源：400。
- [ ] AC-0020-67 誰能用：這一份的十一個操作，沒登入都是 401；讀的九個沒有 `connectivity:read` 是 403；`replaceDeviceZoneMap`、`createMatrixComparisonRun` 沒有 `connectivity:write` 是 403。
- [ ] AC-0020-68 讀取紀錄和 log：`getDeviceComparison`、`listRuleComparisons`、`listMatrixViolations`、`getMatrixViolation` 各留一筆讀取紀錄，種類和區域照契約的標記（規則的結果用 `device-rule`）。跑完這一份全部的測試，log 裡找不到〈例子〉的位址、`trust`、規則的名稱、發現的標題。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0020 smc-backend` 的輸出。
