# 02: 依資產的關鍵度篩、排、數

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；FEAT-0027 的票 05（發現的清單）；FEAT-0033 的票 02（`countVulnerabilityFindings`）。只動 smc-backend。

**What to build:** `listVulnerabilityFindings` 和 `countVulnerabilityFindings` 的兩個條件 `assetCriticality`、`hasAssetCriticality`；排序 `assetCriticality`；回應的 `assetCriticality`；規格〈清單怎麼查〉的那幾條路；補填沒做完時的 409。

## 不能動的

- 資料範圍照舊：看不到的區域的發現不出現，也不算進 `totalSize` 和筆數。
- 篩的、排的、回應裡寫的，是發現帶著的同一個值；不在讀的時候去接資產的級別。
- 沒有帶這兩個條件、也不是照關鍵度排的請求，查法和結果完全照舊。
- 筆數等於清單：同樣的條件，筆數操作的總數等於清單的 `totalSize`（一萬以內）。

## Backend

- [ ] AC-0039-12 規格〈例子〉甲的那張表，前八列條件各回表上的那幾筆、照表上的順序；`totalSize` 是筆數。
- [ ] AC-0039-13 帶 `weaknessId`（CVE-2099-0001）和 `assetCriticality=critical` 是 G1；帶 `assetId`（pc-17）和 `hasAssetCriticality=false` 是 G6、G7；帶 `state=resolved&assetCriticality=critical`，G1 解決之後找得到它。
- [ ] AC-0039-14 `sort=assetCriticality`：G2、G1、G3、G4、G5、G6、G7（沒有分級的在最後）；再帶 `severity=high` 是 G1、G4、G5；`pageSize` 是 2 翻到底不漏不重、順序一樣。
- [ ] AC-0039-15 `sort=-firstSeenAt` 帶 `assetCriticality=critical&assetCriticality=high`：G2、G1、G3。
- [ ] AC-0039-16 回應：G1、G2 的 `assetCriticality` 是 `critical`，G3 `high`，G4 `medium`，G5 `low`；G6、G7 沒有這個欄位。`getVulnerabilityFinding` 也一樣。
- [ ] AC-0039-17 跟著資產：把 fw-01 指定成中、訂閱者處理完之後，`assetCriticality=high` 是空的，`assetCriticality=medium` 是 G3、G4，G3 的回應是 `medium`。
- [ ] AC-0039-18 範圍：乙（只有機房）不帶條件是 G1，`assetCriticality=critical` 是 G1，`hasAssetCriticality=false` 是空的；只有台北的人 `hasAssetCriticality=false` 是 G6、G7；沒有任何指派的人都是空的。看不到未分區的人拿不到 G4。
- [ ] AC-0039-19 兩條路回的一樣：把界線設成 1 個區域（走「順著索引」）和設成 1,000 個（走「一區一區」），例子的每一列條件回來的識別碼和順序都相同。
- [ ] AC-0039-20 筆數：`countVulnerabilityFindings` 帶 `assetCriticality=critical` 是 2，帶 `hasAssetCriticality=false` 是 2，帶 `assetCriticality=critical&groupBy=severity` 是重大 1、高 1，同樣的條件換成 `groupBy=zone` 是機房 1、對外服務區 1。每一種都等於同樣條件的清單的 `totalSize`。沒有帶這兩個條件的筆數和這張票之前一樣（讀存的表）。
- [ ] AC-0039-21 格式：`assetCriticality=urgent`、給五個值、`hasAssetCriticality=maybe`、`sort=criticality` 都是 400（平台回）。
- [ ] AC-0039-22 補填沒做完時：帶 `assetCriticality`、帶 `hasAssetCriticality`、帶 `sort=assetCriticality` 的清單和筆數都是 409 `vulnerability-finding.asset-criticality-not-ready`；不帶的請求是 200，而且每一筆都沒有 `assetCriticality` 這個欄位。補完之後都是 200。
- [ ] AC-0039-23 讀取紀錄：帶著這些條件的清單，紀錄的條件裡有 `assetCriticality`、`hasAssetCriticality` 和 `sort`。
- [ ] AC-0039-24 權限：這兩個操作帶著新的條件時，沒登入 401、沒有 `vuln:read` 403（和不帶時一樣）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0039 smc-backend` 的輸出。
- 一次量測，只附數字：300 萬筆發現、1 個、20 個、100 個、全部區域四種範圍，帶 `assetCriticality=critical` 的一頁、`totalSize`、筆數，和 `sort=assetCriticality` 的一頁，經過 JPA 各多久（量測在 SQL 這一層：一頁 7 毫秒以內、總筆數 3 毫秒以內、筆數 0.12 秒以內）；每一格實際走的計畫（`EXPLAIN` 的前幾行）。
