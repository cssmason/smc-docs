# 小工具的清單

總覽上能放的小工具都在這裡：每一種算什麼、點下去是哪一張清單。小工具只有這一份清單；`scripts/check.sh` 拿它和契約比對，前端和後端的測試照它寫。

- **讀者。** 做總覽的人（前端照它送請求、連到清單；後端照它存每天的快照）、想知道「這個數字怎麼算」的人、要加一種小工具的人。
- **資料範圍。** MVP-3 的十二種，跟著 FEAT-0010 的草稿進來；合規的三種（DASH-C13），跟著 FEAT-0015 的草稿進來；「還沒有任務的發現」一種，跟著 FEAT-0016 的草稿進來。區域矩陣的兩種（違規、判斷不了的規則），跟著 FEAT-0021 的草稿進來。例外的四種，跟著 FEAT-0023 的草稿進來。「被降噪的發現」一種，跟著 FEAT-0025 的草稿進來。「高風險的資產」一種（DASH-C16 的後一半），跟著 FEAT-0030 的草稿進來。弱點的三種（DASH-C16 的前一半），跟著 FEAT-0033 的草稿進來。掃描的涵蓋三種（其中一種是比率），跟著 FEAT-0034 的草稿進來。都還沒核定。修法的小工具由之後的規格加。

## 一種小工具是什麼

一種小工具是「一張清單加一組條件」。

- **數字**是這組條件在那張清單裡的筆數，由清單旁邊的筆數操作算（契約上標著 `x-smc-count-of` 的操作）。筆數操作收的條件和清單完全一樣，`scripts/check.sh` 會比。
- **點下去**是帶著同一組條件開那張清單。數字和清單對不起來只有一種情況：清單的總筆數最多數到一萬（API-35），小工具的數字是實際的筆數。
- **分開看**是把同一個數字照一個分類拆開：每一類幾筆，最多的排前面。點其中一類，就是在條件上多加那一類。「依區域」列的是每個區域自己的，不含下層。
- 環境範圍（頂部列，FEAT-0002）會再加上它自己的條件（API-39）。「跟環境範圍」寫「否」的小工具不加：它算的東西不屬於任何環境。

**比率的小工具**顯示的是同一批東西裡合乎某個條件的占多少，寫在〈比率的清單〉。它和上面的差在三個地方：

- **數字**由比率操作算（契約上標著 `x-smc-rate-groups` 的操作），不是拿兩個筆數相除：分子和分母要是同一刻、同一個範圍數出來的。操作回的是分子和分母，百分比由畫面算；分母是 0 時沒有比率，不顯示 0%。
- **分開看**是每一類各自的比率，比率低的排前面，由比率操作指到的那個清單操作算；兩個操作收的條件一樣，`scripts/check.sh` 會比。類別可以互相重疊（一筆結果算在好幾個框架），所以各類加不回總數。
- **點下去**：數字本身到「還要」那一欄寫的那一頁，帶著同一組條件；分開看的一類，到拉低比率的那些東西的清單，多帶那一類。

## 清單

「條件」是送給筆數操作的條件，寫成 `名稱=值`；沒有寫的就是那張清單預設的樣子。「存快照」寫「否」的是因人而異的數字，每天的快照不存。

| 代碼 | 名稱 | 筆數操作 | 條件 | 可以分 | 跟環境範圍 | 存快照 | 還要 |
|---|---|---|---|---|---|---|---|
| `assets` | 資產 | `countAssets` | | `asset-type`、`zone`、`criticality` | 是 | 是 | 依關鍵度分時，未分級的自成一類 |
| `assets-unzoned` | 未分區的資產 | `countAssets` | `isUnzoned=true` | `asset-type` | 否 | 是 | 資料範圍裡有「未分區」的人才看得到這一種 |
| `assets-single-source` | 只有一個來源的資產 | `countAssets` | `isSingleSource=true` | `asset-type`、`zone` | 是 | 是 | |
| `assets-unrated` | 未分級的資產 | `countAssets` | `hasCriticality=false` | `asset-type`、`zone` | 是 | 是 | |
| `assets-criticality-lowered` | 關鍵度被調低的資產 | `countAssets` | `isCriticalityLowered=true` | `zone`、`criticality` | 是 | 是 | |
| `assets-high-risk` | 高風險的資產 | `countAssetScores` | `level=critical`、`level=high` | `risk-level`、`zone`、`criticality` | 是 | 是 | 快照帶等級。點下去的清單照分數由高到低排；依關鍵度分時，未分級的自成一類 |
| `vulnerability-findings` | 弱點的發現 | `countVulnerabilityFindings` | | `severity`、`zone` | 是 | 是 | 快照帶嚴重度。點下去的清單照嚴重度排 |
| `vulnerability-findings-known-exploited` | 已知被利用的弱點的發現 | `countVulnerabilityFindings` | `isKnownExploited=true` | `severity`、`zone` | 是 | 是 | 快照帶嚴重度 |
| `weaknesses-known-exploited` | 已知被利用、我們還有的弱點 | `countWeaknessScores` | `isKnownExploited=true` | `severity` | 是 | 是 | 數的是弱點，不是發現。點下去是弱點的排行，帶同一個條件。快照帶嚴重度，存的是每個區域各自的個數：同一個弱點在兩個區域各算一次，區域之間不能加；全公司的個數另外存成 `weaknesses-known-exploited-total`，記在區域是空的那一列，只能給範圍涵蓋全部的人看 |
| `assets-not-scanned` | 沒被掃到的資產 | `countAssetScanCoverage` | `coverage=never`、`coverage=stale` | `asset-type`、`zone`、`criticality`、`coverage` | 是 | 是 | 數字每小時和每一批掃描結果做完之後算一次；點下去的清單是當下的，中間變了的會差。快照帶類型和「從來沒掃到、很久沒掃」 |
| `vulnerability-findings-lapsed` | 太久沒確認而結束的發現 | `countVulnerabilityFindings` | `state=resolved`、`resolution=not-confirmed` | `severity`、`zone` | 是 | 是 | 快照帶嚴重度 |
| `data-sources-stale` | 過期的來源 | `countDataSources` | `isStale=true`、`isEnabled=true` | | 否 | 是 | |
| `tasks-open` | 未完成的任務 | `countTasks` | | `assignee-group`、`zone`、`priority`、`state` | 是 | 是 | |
| `tasks-overdue` | 逾期的任務 | `countTasks` | `isOverdue=true` | `assignee-group`、`zone`、`priority` | 是 | 是 | |
| `tasks-escalation-due` | 要升級的任務 | `countTasks` | `isEscalationDue=true` | `assignee-group`、`zone`、`priority` | 是 | 是 | |
| `tasks-due-soon` | 七天內到期的任務 | `countTasks` | `dueWithinDays=7` | `assignee-group`、`zone`、`priority` | 是 | 是 | |
| `tasks-by-default-rule` | 落到預設規則的任務 | `countTasks` | `isByDefaultRule=true` | `zone`、`priority` | 是 | 是 | |
| `my-tasks-open` | 我的群組的任務 | `countTasks` | `isAssignedToMyGroups=true` | `assignee-group`、`priority`、`state` | 是 | 否 | |
| `my-tasks-due-soon` | 我的群組七天內到期的任務 | `countTasks` | `isAssignedToMyGroups=true`、`dueWithinDays=7` | `priority` | 是 | 否 | |
| `my-tasks-overdue` | 我的群組逾期的任務 | `countTasks` | `isAssignedToMyGroups=true`、`isOverdue=true` | `priority` | 是 | 否 | |
| `evaluation-results-failing` | 不合格的結果 | `countEvaluationResults` | `outcome=fail`、`isObserved=false` | `severity`、`zone`、`rule-type`、`control` | 是 | 是 | 快照帶嚴重度和規則類型 |
| `evaluation-results-unevaluated` | 評估不了的結果 | `countEvaluationResults` | `outcome=error`、`isObserved=false` | `error-reason`、`zone` | 是 | 是 | 快照帶原因 |
| `findings-without-task` | 還沒有任務的發現 | `countTrackedFindings` | `hasTask=false`、`isExcepted=false`、`isMuted=false` | `severity`、`zone` | 是 | 是 | 快照帶嚴重度 |
| `matrix-violations` | 區域矩陣的違規 | `countMatrixViolations` | | `zone` | 是 | 是 | |
| `rules-undetermined` | 判斷不了的規則 | `countRuleComparisons` | `outcome=undetermined` | `zone` | 是 | 是 | |
| `exceptions-active` | 生效中的例外 | `countExceptionRequests` | `state=active` | `exception-kind`、`severity`、`zone` | 是 | 是 | 快照帶類型和嚴重度。對整條控制項的例外沒有區域：快照存在區域是空的那一列；帶了環境範圍時不算它們 |
| `exceptions-expiring` | 快到期的例外 | `countExceptionRequests` | `state=active`、`isExpiringSoon=true` | `exception-kind`、`zone` | 是 | 是 | 同上 |
| `exceptions-pending` | 等核准的例外 | `countExceptionRequests` | `state=pending` | `severity`、`zone` | 是 | 是 | 快照帶嚴重度 |
| `my-exceptions-awaiting` | 等我審核的例外 | `countExceptionRequests` | `isAwaitingMe=true` | `severity` | 是 | 否 | 有 `exception:approve` 的人才看得到這一種 |
| `findings-muted` | 被降噪的發現 | `countTrackedFindings` | `isMuted=true` | `severity`、`zone` | 是 | 是 | 快照帶嚴重度 |

## 比率的清單

欄位和上一張表一樣，「筆數操作」換成「比率操作」。「條件」是送給比率操作的條件。

| 代碼 | 名稱 | 比率操作 | 條件 | 可以分 | 跟環境範圍 | 存快照 | 還要 |
|---|---|---|---|---|---|---|---|
| `compliance-rate` | 合規率 | `getComplianceRate` | | `zone`、`rule-type`、`severity`、`control`、`framework` | 是 | 是 | 點數字到合規總覽；點一類到評估結果的清單，條件是「不合格、不是只觀察」加那一類。快照存分子和分母（合格、不合格各一列），帶規則類型和嚴重度；依框架的另外存成 `compliance-rate-by-framework`，一筆結果可以算在好幾個框架，不能和別的分類放在一起加。FEAT-0024 的草稿：同一個操作另外回不合格裡有例外蓋著的三個數字，畫面在合規率旁邊多顯示「計入例外的合規率」；快照多存兩種 `part`：`excepted-compliant`、`excepted-excluded` |
| `scan-coverage` | 掃描的涵蓋率 | `getScanCoverageRate` | | `zone`、`asset-type`、`criticality` | 是 | 是 | 點數字到「弱點 › 涵蓋」；點一類到沒被掃到的資產的清單，多帶那一類。同一個操作另外回登入掃描掃到幾台，畫面在旁邊多顯示「登入掃描的涵蓋率」。數字每小時和每一批掃描結果做完之後算一次。快照存分子和分母（最近掃過、很久沒掃、從來沒掃到各一列，另外一列是登入掃過的），帶類型 |

## 定義

每一種小工具在畫面上都查得到這三欄（DASH-C07）。

| 代碼 | 算什麼 | 不算什麼 | 資料的時間 |
|---|---|---|---|
| `assets` | 資料範圍內在用的資產，和來源不再回報、可能已不存在的資產 | 已經退場的；已經併入別台的 | 送資產的來源裡，最久沒更新的那一個最後一次成功的時間；有來源過期時標出來 |
| `assets-unzoned` | 主要位址不在任何網段裡的資產 | 手動指定了區域的（它算在那個區域） | 同上 |
| `assets-single-source` | 還在回報它的來源只有一個的資產 | 沒有任何來源回報、只靠人手動加的；手動改過的值不算一個來源 | 同上 |
| `assets-unrated` | 沒有任何一條在用的關鍵度規則符合、也沒有人指定關鍵度的資產 | 規則或人給了關鍵度的，不管是哪一級；已經退場和已經併入別台的 | 同上。規則剛改、還在重算的那幾分鐘，數字可能有一部分是舊的 |
| `assets-criticality-lowered` | 人指定的關鍵度比規則算出來的低的資產 | 人指定得比規則高或一樣的；規則沒有給關鍵度、人指定了的 | 數的那一刻 |
| `assets-high-risk` | 風險等級是重大或高的資產：分數在高的門檻以上。分數由它還在的發現、它的關鍵度、它的區域對不對外算出來（`scoring`）；有例外或被降噪的發現照樣算，等例外進分數的那一份 | 沒有任何還在的發現的資產（它沒有分數）；已經退場和已經併入別台的 | 數的那一刻。資產的分數靠事件和背景的工作跟上發現，通常慢幾秒；每天整張重算一次 |
| `vulnerability-findings` | 弱點掃描器報的、還在的發現：一筆是一個弱點在一台資產的一個位置，歸在那台資產的區域。有例外的、被降噪的照樣算：例外和降噪不改這個數字，要分開看用清單上的條件 | 已解決的；對不到資產的主機上的結果（它們還不是發現） | 送掃描結果的來源裡，最久沒更新的那一個最後一次成功的時間；有來源過期時標出來。數字本身是存起來的，跟著每一筆發現的變動更新 |
| `vulnerability-findings-known-exploited` | 上面那些發現裡，弱點在已知被利用的清單上的 | 弱點離開清單之後的發現 | 同上；已知被利用的清單照最後一批情資 |
| `weaknesses-known-exploited` | 在已知被利用的清單上、而且在看的人的範圍內至少有一筆還在的發現的弱點。一個弱點不管有幾筆發現都只算一個 | 清單上、但我們沒有發現的弱點 | 同上 |
| `assets-not-scanned` | 在用的資產裡，最近 30 天（設定值）沒有任何一次弱點掃描掃到的：從來沒掃到的，加上最後一次是 30 天以前的 | 已經退場、已經併入別台、可能已不存在的資產；掃描器看到、但對不到資產的主機（它們在「對不到資產的主機」） | 每小時和每一批掃描結果做完之後算一次，畫面寫出是什麼時候算的；送掃描結果的來源過期時標出來 |
| `vulnerability-findings-lapsed` | 超過 90 天（設定值）沒有任何掃描再確認、被平台結束的弱點發現，而且到現在沒有再被掃到。它們沒有被修好，只是不知道還在不在：多半是那台主機不再被掃了 | 掃描說修好了、或掃過而沒看到的（那些是真的解決）；又被掃到、重新打開的 | 數的那一刻。平台每天找一次 |
| `data-sources-stale` | 在用、有預期的更新間隔、超過間隔沒有成功匯入的來源 | 停用的來源；沒有預期間隔的來源（人整理的清單） | 數的那一刻 |
| `tasks-open` | 還沒開始、處理中、等確認的任務：自己資料範圍內的區域的，加上派給自己群組的 | 已經結束的；已經取消的 | 數的那一刻 |
| `tasks-overdue` | 還沒開始或處理中，而且過了到期的時刻 | 等確認的（回報做完之後不算逾期）；已經結束或取消的 | 數的那一刻 |
| `tasks-escalation-due` | 逾期，而且過了到期的時刻加上寬限期 | 還在寬限期內的 | 數的那一刻 |
| `tasks-due-soon` | 還沒開始或處理中、還沒逾期、七天（168 小時）內到期 | 已經逾期的（它在「逾期的任務」）；等確認的 | 數的那一刻 |
| `tasks-by-default-rule` | 未完成，而且是因為沒有指派規則符合才派到現在這個群組 | 之後被人改派過的 | 數的那一刻 |
| `my-tasks-open` | 未完成，而且派給我所在的群組 | 派給別的群組、只因為在我的資料範圍內才看得到的 | 數的那一刻 |
| `my-tasks-due-soon` | 派給我所在的群組、還沒逾期、七天內到期 | 同「七天內到期的任務」 | 數的那一刻 |
| `my-tasks-overdue` | 派給我所在的群組，而且逾期 | 同「逾期的任務」 | 數的那一刻 |
| `evaluation-results-failing` | 不合格的評估結果：一台設備對一條適用的控制項一筆，控制項是正式的。有例外蓋著的也在裡面：結果還是不合格，要分開看用清單的 `isExcepted` | 只觀察的控制項的不合格；評估不了的 | 送設定的來源裡，最久沒更新的那一個最後一次成功的時間；有來源過期時標出來。設定一進來就評，結果和設定一樣新 |
| `evaluation-results-unevaluated` | 評估不了的評估結果：平台沒有定義、設定讀不出來、控制項沒有這個平台的檢查、少了參數、設定太舊；控制項是正式的 | 完全沒有收到設定的設備：它沒有結果，這裡數不到 | 同上 |
| `findings-without-task` | 還在、而且不在任何一張還沒結束的任務裡的發現：自己資料範圍內的區域的 | 已經解決的；已經在任務裡的。只觀察的控制項的不合格不登記發現，所以不在裡面；有生效中的例外蓋著的（它們在例外那一邊，FEAT-0024）；被降噪的（FEAT-0025） | 數的那一刻。發現靠事件進到任務這一邊，通常慢幾秒 |
| `matrix-violations` | 違規：一條設備規則放行的超出區域矩陣的一格。歸在流量進去的那個區域，流量是往外面時歸在它出來的那個區域。矩陣只觀察的時候也數。有例外蓋著的也數，要分開看用清單的 `isExcepted` | 沒有政策管的流量；判斷不了的規則（它在「判斷不了的規則」）；關著的和拒絕的規則 | 送規則的來源裡，最久沒更新的那一個最後一次成功的時間；有設備在等著重新比的時候標出來 |
| `rules-undetermined` | 開著的允許規則裡比不出結果的：整條判斷不了，或有一部分判斷不了、而比得到的部分沒有違規。依設備所在的區域算 | 有一部分判斷不了、但已經比出違規的（它算違規）；關著的和拒絕的規則 | 同上 |
| `exceptions-active` | 生效中的例外：最後一關核准了，還沒到期、沒有被撤銷、也沒有結束。看得到的才算：歸在自己範圍內區域的、自己申請的、對整條控制項的 | 還在等核准的；已經結束的。它數的是幾張例外，不是蓋住幾筆發現 | 數的那一刻。到期由每小時的工作處理，剛過期的最慢一小時後才不算 |
| `exceptions-expiring` | 生效中、30 天內到期（設定值）的例外 | 已經有續期生效的：它到期時發現不會回來 | 同上 |
| `exceptions-pending` | 送出了、還沒有最後決定的例外 | 草稿；被退回、等申請人補件的 | 數的那一刻 |
| `my-exceptions-awaiting` | 打開的那一關現在輪到我可以決定的例外：區域在我的範圍內、我在那一關的群組裡、不是我申請的、這一次送出我沒有決定過前面的關 | 等別人的；我自己申請的 | 數的那一刻 |
| `findings-muted` | 還在、被至少一條生效中的降噪規則蓋住、而且沒有生效中的例外的發現：自己資料範圍內的區域的。它們照樣算在合規率和「不合格的結果」裡：降噪不改任何數字，這個數字是在說有多少東西被收起來了 | 有例外蓋著的（它們照例外算）；已經解決的 | 數的那一刻。降噪靠事件和背景的工作，規則剛建或剛改時慢幾秒到幾分鐘 |
| `compliance-rate` | 合格的結果占「合格加不合格」的比例；每一筆是一台設備對一條適用的控制項（CONTROL-Q07）。旁邊的「計入例外的合規率」把兩種例外算進去：誤判的那一筆不算，有補償控制的當作合格；其餘的例外仍然算不合格（EXCEPT-Q01）。原始的合規率永遠顯示 | 評估不了的結果；只觀察的控制項的結果；沒有收到設定、或沒有任何控制項適用的設備，它們沒有結果 | 同上 |
| `scan-coverage` | 在用的資產裡，最近 30 天（設定值）被弱點掃描掃到的占多少。旁邊的「登入掃描的涵蓋率」只算登入進去掃的 | 已經退場、已經併入別台、可能已不存在的資產不在分母裡；掃描器看到、但對不到資產的主機不在分子裡。沒有任何在用的資產時沒有比率 | 同「沒被掃到的資產」 |

## 加一種小工具

1. 它算的東西要有一張清單，條件在那張清單上篩得出來。篩不出來就先替清單加條件：數字點不進清單的小工具不做。
2. 那張清單要有筆數操作：契約裡在清單旁邊加一個 `count…` 的操作，標 `x-smc-count-of`，條件引用和清單同一組參數。
3. 在上面兩張表各加一列，在契約的 `WidgetKind` 和 `DashboardWidget` 加這個代碼。新的分類另外加進 `WidgetBreakdown` 和那個筆數操作的 `groupBy`。
4. 存快照的，由擁有資料的模組提供這個數字每個區域的值（FEAT-0010〈每天的快照〉）。
5. 兩邊的測試照這兩張表寫：後端驗「數字等於清單的總筆數」，前端驗「送出的條件就是表上寫的」。

比率的小工具照同樣的步驟，加在〈比率的清單〉：第 2 步換成「要有比率操作」，契約裡標 `x-smc-rate-groups`，指到依類別列出比率的清單操作，兩個操作收同一組條件；後端驗的是「分子和分母各自等於對應的清單的總筆數」。
