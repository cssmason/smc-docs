# 03: 弱點的排行

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02（兩個 view、多的那個索引）；FEAT-0029 的票 01、03（引擎、弱點的分數）；FEAT-0028 的票 03（`vuln.pub_weakness` 上的情資）。只動 smc-backend。

**What to build:** `scoring.weakness_score` 多 `sort_score`、`sort_severity_rank` 和它的索引，算分數的時候一起寫；`listWeaknessScores`：條件、兩種排序、三條查的路和怎麼選、`totalSize`、分頁。

## 不能動的

- `scoring` 只讀 `vuln` 開放的 view：`vuln.pub_weakness`、`vuln.pub_finding_detail`、`vuln.pub_zone_finding_count`、`vuln.pub_weakness_open_count`。不讀 `vuln` 的表，不自己判斷「這個人看得到全部」。
- 三條路回的東西一樣：選哪一條只影響多快。
- 筆數只算呼叫的人範圍內、而且符合區域條件的發現。弱點上的條件不改筆數，只挑弱點。
- 有例外的、被降噪的發現照樣算（FINDING-Q24）。
- 不留讀取紀錄。
- 兩個界線（一萬筆、兩千個）是設定值，不寫死。

## Backend

- [ ] AC-0033-31 `sort_score`、`sort_severity_rank`：有評分的弱點等於它的分數和嚴重度；沒有評分的是四組裡分數最高的那一組的分數和那一組的嚴重度。migration 之後現有的每一列都有值；之後每一種重算（情資、新的弱點、每天、公式改版）一起寫。
- [ ] AC-0033-32 清單：只有呼叫的人範圍內有還在的發現、而且有分數的弱點。每一列有弱點（編號、名稱、種類、分類、是不是已知被利用、評分、機率）、`isRated`、`score`（沒有評分時不帶）、`sortScore`、`severity`、`openFindingCount`。發現都已解決的弱點、還沒有分數的弱點不在；分數算出來之後出現。
- [ ] AC-0033-33 `openFindingCount` 只算範圍內的：同一個弱點，範圍不同的兩個人看到不同的數字。有例外的、被降噪的發現算在裡面。
- [ ] AC-0033-34 預設的排序：`sortScore` 由高到低，一樣時照弱點的識別碼。沒有評分的弱點排在它的 `sortScore` 該在的位置，`isRated` 是 false、沒有 `score`。
- [ ] AC-0033-35 `sort=finding-count`：筆數由多到少，一樣時照 `sortScore` 由高到低、再照識別碼。
- [ ] AC-0033-36 弱點上的條件各一個測試：`severity`（可以帶好幾個；沒有評分的弱點照最高的那一組）、`category`、`isKnownExploited`、`isExploitAvailable`（false 包含沒有資料的）、`minCvssBaseScore`（沒有評分的不在）、`minEpssPercentile`（沒有機率的不在）。帶好幾個是「而且」。
- [ ] AC-0033-37 區域的條件：`zoneId`（不含下層）、`withinZoneId`（含下層）、環境、雲。只算那些區域的發現；在那些區域沒有發現的弱點不在。`zoneId`、`withinZoneId` 帶看不到的區域照 API-39。
- [ ] AC-0033-38 三條路一樣：同一份資料（幾百個弱點、幾千筆發現、十幾個區域、有的弱點沒有評分），每一種條件、兩種排序，各逼一次走三條路（`smc.scoring.ranking.gather-max-findings` 設成 0 和很大；範圍涵蓋全部和少一個有發現的區域）。清單、順序、每一列的筆數、`totalSize` 逐一相同。
- [ ] AC-0033-39 涵蓋不涵蓋：範圍少一個有發現的區域的人，排行沒有那個區域獨有的弱點，筆數不含那個區域的；範圍少的是一個沒有發現的區域時，結果和涵蓋全部的人一樣。請求帶了區域的條件時不用每個弱點的總數。
- [ ] AC-0033-40 走弱點的那條路有上限：`smc.scoring.ranking.walk-max-weaknesses` 設成 5，資料是發現集中在排在很後面的幾個弱點：結果還是對的。
- [ ] AC-0033-41 `totalSize` 等於符合的弱點數；超過清單的上限時封頂、`isTotalSizeCapped` 是 true（測試把上限調小）。弱點上的條件只挑出幾個弱點時，總筆數是一個一個問出來的，答案一樣。
- [ ] AC-0033-42 分頁：`pageSize`、`pageToken` 走完整張清單，沒有重複和遺漏，兩種排序都是。兩頁之間一個弱點的發現全部解決：照分數排的下一頁沒有重複、沒有漏掉別的弱點。
- [ ] AC-0033-43 範圍：看不到任何區域的人是空的清單、`totalSize` 是 0。只有核准的角色、有資料範圍的人（有 `scoring:read`、沒有 `vuln:read`）讀得到。
- [ ] AC-0033-44 沒登入是 401；沒有 `scoring:read` 是 403，而且在看條件之前就回。呼叫之後讀取紀錄沒有多一筆。條件不合契約（`minCvssBaseScore=11`、不認得的 `sort`）是平台回的 400。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0033 smc-backend` 的輸出。
- 從 `vuln.pub_finding_detail` 收起來的那一句的查詢計畫：只讀新的索引（`Index Only Scan`），沒有回表。
- 要附的數字，不當門檻，和量測並排：一頁排行在五種範圍、不帶條件和帶三種條件各多久；`totalSize` 各多久；發現最多的在前各多久。量的是經過 view 和 JPA 的。
