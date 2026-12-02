# 02: 筆數操作和每天的快照讀存的數字

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01；FEAT-0016 的票 02（`countTrackedFindings`；用這個數字的分組設定頁和小工具在那一份的票 07，畫面不用改）；FEAT-0010 的票 01（筆數操作的做法和 `CountResult`）、票 06（每天的快照和 `MetricSource`）；FEAT-0025 的票 05（`isMuted`）。只動 smc-backend。

**What to build:** `countTrackedFindings` 多一條路：條件只用到五樣時讀 `workflow.zone_tracked_finding_count`；開關 `smc.workflow.tracked-finding-counts.use-kept`；`hasAny` 讀存的數字；`workflow` 的 `MetricSource` 交出「還沒有任務的發現」「被降噪的發現」時讀存的數字；規格〈例子〉從頭走到尾的測試。

## 不能動的

- 契約不改：`countTrackedFindings` 收的條件、回的欄位、`groups` 的排序都和 FEAT-0016、FEAT-0010 寫的一樣。
- 兩條路都算得出來的筆數，答案要一樣。走哪一條只看請求帶了哪些條件，寫在一個地方。
- 區域的條件變成查詢的那一段和清單共用（FEAT-0010），不另外寫一份。
- 資料範圍靠存的那張表自己的 row policy；不要用擁有者的身分讀它再自己濾。
- 清單（`listTrackedFindings`）和它的 `totalSize` 不改。
- 筆數操作不留讀取紀錄。

## Backend

- [ ] AC-0042-16 答案沒有變：規格〈例子〉開始的八筆，管理者的七種條件各自的 `total` 和規格的表一樣；不帶條件依嚴重度分是重大 2、高 4、中 2，依區域分是台北 5、新竹 3；「還沒有任務的發現」依嚴重度分是重大 2、高 1，依區域分是新竹 2、台北 1。
- [ ] AC-0042-17 讀的是哪一邊：用擁有者的身分把存的一列改成別的數字。只帶 `hasTask`、`findingKind`、`severity`、`isExcepted`、`isMuted` 和區域條件的請求，答案跟著變；另外帶了 `subjectId`、`fixId`、`findingId`、`isOverdue`、`hasPendingException` 任何一個的請求，答案不變。
- [ ] AC-0042-18 兩條路一樣：讀存的數字的每一種組合（五樣各自單獨帶、`findingKind` 和 `severity` 各帶兩個值、小工具的兩組條件、區域的四個條件各一次；`groupBy` 沒帶、`severity`、`zone`），把 `smc.workflow.tracked-finding-counts.use-kept` 關掉再問一次，`total`、`groups`、`groupCount`、`hasAny` 逐一相同。
- [ ] AC-0042-19 分開看：`groupBy=severity` 每一級一組；`groupBy=zone` 每個區域自己的一組、不含下層，名稱只在呼叫的人看得到那個區域時有；多的在前、一樣多時照 `key`；筆數是 0 的不算一組（例子的第 2 件之後，「還沒有任務的發現」依區域分沒有台北）；`groupLimit` 和 `groupCount` 照 FEAT-0010。
- [ ] AC-0042-20 `hasAny`：看不到任何追蹤中的發現的人是 false、`total` 是 0；有發現、但條件一筆都不符合時是 true、`total` 是 0；`zoneId` 帶一個只剩 0 的列的區域是 false。
- [ ] AC-0042-21 範圍：小林（只看得到新竹）不帶條件是 3，「還沒有任務的發現」是 2，「被降噪的發現」是 0；`groupBy=zone` 只有新竹。管理者帶 `withinZoneId` 是辦公室時是 8，帶 `zoneId` 是台北時是 5；`zoneId` 帶看不到的區域照 API-39。
- [ ] AC-0042-22 例子從頭走到尾：七件事用契約的操作或經過 `core` 登記的入口做（開任務、解決、例外結束、嚴重度變了、設備換區域、控制項改名、取消任務），每一件之後等清單看得到變化，再讀兩個小工具的條件：數字和規格那張表的每一列一樣。做完之後小林不帶條件是 4（高 3、中 1）、「還沒有任務的發現」是 2。
- [ ] AC-0042-23 筆數等於清單：例子的開始和結束，兩個小工具的條件各自的 `total` 等於同樣條件的 `listTrackedFindings` 的 `totalSize`；每一種分開看的各組加起來等於 `total`。
- [ ] AC-0042-24 每天的快照：`workflow` 的 `MetricSource` 交出的 `findings-without-task` 和 `findings-muted`，每個區域、每一級嚴重度的值和存的表加出來的一樣（例子開始時：還沒有任務的是台北重大 1、新竹重大 1、新竹高 1；被降噪的是台北中 1）。開關關掉時交出一樣的值。
- [ ] AC-0042-25 開關：`smc.workflow.tracked-finding-counts.use-kept` 預設是開的。關掉之後用擁有者的身分把存的一列改成別的數字，每一種請求的答案都不變。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0042 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測〈任務這一邊的發現筆數〉並排：照量測的資料量（254 萬筆、1,000 個區域），「還沒有任務的發現」依嚴重度、依區域，和「被降噪的發現」依嚴重度，在 1、20、100、全部區域四種範圍各多久，開關開著和關著各一次。從 HTTP 量，經過 JPA。開著的那一邊有任何一格超過 100 毫秒時停下來說明。
