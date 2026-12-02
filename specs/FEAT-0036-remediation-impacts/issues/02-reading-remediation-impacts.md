# 02: 讀：修法的排行、一個修法降多少、資產上先做哪一個修法

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01；FEAT-0030 的票 03（`getAssetScore`）；FEAT-0035 的票 03（`vuln.pub_remediation`）。只動 smc-backend。

**What to build:** `listRemediationImpacts`、`getRemediationImpact`；`getAssetScore` 的回應多 `whatIfByFix`。

## 不能動的

- 排行和一個修法的數字都是把存的列加起來，不在讀的時候重算；`whatIfByFix` 相反，是被問的時候從現在的發現算的（和 `whatIf` 一樣）。
- 只算「呼叫的人看得到、而且符合請求的區域條件」的區域裡的列。
- 修法的名稱從 `vuln.pub_remediation` 讀；`scoring` 不讀 `vuln` 的表。
- 沒有範圍的上限：不要加「太大就不算」。
- 兩個新的操作不留讀取紀錄；`getAssetScore` 照舊留。
- 修法的名稱不進 log。

## Backend

- [ ] AC-0036-18 `listRemediationImpacts`，規格〈例子〉1 月 26 日：管理者、第三個人、管理者帶 `zoneId` 是機房，三種讀法的六個數字和表上一樣；`remediation` 有識別碼、種類、`code`、`title`；`totalSize` 是 1。
- [ ] AC-0036-19 順序：3 月 10 日 RM1（97）在 RM2（53）前面。`sort=asset-count`、`sort=level-lowered-asset-count` 各照自己的數字，大的在前；一樣時照 `scoreReduction`，再照修法的識別碼（另外的例子：RM1 和 RM3）。
- [ ] AC-0036-20 降 0 分的修法在清單上、排在降分的後面。
- [ ] AC-0036-21 區域的條件：`zoneId` 是那個區域自己的，`withinZoneId` 連同底下的，`zoneEnvironment`、`zoneCloudProvider` 照 API-39，都和資料範圍取交集。帶 `zoneId` 是辦公室：空的清單、`totalSize` 0。
- [ ] AC-0036-22 範圍：只看得到一個區域的人只算那個區域的資產；看不到任何區域的人是空的。
- [ ] AC-0036-23 分頁：一頁 50 個，資料沒有變的時候翻到底不漏不重，三種排序都一樣；`totalSize` 數到一萬，超過時 `isTotalSizeCapped` 是 true。
- [ ] AC-0036-24 只列種類 `remediation` 的修法；`scoring` 的帳號讀得到 `vuln.pub_remediation`、讀不到 `vuln.remediation`。
- [ ] AC-0036-25 `getRemediationImpact`：六個數字和排行上那一列一樣；收同樣的區域條件；修法存在、範圍內沒有列時回六個 0；不存在的識別碼是 404 `remediation.not-found`。
- [ ] AC-0036-26 兩個操作：沒登入 401；沒有 `scoring:read` 403；讀過之後讀取紀錄沒有多一筆。有 `scoring:read`、沒有 `vuln:read` 的人讀得到名稱和數字。
- [ ] AC-0036-27 `getAssetScore` 的 `whatIfByFix`，〈例子〉1 月 26 日：web-01 一筆（RM1、2 筆、`scoreIfDone` 69、`levelIfDone` 是 `high`）；dc-01 一筆（RM1、2 筆、0、沒有 `levelIfDone`）；fw-01 是空的陣列。另外的例子 web-01 兩筆：RM1（69）在 RM3（85）前面。
- [ ] AC-0036-28 `whatIfByFix` 最多是公式定義的 `whatIfSize` 個，降最多的在前、一樣時照識別碼。它是被問的時候算的：佇列停著、存的列還沒跟上時，它已經照現在的發現。
- [ ] AC-0036-29 排行等於一台一台的加總：〈例子〉每一步之後（佇列跑完），排行的每一列等於範圍內每一台資產用引擎現算的、照修法加起來的結果。
- [ ] AC-0036-30 索引：排行的那一句和一個修法的那一句，計畫裡走（區域、修法）的索引，而且只讀索引。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0036 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測並排：排行的第一頁、後面的一頁、一個修法降多少，在五種範圍各多久。量測在全部區域是 0.36 秒、0.35 秒、16 毫秒。
- 兩句查詢的 `EXPLAIN`（全部區域、20 個區域）。
