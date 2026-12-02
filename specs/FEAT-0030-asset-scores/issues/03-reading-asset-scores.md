# 03: 讀：風險排行、筆數、一台資產的分數、一批分數、小工具的數字

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02；FEAT-0003 的票 04（讀取紀錄）；FEAT-0010 的票 06（每天的快照）。只動 smc-backend。

**What to build:** 四個操作：`listAssetScores`、`countAssetScores`、`getAssetScore`、`lookupAssetScores`；小工具 `assets-high-risk` 的數字和每天的快照；`getScoringFormula` 多 `asset` 那一段、`listScoringRuns` 多 `changedAssetCount`；`scoring:read` 的說明。

## 不能動的

- 四個操作都照呼叫的人的資料範圍；範圍外的資產當成不存在。
- 清單、清單的總筆數、筆數操作、快照，用同一段把條件變成查詢的程式（FEAT-0010）。
- `getAssetScore` 被問的時候才算，用的是當時的發現；另外三個讀存著的那一列。
- 沒有分數的幾種情況回應一樣，分不出是哪一種。
- 筆數操作不回任何一台資產的東西，不留讀取紀錄。

## Backend

- [ ] AC-0030-27 `listAssetScores`：規格〈例子〉12 月 17 日之後回四台，順序是 dc-01、web-01、fw-01、後來補進清冊的那一台；每一筆有資產的名稱和類型、分數、等級、關鍵度、對不對外、最高的那一筆幾分、高以上幾筆、還在幾筆、`computedAt`。後來補進清冊的那一台 `isExposureAssumed` 是 true，沒有 `exposure` 和 `criticality`。
- [ ] AC-0030-28 條件：`level` 給兩個值是兩級都列；`criticality=high` 是 web-01 和 fw-01；`hasCriticality=false` 是後來補進清冊的那一台；`exposure=internet-facing` 是 web-01 和未分區的那一台，`exposure=intranet` 是 dc-01 和 fw-01；`withinZoneId` 給內網是它底下每個區域的；`zoneEnvironment`、`zoneCloudProvider` 照 API-39（未分區沒有環境，帶了就不含它）。條件之間是「而且」。可以分頁，有 `totalSize`。
- [ ] AC-0030-29 怎麼查：同一份資料、同一組條件，範圍是 20 個區域和 21 個區域的兩種查法回的結果一樣；同分的資產照識別碼排，一頁一頁翻到底不漏、不重複。
- [ ] AC-0030-30 資料範圍：只有辦公室範圍的人只看得到 fw-01，總筆數是 1；沒有任何範圍的人是空的清單，不是錯。
- [ ] AC-0030-31 `countAssetScores`：總數等於同樣條件的清單的總筆數（超過一萬時是真的數字）。`groupBy` 是 `risk-level`：重大 1、高 1、中 2；是 `zone`：每個區域自己的台數、帶區域的名稱；是 `criticality`：關鍵 1、高 2，沒有分級的一組沒有 `key`、筆數 1。`groupLimit` 照做，`groupCount` 是全部有幾組。
- [ ] AC-0030-32 `getAssetScore`：12 月 19 日之後讀 dc-01：80、`high`、底分 94、`topFinding` 是 F6（92、`critical`、帶 `weaknessId`）、`otherHighFindingCount` 1、`otherFindingPoints` 2、`openFindingCount` 2、`criticality` 是 `critical`、`criticalityFactor` 1、`exposure` 是 `intranet`、`exposureFactor` 0.85、兩個旗標 false、`whatIf` 兩筆和規格寫的一樣、`formulaNumber` 1。12 月 20 日之後讀 web-01：`whatIf` 五筆，十個數字和規格的表一樣。（MVP-7 的出場條件 ③）
- [ ] AC-0030-33 沒有人說的：後來補進清冊的那一台：53、`medium`、`isCriticalityAssumed` 和 `isExposureAssumed` 是 true、`criticalityFactor` 0.75、`exposureFactor` 1、`missingInputs` 是 `criticality` 和 `zone`，沒有 `criticality` 和 `exposure` 兩欄。fw-01 的 `topFinding` 是 G1，`findingKind` 是 `compliance`、沒有 `weaknessId`。
- [ ] AC-0030-34 被問的時候才算：一筆發現剛解決、佇列還沒處理時，`getAssetScore` 已經是新的分數，`lookupAssetScores` 和清單還是舊的；佇列處理完三邊一樣。存著的那一列還沒有的時候（剛有第一筆發現），`getAssetScore` 照樣回，沒有 `computedAt`。
- [ ] AC-0030-35 沒有分數回 404 `asset-score.not-found`：不存在的識別碼、範圍外的資產、退場的、併入別台的、沒有還在的發現的、只有歸在別的區域的發現的。回應一模一樣。
- [ ] AC-0030-36 `lookupAssetScores`：給例子的四台、一台範圍外的、一台沒有發現的、一個不存在的識別碼，回看得到又有分數的那幾台（識別碼、區域、分數、等級），狀態是 200。101 個、0 個、重複的：400。100 台是固定幾次查詢。
- [ ] AC-0030-37 讀取紀錄：`listAssetScores`、`getAssetScore`、`lookupAssetScores` 成功時各寫 `core.read_event`，對象是 `asset`、帶區域；一頁的資產分屬兩個區域時兩筆。`countAssetScores` 不寫；回 404 的不寫。
- [ ] AC-0030-38 權限：四個操作各有沒登入的 401 和沒有 `scoring:read` 的 403；任務處理人員是 403。`level`、`criticality`、`exposure`、`groupBy` 給契約沒列的值：400。
- [ ] AC-0030-39 小工具、快照、公式：`assets-high-risk` 的數字就是 `countAssetScores` 帶 `level=critical`、`level=high`（例子是 2）；每天的快照替它存每個區域的數字、帶等級（FEAT-0010 的介面），範圍外的區域讀不到。`getScoringFormula` 的定義有 `asset` 那一段；`listScoringRuns` 裡整張重算過的那幾次有 `changedAssetCount`，其餘的沒有這一欄。
- [ ] AC-0030-40 要附的數字（不當門檻）：分數最高的 50 台（不帶條件、只看關鍵和高的資產）、各級有幾台、一頁 50 台的分數、一台資產的解釋，在 1、20、100、全部區域四種範圍各多久。和量測〈資產的分數〉的表並排。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0030 smc-backend` 的輸出。
- AC-0030-40 的數字和量的方法。
