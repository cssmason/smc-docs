# 04: 讀：分數的解釋、一批分數、弱點的分數、公式、重算的紀錄

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 03；FEAT-0003 的票 04（讀取紀錄）；FEAT-0004 的票 03（角色和權限：`scoring:read`）。只動 smc-backend。

**What to build:** 五個操作：`getScoringFormula`、`getFindingScore`、`lookupFindingScores`、`getWeaknessScore`、`listScoringRuns`；權限 `scoring:read` 放進五個內建的角色；兩個操作的讀取紀錄。

## 不能動的

- 發現的分數照呼叫的人的資料範圍：先用他的範圍讀那筆發現，讀不到就是沒有。
- 沒有分數的四種情況（不存在、範圍外、已解決、還沒有嚴重度）回應一樣，分不出是哪一種。
- 回應裡的 `severity` 是發現自己的（`core`），不是另外算的。
- 讀的操作不算、不寫：分數是算好存著的；合規和違規的那一個因子照公式現算，不存。
- 弱點的分數和公式不受區域管轄；重算的紀錄只有識別碼和數字。

## Backend

- [ ] AC-0029-42 `getScoringFormula`：回第 1 版、從什麼時候生效、定義；定義裡每個數字和規格〈公式〉一樣。
- [ ] AC-0029-43 `getFindingScore`，弱點的發現：12 月 17 日那一趟之後讀 F5，回應和規格〈例子〉的 JSON 一樣（99、`critical`、兩個因子、`reportedSeverity` 是 `high`、公式第 1 版、有 `weaknessId`、`computedAt`、`intelUpdatedAt`）。12 月 19 日之後：84、`scoreSeverity` 是 `high`、`severity` 是 `critical`、`appliedRules` 有 `downgrade-held`、四個因子、`missingInputs` 是 `exploit-available`；`computedAt` 換了。12 月 18 日機率那一批之後讀 F2：`computedAt` 沒變、`intelUpdatedAt` 換了。（MVP-7 的出場條件 ③）
- [ ] AC-0029-44 沒有評分的弱點的發現：F10 是 48、`medium`，`severity-rating` 的 `isStandIn` 是 true、`input` 是 `high`、沒有 `ratingVersion`，`missingInputs` 三項；F11（來源給重大）是 57、`medium`，`input` 是 `critical`。
- [ ] AC-0029-45 合規和違規的發現：G1 是 70、`high`，一個因子 `defined-severity`（70 分、最多 90、`input` 是 `high`）；沒有 `weaknessId`、`computedAt`、`intelUpdatedAt`；V1 是 90、`critical`。
- [ ] AC-0029-46 沒有分數回 404 `finding-score.not-found`：不存在的識別碼、範圍外的發現、已解決的 F1、剛登記還沒有嚴重度的。四種的回應一模一樣。
- [ ] AC-0029-47 `lookupFindingScores`：給 F2、F4、F5、一筆範圍外的、已解決的 F1、一個不存在的識別碼，回前三筆（72 `high`、39 `low`、99 `critical`，各帶區域），其餘的不在裡面，狀態是 200。101 個識別碼、0 個、重複的、不是識別碼的寫法：400。混著三種發現的一批照樣回。100 筆是固定幾次查詢，不是一筆查一次。
- [ ] AC-0029-48 `getWeaknessScore`：CVE-2099-0002（12 月 17 日）是 72、`high`、四個因子、`missingInputs` 是 `exploit-available`；`scan-b:X-7` 的 `isRated` 是 false、`scoresByReportedSeverity` 四筆（57 `medium`、48 `medium`、33 `low`、12 `low`）、沒有 `score`、`factors` 裡沒有 `severity-rating`。不存在的弱點、還沒算的弱點：404 `weakness-score.not-found`。沒有任何資料範圍的人照樣讀得到。
- [ ] AC-0029-49 `listScoringRuns`：例子走完之後由新到舊，每一筆的原因、狀態、五個數字和票 03 的各條一樣，`intel` 的有 `ingestRunId`；`trigger` 篩得到（給兩個值是兩種都列）；可以分頁，有 `totalSize`。回應裡沒有弱點和發現的識別碼。
- [ ] AC-0029-50 讀取紀錄：`getFindingScore` 成功時寫一筆 `core.read_event`，對象是 `finding`、帶那筆發現的區域；`lookupFindingScores` 也寫，回的發現分屬兩個區域時是兩筆，一筆都沒有回時照 FEAT-0003 的做法。回 404 的不寫。另外三個操作不寫。
- [ ] AC-0029-51 權限：五個操作各有沒登入的 401 和沒有 `scoring:read` 的 403。平台管理者、資安人員、唯讀、規則核准人、例外核准人有 `scoring:read`；任務處理人員是 403。只有核准角色、沒有資料範圍的人：公式和弱點的分數讀得到，任何一筆發現的分數都是 404。
- [ ] AC-0029-52 和清單一致：同一筆發現在 `listVulnerabilityFindings` 的 `severity`、`getVulnerabilityFinding` 的 `severity` 和 `getFindingScore` 的 `severity` 一樣，`severitySource` 是 `scored`；例子的每一天各核對一次。
- [ ] AC-0029-53 要附的數字（不當門檻）：一筆發現的分數、一批 50 筆和 100 筆，在 1、20、100、全部區域四種範圍各多久。和量測在 SQL 這一層量到的 0.5 到 1.3、0.9 到 1.9、1.2 到 2.3 毫秒並排。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0029 smc-backend` 的輸出。
- AC-0029-53 的數字和量的方法。
