# 03: 讀：規則集和規則

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02。只動 smc-backend。

**What to build:** 四個操作：`listDeviceRuleSets`、`getDeviceRuleSet`、`listDeviceRules`、`getDeviceRule`。

## 不能動的

- 權限由契約產生的介面帶著，controller 不寫（smc-backend 的 `AGENTS.md`）。
- 範圍外的和不存在的回一樣的 404（AUTHZ-13）。
- 規則的內容不進 log。

## Backend

- [ ] AC-0019-30 規則集的清單：`listDeviceRuleSets` 照 `collectedAt` 新的在前，每一筆有契約寫的欄位；一台資產有兩份規則集時只列目前的那一份；對不到資產的也列。分頁用 `nextPageToken`，`totalSize` 照 API-35。
- [ ] AC-0019-31 條件：`assetId`、`dataSourceId`、`isMatched`、`isStale`、`hasReadIssue`、`zoneId`，和 API-39 的 `withinZoneId`、`zoneEnvironment`、`zoneCloudProvider`，各自篩得對；兩個一起給是「而且」。`zoneId` 不含下層，`withinZoneId` 含。
- [ ] AC-0019-32 資料範圍：範圍外設備的規則集不在清單裡、`totalSize` 不計入；`getDeviceRuleSet` 和 `listDeviceRules` 回 404 `device-rule-set.not-found`，`getDeviceRule` 回 404 `device-rule.not-found`。範圍裡沒有「未分區」的人看不到對不到資產的。
- [ ] AC-0019-33 一份規則集：`getDeviceRuleSet` 回〈例子〉的那些數字、`contentRevision`、`isCurrent`、`ingestRunId`；`deviceZones` 照名稱排。不存在的識別碼回 404。
- [ ] AC-0019-34 規則的清單：`listDeviceRules` 照位置排，沒有位置的在最後、照鍵排。條件 `action`（可以給好幾個）、`isEnabled`、`hasReadIssue`、`isGone` 各自篩得對；不帶 `isGone` 時還在的和不在了的都列，帶 false 只列還在的。
- [ ] AC-0019-35 一條規則的欄位：`r-104` 的服務是 tcp/22、tcp/3389、tcp/8000-8100 三段；`r-108` 的 `sourceAddresses` 有一個 `unreadable` 和一個 `cidr`、`unreadableServices` 是 `partner-api`；`r-106` 的目的是 `fqdn`。來源沒給的欄位（`position`、`isLogged`、`hitCount`、`lastHitAt`、`comment`）在回應裡不出現，不是 `null` 也不是 0。
- [ ] AC-0019-36 一條規則：`getDeviceRule` 回和清單裡同一筆一樣的內容。
- [ ] AC-0019-37 太舊：規則集的 `collectedAt` 超過設定值（預設 7 天）時 `isStale` 是 true，剛好在裡面是 false；改設定值之後不用重新匯入就照新的算。
- [ ] AC-0019-38 誰能讀：四個操作沒登入 401、沒有 `compliance:read` 403。有 `compliance:read`、沒有 `core:admin` 的人讀得到規則，上傳不了（FEAT-0006 的 403）。
- [ ] AC-0019-39 讀取紀錄：四個操作各留一筆，種類和區域照契約的標記；`listDeviceRules` 一頁 50 條是一筆紀錄、帶 50 個識別碼。回 404 的不留。
- [ ] AC-0019-40 內容不進 log：跑完這張票全部的測試，log 裡找不到〈例子〉的任何一個位址、`grp-partners`、`partner-api`、規則的名稱和註解。
- [ ] AC-0019-41 文字原樣：名稱是 `=cmd()`、註解是 `<script>alert(1)</script>` 的規則，存進去和讀回來一個字都沒變。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0019 smc-backend` 的輸出。
