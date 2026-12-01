# 03: 讀：弱點的情資、發現上的三個值、依已知被利用篩、給別的模組的

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02；FEAT-0027 的票 05（清單和明細）。只動 smc-backend。

**What to build:** `getWeakness` 的 `intel`；`listVulnerabilityFindings`、`getVulnerabilityFinding` 裡弱點多的三個值；`isKnownExploited` 這個條件和它的查法；`vuln.pub_weakness` 多的欄位。

## 不能動的

- 弱點和它的情資不受區域管轄，不留讀取紀錄；發現照 FEAT-0027。
- 回應裡沒有資料的那一項就是不帶那個欄位。
- 帶 `isKnownExploited=true` 的清單從那一組弱點開始查（規格〈清單帶 `isKnownExploited` 時怎麼查〉），不要寫成每一筆發現問一次它的弱點。
- 清單的每一個條件都是再縮小（API-37）。

## Backend

- [ ] AC-0028-28 弱點的情資：12 月 17 日之後 `getWeakness` 對 CVE-2099-0002：`intel.severityScore` 是 8.7、`4.0`、有向量，來源是評分庫（`sourceKind` 是 `threat-intelligence`），有 `receivedAt`；`severityScores` 三筆，順序是評分庫的 4.0、評分庫的 3.1、掃描器甲的 3.1；`exploitationProbability` 有分數、百分位、`scoredOn`（12 月 17 日）和來源；`isKnownExploited` 是 false，沒有 `knownExploited`，沒有 `isExploitAvailable`；有 `updatedAt`。
- [ ] AC-0028-29 每一種樣子：CVE-2099-0001 有 `knownExploited.listedOn`（12 月 10 日）和它的來源，`isExploitAvailable` 是 true。CVE-2099-0003 的評分 `version` 是 `3.x`、沒有 `vector`、來源的 `sourceKind` 是 `vulnerability-scan`。CVE-2099-0004 沒有 `exploitationProbability`。`scan-a:C-200` 的 `isExploitAvailable` 是 false。什麼情資都沒有的弱點：`intel` 只有 `isKnownExploited`（false）和空的 `severityScores`。
- [ ] AC-0028-30 名稱：`getWeakness` 對 CVE-2099-0001 的 `title` 是評分庫給的；CVE-2099-0003 還是編號。評分的來源沒有給名稱而清單有：用清單的。`scan-a:C-200` 的名稱不受情資影響。發現的清單和由發現開的任務上（`finding.subject.name`）跟著是新的名稱。
- [ ] AC-0028-31 來源過期：機率的來源超過預期的間隔沒有成功的批次：`exploitationProbability.source.isStale` 是 true，數字不變；評分的來源那一項的 `isStale` 是 false。新的一批進來之後回到 false。
- [ ] AC-0028-32 發現上的三個值：`listVulnerabilityFindings` 和 `getVulnerabilityFinding` 的 `weakness` 有 `isKnownExploited`、`cvssBaseScore`、`epssPercentile`；沒有評分、沒有機率的弱點不帶後兩個欄位。12 月 18 日的清單放行之後，沒有任何掃描的批次，F2、F6 的 `isKnownExploited` 就是 true（FINDING-C12）。
- [ ] AC-0028-33 依已知被利用篩：12 月 17 日之後 `isKnownExploited=true` 是 F5；12 月 18 日之後是 F2、F5、F6，最嚴重的在前、同一級先看到的在前；12 月 19 日之後是 F2、F6。`false` 是其餘還在的。`state` 兩個都給時，12 月 18 日多了已解決的 F1、F7。
- [ ] AC-0028-34 和別的條件一起（12 月 18 日的資料）：加 `zoneId`［機房］是 F5、F6；加 `assetId`［web-01］是 F2；加 `weaknessId`［CVE-2099-0001］是 F5。`severity`、`category`、`dataSourceId`、`isAuthenticated` 各一個測試，資料裡要有會被濾掉的。`sort=-firstSeenAt` 的順序對。範圍只有機房的人看到的只有機房的。`totalSize` 和清單一致；翻頁不重複、不漏。
- [ ] AC-0028-35 查法：帶 `isKnownExploited=true` 的清單，執行計畫用到弱點的部分索引和發現的（弱點、狀態、嚴重度、第一次看到、識別碼、區域）索引，沒有整張走排序的索引。已知被利用的弱點超過一千個時 log 有一行 WARN，只有數字。
- [ ] AC-0028-36 公開的 view：`scoring` 的帳號讀得到 `vuln.pub_weakness` 的 `cvss_base`、`cvss_version`、`epss_score`、`epss_percentile`、`known_exploited`、`exploit_available`、`intel_updated_at`；碰不到 `vuln.intel_source_record` 和 `vuln.weakness_attribute_source`。
- [ ] AC-0028-37 要附的數字（不當門檻）：300 萬筆發現、兩百個已知被利用的弱點。帶 `isKnownExploited=true` 的清單第一頁（兩種排序）和總筆數，範圍 1、20、100、全部區域各多久。和量測〈弱點的發現〉量到的 5、7、8、35 毫秒並排；最新的在前配這個條件那裡沒有量。
- [ ] AC-0028-38 誰能做：`getWeakness` 沒有登入 401、沒有 `vuln:read` 是 403；情資不因為呼叫者的範圍不同。任務處理人員讀任務看得到弱點的名稱，任務的回應沒有 `intel`。`getWeakness` 沒有讀取紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0028 smc-backend` 的輸出。
- AC-0028-37 的數字和量的方法。
