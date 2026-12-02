# 02: 存起來的數字和弱點發現的筆數

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01；FEAT-0027 的票 05（清單）；FEAT-0028 的票 03（清單的 `isKnownExploited`）；FEAT-0010 的票 01（筆數操作的做法和 `CountResult`）；FEAT-0006 的票 01（`core.pub_data_source`）。只動 smc-backend。

**What to build:** `vuln.zone_finding_count`、`vuln.weakness_open_count`；`vuln.finding_detail` 上的三個觸發器和函數 `vuln.finding_count_sync()`；那一把 advisory lock；`vuln.finding_count_rebuild()` 和每天的重數；寫這張表的程式遇到死結重做；`vuln.finding_detail` 多的那個索引；`countVulnerabilityFindings`；給 `scoring` 的兩個 view。

## 不能動的

- 兩張表只有觸發器寫。`vuln` 的帳號只能讀；不要為了測試方便開寫入的權限。
- 觸發器一句觸發一次（`FOR EACH STATEMENT`、transition table），不是一列一次。
- 沒有動到算數的東西的那一句（只改「最近一次看到」）不寫這兩張表、不拿鎖。「有沒有動到」看這一句合起來的增減，不要把舊列和新列接起來比（FEAT-0042 的量測：一句兩萬筆時差七倍）。
- 動到數字的寫入先拿那一把鎖，再寫數字。鎖的編號寫在一個地方，並記在 `docs/` 裡（平台還沒有登記的表）。
- 兩條路都算得出來的筆數，答案要一樣。條件變成查詢的那一段和清單共用（FEAT-0010）。
- `vuln.pub_weakness_open_count` 自己判斷涵蓋不涵蓋；不要把這個判斷留給讀的人。
- log 只有表的名稱和列數。

## Backend

- [ ] AC-0033-12 兩張表：`vuln.zone_finding_count`（主鍵是區域、嚴重度、處置；標準的 row policy）、`vuln.weakness_open_count`（主鍵是弱點）。`vuln` 的帳號對兩張表的 `INSERT`、`UPDATE`、`DELETE` 都被拒絕。
- [ ] AC-0033-13 放進去的那一刻：測試先放發現再跑這一份的 migration，之後兩張表和重新數的一樣。
- [ ] AC-0033-14 跟著發現：登記一批、其中幾筆解決、又出現、換級（嚴重度變了）、換處置（票 01 的訂閱者）。每一步之後兩張表和重新數的一樣。
- [ ] AC-0033-15 跟著資產：資產換區域（發現的區域由外鍵帶著改）、資產合併（併掉的那一台的發現解決或移到留下的那一台）、資產退場（發現解決）。每一步之後兩張表和重新數的一樣。
- [ ] AC-0033-16 不寫：只改「最近一次看到」的一句之後，兩張表沒有任何一列被改寫（`xmin` 沒有變），這個交易也沒有拿那一把鎖（`pg_locks`）。
- [ ] AC-0033-17 排隊：兩條連線同時各做 20 個交易，一個交易五句、每一句解決或打開幾十筆分散在不同區域和弱點的發現。沒有一個交易因為死結失敗；做完之後兩張表和重新數的一樣。
- [ ] AC-0033-18 遇到死結重做：測試安排兩個交易照相反的順序動同兩筆發現，被退回的那一個自己重做，最後兩個都成功；一直失敗時做三次之後才往外丟。寫入的一側、訂閱者、每天對一遍用的是同一段程式（驗那一段，和其中一個呼叫它的地方）。
- [ ] AC-0033-19 重數：用擁有者的身分把兩張表各改壞一列，每天對一遍之後改回來，log 一筆 ERROR（哪一張表、幾列）；沒有不一樣時不 log。`vuln.finding_count_rebuild()` 別的模組的帳號不能執行。
- [ ] AC-0033-20 `countVulnerabilityFindings`：收的條件和 `listVulnerabilityFindings` 一樣（`scripts/check.sh` 的比對通過）；不帶條件數的是還在的；`total` 等於同樣條件的清單的 `totalSize`。
- [ ] AC-0033-21 分開看：`groupBy` 是 `severity`、`zone`、`category`。每一類的筆數對，多的在前、一樣多時照 `key`；`zone` 的每一組帶區域的名稱，算的是區域自己的、不含下層；各組加起來等於 `total`；`groupLimit` 和 `groupCount` 照 FEAT-0010。
- [ ] AC-0033-22 兩條路一樣：讀存起來的數字的每一種組合（`severity`、區域的四個條件、`isExcepted`、`isMuted`；`groupBy` 沒帶、`severity`、`zone`），答案和數到底的一樣。測試用設定逼它數到底，逐一比。
- [ ] AC-0033-23 其餘的條件各一個測試：`weaknessId`、`assetId`、`isKnownExploited`、`category`、`dataSourceId`、`isAuthenticated`、`state` 是已解決的。`total` 等於同樣條件的清單的 `totalSize`。
- [ ] AC-0033-24 `hasAny`：範圍內一筆弱點發現都沒有的人是 false、`total` 是 0；只有已解決的發現時是 true、`total` 是 0；`zoneId` 帶一個沒有發現的區域是 false。
- [ ] AC-0033-25 `sources`：兩個掃描結果的來源、其中一個過期：`sourceCount` 是 2、`staleCount` 是 1、`oldestSucceededAt` 是較早的那一個。別種來源不算；沒有任何來源成功過時不帶 `oldestSucceededAt`。
- [ ] AC-0033-26 範圍：只看得到一個區域的人，`total` 和每一種分開看只有那個區域的。`withinZoneId`、環境、雲三個條件算數；`zoneId` 帶看不到的區域照 API-39。
- [ ] AC-0033-27 `vuln.pub_zone_finding_count`：`scoring` 的帳號讀得到；`app.zones` 是一個區域時只有那個區域的列，沒有設時一列都沒有。
- [ ] AC-0033-28 `vuln.pub_weakness_open_count`：`app.zones` 涵蓋每一個有還在的發現的區域時，回每個弱點的總數；少一個有發現的區域時一列都沒有；少的是沒有發現的區域時照回；沒有設時一列都沒有。那個區域最後一筆發現解決之後，少了它的範圍也讀得到。
- [ ] AC-0033-29 `scoring` 的帳號讀不到 `vuln.zone_finding_count`、`vuln.weakness_open_count`、`vuln.finding_detail` 三張表本身。
- [ ] AC-0033-30 沒登入是 401；沒有 `vuln:read` 是 403，而且在看條件之前就回。呼叫之後讀取紀錄沒有多一筆。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0033 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測〈弱點的排行和筆數〉並排：依嚴重度的筆數在五種範圍各多久（存起來的和數到底的）；10 萬筆發現解決、再打開，有和沒有這些數字各多久；10 萬筆只改「最近一次看到」各多久；經過 JPA 寫入時，一批寫入實際是幾句（觸發器跑幾次）。
- 那一把鎖的編號記在哪裡。
