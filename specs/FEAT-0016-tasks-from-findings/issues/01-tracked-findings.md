# 01: 任務這一邊跟上發現

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0005 的票 01 和 02（事件、發現的登記）；FEAT-0009 的票 03（期限政策）；FEAT-0013 的票 04（第一種真的發現）。只動 smc-backend。

**What to build:** `workflow` 替每一筆 `core` 說還在的發現記一列：它的嚴重度、它的期限。靠訂閱發現的事件跟上，每天另外對一遍。這一張票做完，發現都「在等」：還沒有任何一筆會變成任務，那是票 03 和 04。

這一張票會動到 `core`：發現共同的那一段多兩個時間（規格〈請別的規格多做的事〉第 1 項）。

## 不能動的

- 訂閱者收到事件之後不照事件的內容做事：回頭讀 `core.pub_finding`，把自己這一列對齊。事件的內容只用來知道是哪一筆。
- 訂閱者的交易照 FEAT-0005 的寫法由 `workflow` 這一側開；範圍明確給全部的區域，沒有「沒設就是全部」。
- `workflow.tracked_finding` 的主鍵就是發現的識別碼。row policy 是標準的那一種（區域在 `app.zones` 裡），用「只算一次」的寫法。
- 期限的算法就是 FEAT-0009 的那一段（區域、每一層上層、全部區域的那幾列取天數最少的），不另外寫一份。
- `opened_at` 用資料庫的時間；`source_observed_at` 是來源說的，不拿它當成 SMC 的時間用（DC-114）。
- log 只有識別碼和數字。發現的標題不進 log。

## Backend

- [ ] AC-0016-01 `core`：一筆發現第一次登記，`opened_at` 等於 `first_seen_at`。把它解決、再登記一次：`opened_at` 是重新登記的那一刻，`first_seen_at` 沒有變，`resolved_at` 清掉了。`core.pub_finding` 兩個時間都讀得到。
- [ ] AC-0016-02 `core`：登記時給了 `sourceObservedAt`，`source_observed_at` 就是那個值；沒給是空的。同一筆、內容沒變、過了一小時再登記並給比較晚的 `sourceObservedAt`：`last_seen_at` 和 `source_observed_at` 都更新了，`version` 和 `updated_at` 沒有變，沒有發事件。不到一小時的那一次什麼都沒寫（FEAT-0005 原本的規矩）。
- [ ] AC-0016-03 一筆合規的發現登記之後（嚴重度是控制項寫的「高」），範圍內的人用 `listTrackedFindings` 讀得到它：`severity` 是 `high`、`severitySource` 是 `reported`；`countedFromAt` 等於發現的 `opened_at`；`dueAt` 是它加上 30 天（720 小時）、`dueDays` 是 30；`isOverdue` 是假的；`isRecurring` 是假的；沒有 `task`。測試等到讀得到為止，不用固定的等待。
- [ ] AC-0016-04 天數照區域取最少的：在「辦公室」加一列「高 14 天」之後登記的台北的發現，`dueDays` 是 14；新竹的也是 14；區域就是「內網」的那一筆還是 30。
- [ ] AC-0016-05 嚴重度從哪裡來：發現有 `severity`（測試用 `core` 的輔助類別寫進去）時用它，`severitySource` 是 `scored`；`severity` 和 `reported_severity` 都沒有的發現，`severity` 是 `low`、`severitySource` 是 `none`，`dueDays` 是低的那一列。
- [ ] AC-0016-06 發現解決之後，`listTrackedFindings` 讀不到它；`workflow.tracked_finding` 沒有那一列。
- [ ] AC-0016-07 解決過又出現：`isRecurring` 是真的；`firstSeenAt` 是最早那一次；`countedFromAt` 是又出現的那一刻，`dueAt` 從那裡算。
- [ ] AC-0016-08 發現的嚴重度從「高」變成「重大」（控制項改了嚴重度之後重評）：`severity` 跟著變，`dueAt` 變成同一個 `countedFromAt` 加 7 天。
- [ ] AC-0016-09 發現換了區域（設備搬到新竹）：`zoneId` 跟著變；只看得到台北的人讀不到它了，只看得到新竹的人讀得到；`countedFromAt` 沒有變，天數照新竹的。
- [ ] AC-0016-10 對齊和事件的先後、次數無關：對同一筆發現，直接把「解決」的事件先交給訂閱者、再交「登記」的事件，和照順序交、每個交兩次，三種做法之後 `workflow.tracked_finding` 都一樣，而且就是 `core` 現在說的樣子。
- [ ] AC-0016-11 第一次啟動和每天對一遍：先登記三筆發現、再讓訂閱者第一次啟動，三筆都有列。之後用測試的輔助類別弄出三種不一致（刪掉一列；在 `core` 把一筆解決但不發事件；改掉一列的區域），叫一次每天的那個工作：三種都對齊了，log 有一筆 WARN，寫三個數字，沒有標題和設備。兩邊一致時再叫一次：沒有任何一列被改寫，log 不是 WARN。
- [ ] AC-0016-12 資料庫這一層：用 `workflow` 的帳號，範圍只有台北時讀到台北的列；沒有設範圍、範圍是空的，讀到 0 列；範圍只有台北時把一列的區域改成新竹，被資料庫擋下。只有群組、沒有範圍的交易讀到 0 列。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0016 smc-backend` 的輸出。
- 一次量測，只附數字：經過 JPA，訂閱者每秒對齊幾筆剛登記的發現（一批 500 筆一個交易），和第一次啟動時讀進 12 萬筆花多久。規格寫的是 SQL 這一層的數字；差很多的話停下來說明。規格〈平台要先做的事〉提到的那件事（每一句都要把全部區域的範圍轉成陣列）在這裡最明顯：能一句處理一批的就一句處理一批。
