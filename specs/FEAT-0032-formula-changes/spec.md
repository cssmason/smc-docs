# FEAT-0032 公式的修改：提出、試算、核准、重算（MVP-7 的第六份）

**草稿，還不能實作（2026-11-30）。** 這份規格從元件頁 `domains/scoring/scores.md` 寫出來（SCORE-C05、SCORE-C11 的後一半）。擋住它的題目還沒有人決定；這裡先照每一題的建議寫，下面〈先假設的答案〉列出假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

**這是 MVP-7 的第六份。** 前五份把分數做出來了，但公式只有內建的第 1 版，而且每個數字都是先填的。這一份讓它改得動：

| | 內容 | 模組 |
|---|---|---|
| 一份修改 | 整份新的數字加上理由。一個人提出，另一個人核准；一次只有一份在等 | `scoring` |
| 試算 | 核准之前先算：幾個弱點換級、幾筆發現換嚴重度、幾台資產換等級、幾筆期限會動、幾張任務一核准就逾期、幾筆會從降噪裡出來 | `scoring`、`core`、`workflow`、`exception` |
| 核准之後 | 新的一版當場生效，背景把每個弱點、每一筆發現的嚴重度、每一台資產重算一遍；每個分數記著是哪一版算的 | `scoring`、`core` |

這一份疊在 smc-docs #79 上面。契約多 12 個操作（共 267 個）。做法先量過：`docs/measurements/2026-11-23-postgres18/README.md`〈公式的修改〉。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| SCORE-Q09 公式誰可以改、怎麼生效（擋規格） | 選項 1：公式有版本；修改要提出的人以外的人核准，核准前先試算；生效後全部重算，每個分數記下版本。改版前的通知、過去分數的保留和比較留到 P2 | 整份；選 2 時這一份不做 |
| AUTHZ-20 自己送的不能自己決定 | 照做：核准和退回都不能是提出的人，後端檢查，資料庫也擋 | 〈一份修改〉 |
| SCORE-Q17 第一次上線怎麼開始 | 不變：一個部署的設定決定算不算。這一份讓「打開之前先看會動多少」做得到：開一份內容和現行一樣的草稿、試算 | 〈試算〉最後一段 |
| SCORE-Q18 資產的風險等級用哪一組門檻 | 不變：和嚴重度同一組。係數是公式裡的數字，之後用這一份的修改換，不用發布後端 | |
| TASK-Q09 嚴重度變了期限跟著變 | 改公式也一樣：從同一個起算的時刻、照當時的期限政策重算。試算先寫出「一核准就逾期的任務」有幾張 | 〈核准之後〉；見 SCORE-Q26 |
| SCORE-Q24 誰可以提、誰可以核准（新題目） | 選項 1：資安人員提（`scoring:write`），規則核准人核准（`scoring:approve`）；公式不受區域管轄，兩個權限都不看資料範圍 | `security/authorization.md` 的角色表 |
| SCORE-Q25 核准之前一定要有試算嗎、多久算過期（新題目） | 選項 1：一定要。內容改過、現行的公式換了、或超過 7 天，就算過期，要重跑 | 〈試算〉；`smc.scoring.trial-max-age` |
| SCORE-Q26 改公式讓嚴重度升級的發現，期限從哪一天起算（新題目） | 選項 1：照 TASK-Q09，同一個起算的時刻。所以門檻往下動的修改會讓一批任務當場逾期；試算把這個數字寫出來，由核准的人看 | 選 2 時 `workflow` 要分得出「為什麼變」，事件要多帶原因 |
| SCORE-Q27 改公式的那一次重算套不套「往下降的緩衝」（新題目） | 選項 1：不套。新的嚴重度就是新分數對到的那一級（已知被利用至少是高照舊）；之後平常的重算照樣有緩衝 | 〈核准之後〉 |
| MODEL-Q09 沒有人訂的事件 | 沒有新的事件。公式生效留稽核紀錄；發現的嚴重度變了走已經有的那一個 | |
| FINDING-Q12 量有多大 | 還沒有數字。照 2 萬個弱點、254 萬筆還在的發現、30 萬台資產量過 | 票裡要附的數字 |

### 和元件頁不一樣的地方

1. **`scoring.formula` 不加「狀態、誰送出、誰核准」那幾欄。** 元件頁說這幾欄跟著公式的修改加。這一份把修改放在另一張表（`scoring.formula_change`）：公式那張表只有生效過的版本，多一欄指回是哪一份修改做出它的。草稿、被退回的修改不是公式的一版。
2. **試算不只數發現和任務。** SCORE-C05 寫「有多少筆發現會換嚴重度、多少張任務的期限會變」。量的時候看到另外兩樣跟著動：資產的風險等級（門檻動了，分數不變、等級會變），和降噪規則（規則有嚴重度的上限，升到重大的發現會從規則裡出來）。這兩樣也算。
3. **公式改版的那一次，每一列都寫。** 元件頁和前幾份都是「有變才寫」。弱點的分數和資產的分數每一列記著公式的版本；換版之後每一列都要帶新的版本，所以每一列都寫。發現那一邊照舊：嚴重度有變的才寫、才發事件。
4. **改公式的那一次不套往下降的緩衝**（SCORE-Q27）。元件頁沒有寫到。

### 慣例沒寫到、草稿先這樣寫的

- **內容整份送，不是只送改的那幾個數字。** 形狀和 `getScoringFormula` 回的 `definition` 一樣；畫面拿現行的來改。核准的人看到的那一份就是生效之後的整份，不用自己把「改了什麼」疊回去。哪幾個數字不一樣由後端比出來（`changedSettings`）。
- **設定的寫法有兩種**：`changedSettings` 用點分開的路徑（`thresholds.critical`），給人看；錯誤的 `pointer` 照 `contracts/conventions.md` 用 JSON Pointer（`/definition/thresholds/critical`）。
- **試算的數字是全公司的**，不照看的人的資料範圍：公式本來就管全公司。只有筆數，沒有任何一筆發現或資產的識別碼；和 `listScoringRuns`、矩陣試算的總數是同一種做法。
- **一次只有一份在等核准**，和矩陣的變更一樣（FEAT-0018）：兩份都是整份的數字，同時等著的話，後核准的會把先核准的蓋掉。

## Problem Statement

公式是全公司先後順序的來源，而它現在改不動：

- **每個數字都是先填的。** 評分每一級幾分、門檻放在哪裡、資產的係數多少，都要拿真的資料看過才知道合不合用（SCORE-Q01 到 Q06、Q18）。上線之後一定會調，而且不只一次。現在要改只能改 migration、發布一版後端。
- **改之前沒有人知道會動多少。** 公式一改，發現的嚴重度、資產的風險等級、任務的期限、降噪規則蓋得住的範圍一起動。把「重大」的門檻往下移五分，可能是三筆，也可能是八萬筆發現升級、一萬多張任務當場逾期。
- **不能一個人說了算。** 它等於同時改掉全公司每個人明天要先做什麼（AUTHZ-20）。
- **稽核的人問不到。** 「這一筆去年十二月為什麼是高、現在是重大」的答案是公式換過版；現在沒有地方記誰提的、誰核准的、為什麼。

## Solution

- **一份修改**是整份新的數字加上一段理由，對著現行的那一版寫。資安人員起草，草稿只有自己看得到；數字合不起來（門檻的順序、加起來超過 100、定義的分數落在別的等級裡）當場告訴他是哪一個。
- **試算**在背景算，幾秒到十幾秒：每個弱點在新的數字下幾分、哪一級；還在的發現有幾筆會顯示成另一級；有分數的資產有幾台換分數、幾台換等級；任務那一邊幾筆期限提前或延後、幾張任務的到期日會變、幾張當場逾期、會不會自己開出一批任務；降噪那一邊幾筆會出來、幾筆會被收起來。點得開是哪些弱點。數字是全公司的。
- **送出**之後等另一個人。核准的人看到同一份數字、同一份試算；試算要是對著這一份內容、現行的這一版算的，而且沒有放超過七天，不然不能核准。自己提的不能自己核准。
- **核准**的那一刻新的一版生效。背景把每個弱點重算、把嚴重度變了的發現對齊（每筆一個事件，任務、弱點清單、降噪、資產的分數各自跟上）、把每一台資產重算。重算的紀錄多一種原因「公式改版」。做到一半時，每個分數旁邊的版本說得出它是哪一版算的，解釋也照那一版。
- **歷史**就是核准過的修改：哪一天、誰提的、誰核准的、為什麼、改了哪幾個數字、變成第幾版。

## User Stories

1. 身為資安人員，我想要把公式的數字改成一份草稿、寫上理由，這樣可以先試、再給主管看。（SCORE-C05）
2. 身為資安人員，我想要一眼看到草稿和現行的差在哪幾個數字。
3. 身為資安人員，我想要數字合不起來時馬上知道是哪一個、為什麼，不要等到核准才被擋。
4. 身為資安人員，我想要試算告訴我幾個弱點換級、幾筆發現換嚴重度（從哪一級到哪一級）、幾台資產換等級。（SCORE-C05）
5. 身為資安人員，我想要試算告訴我任務那一邊：幾筆期限提前、幾張任務的到期日會變、幾張一核准就逾期。（SCORE-C05）
6. 身為資安人員，我想要試算告訴我降噪那一邊：幾筆會從規則裡出來、幾筆會被收起來。
7. 身為資安人員，我想要點開看是哪些弱點會動、從幾分哪一級到幾分哪一級。
8. 身為資安主管，我想要核准之前看到同一份試算，而且確定它算的是我正在看的這一份內容、現在生效的這一版。（SCORE-Q25）
9. 身為資安主管，我想要自己提的修改不能自己核准。（AUTHZ-20）
10. 身為資安主管，我想要退回時寫原因；提的人另外開一份再送。
11. 身為資安主管，我想要核准之後看得到重算做到哪裡、做完沒有。
12. 身為資安人員，我想要核准之後每一張清單、每一張任務、每一台資產的等級都照新的公式，不用我做任何事。
13. 身為稽核人員，我想要看到公式的每一版：誰提的、誰核准的、什麼時候生效、改了哪幾個數字、為什麼。（SCORE-C11）
14. 身為稽核人員，我想要每個分數說得出是哪一版算的；重算做到一半時，解釋和分數是同一版。（SCORE-C11）
15. 身為平台管理者，我想要在打開分數之前先知道會有多少筆發現換嚴重度。（SCORE-Q17）
16. 身為資安主管，我想要把資產的係數調到合用，不用等發布。（SCORE-Q18）
17. 身為資安人員，我想要送出之後還能收回來改。
18. 身為資安人員，我想要現行的公式換版之後，我還沒送出的草稿提醒我它是對著舊的那一版寫的。

## Implementation Decisions

### 模組和契約

十二個操作，都在 `scoring`，都不受區域管轄：

| 操作 | 權限 | 做什麼 |
|---|---|---|
| `listScoringFormulaChanges` | `scoring:read` | 修改的清單，新的在前。別人的草稿不在裡面 |
| `createScoringFormulaChange` | `scoring:write` | 建一份草稿 |
| `getScoringFormulaChange` | `scoring:read` | 一份修改：整份數字、它對著的那一版、哪幾個數字不一樣 |
| `replaceScoringFormulaChange` | `scoring:write` | 換掉草稿的內容，整份 |
| `deleteScoringFormulaChange` | `scoring:write` | 丟掉草稿 |
| `submitScoringFormulaChange` | `scoring:write` | 送出，等核准 |
| `withdrawScoringFormulaChange` | `scoring:write` | 收回，變回草稿 |
| `approveScoringFormulaChange` | `scoring:approve` | 核准：新的一版生效，開始重算 |
| `rejectScoringFormulaChange` | `scoring:approve` | 退回 |
| `startScoringFormulaChangeTrial` | `scoring:write` | 開始試算，回 202 |
| `getScoringFormulaChangeTrial` | `scoring:read` | 最後一次試算：狀態和數字 |
| `listScoringFormulaChangeTrialWeaknesses` | `scoring:read` | 那一次試算裡會動的弱點 |

- 已經有的操作多回幾樣：`getScoringFormula` 多 `changeId`（是哪一份修改做出這一版；第 1 版沒有）和 `isRecalculating`；重算的紀錄（`listScoringRuns`）的原因多一種 `formula`，那一種帶 `changeId`，`changedAssetCount` 改成「分數或等級變了的」。
- 權限多兩個（共 25 個）：`scoring:write` 給資安人員，`scoring:approve` 給規則核准人（`security/authorization.md`）。動作還是那四種。
- 種類代碼多兩個：`scoring-formula`（公式的一版）、`scoring-formula-change`（一份修改）。
- `core` 多一個入口和一個公開的介面，見〈給其他模組的〉。`workflow` 和 `exception` 各實作那個介面。`scoring` 不依賴 `workflow`（`domains/modules.md`）。
- 沒有新的事件、小工具和筆數操作。

### 例子

驗收照這一節，接在 FEAT-0031 的例子後面（1 月 10 日的樣子）。這裡多兩筆發現、兩張任務，和三個人：

- 1 月 11 日，掃描器甲的一批裡多了兩筆 CVE-2099-0001，嚴重度都是高。**F13** 在 fw-01（辦公室）。**F12** 在 web-01（對外服務區）的另一個位置；降噪規則 R1（對外服務區，高以下）還在生效，F12 一進來就被降噪。例外 E1、E3、E4、E5 也都還在生效。
- **任務**（自動開是關的，都是人挑的）：T1 是機房的 CVE-2099-0001，裡面是 F5，從 12 月 1 日起算；T2 是辦公室的 CVE-2099-0001，裡面是 F13，從 1 月 11 日起算。期限政策：重大 7 天、高 30 天。所以 T1 在 12 月 31 日到期，已經逾期；T2 在 2 月 10 日到期。例子裡的時刻都當成那一天的同一個時刻。
- **人**：甲是資安人員，同時是規則核准人；乙是資安主管，規則核准人；丙是另一個資安人員。

**1 月 19 日，現行的是第 1 版**

| 弱點 | 評分 | 利用的情資 | 分數 | 嚴重度 |
|---|---|---|---|---|
| CVE-2099-0001 | 9.8 → 58.8 | 百分位 0.90 → 22.5；攻擊程式不知道 → 0 | 81 | 高 |
| CVE-2099-0002 | 8.7 → 52.2 | 已知被利用 → 40 | 92 | 重大 |
| CVE-2099-0003 | 9.1 → 54.6 | 百分位 0.20 → 5；有攻擊程式 → 10 | 70 | 高 |
| CVE-2099-0004（沒有還在的發現） | 7.5 → 45 | 都沒有 → 0 | 45 | 中 |
| `scan-a:C-200` | 6.5 → 39 | 都沒有 → 0 | 39 | 低 |
| CVE-2099-0009 | 6.1 → 36.6 | 已知被利用 → 40 | 77 | 高 |
| `scan-b:X-7`（沒有評分） | 掃描器給重大、高、中、低：57、48、33、12 | | | 中、中、低、低 |

沒有一個弱點正被緩衝撐著（CVE-2099-0001 在 12 月 22 日已經降下來了）。

| 資產 | 算得進去的發現 | 底分 | 分數 | 等級 |
|---|---|---|---|---|
| web-01（對外，關鍵度高：0.9 × 1） | F2（92，重大）、F12（81，高，被降噪照算）、F9（77，高）、F4（39，低，被降噪照算）。F10、F11 是誤判，不算 | 92 + 2 × 2 = 96 | 96 × 0.9 = 86.4 → 86 | 重大 |
| dc-01（內網，關鍵：1 × 0.85） | F6（92，重大，風險接受照算）、F5（81，高） | 92 + 2 = 94 | 94 × 0.85 = 79.9 → 80 | 高 |
| fw-01（內網，關鍵度高：0.9 × 0.85） | F13（81，高）、G1（補償控制、剩餘風險低：算 20，低） | 81 | 81 × 0.765 = 61.965 → 62 | 中 |
| 後來補進清冊的那一台 | F8 是誤判，不算 | | 沒有分數 | |

還在的弱點發現 10 筆：F2、F4、F9、F10、F11、F12（web-01），F5、F6（dc-01），F13（fw-01），F8。

**甲起草 P1：重大的門檻從 85 改成 80**，理由寫「81 到 84 分的弱點都有公開的利用跡象，和 85 分以上的沒有該分開處理的差別」。

- `createScoringFormulaChange`，`baseNumber` 1：201。`changedSettings` 是 `["thresholds.critical"]`，`changedSettingCount` 1，`isStale` false，`hasCurrentTrial` false。
- 丙讀 P1：404（別人的草稿）；丙的清單裡沒有它。
- 甲開始試算（`startScoringFormulaChangeTrial`）：202，`state` 是 `queued`，`isAutomatic` false。完成之後：

| | 數字 |
|---|---|
| 弱點 | `weaknessCount` 7；`scoreChangedWeaknessCount` 0；`severityChangedWeaknessCount` 1（CVE-2099-0001，高變重大） |
| 發現 | `findingCount` 10；`severityChangedFindingCount` 3（F5、F12、F13）；`findingSeverityMoves`：高到重大 3 |
| 資產 | `assetCount` 3；`scoreChangedAssetCount` 0；`levelChangedAssetCount` 1；`assetLevelMoves`：高到重大 1。那一台是 dc-01：還是 80 分，80 分現在算重大。web-01 的 F12 變成重大，底分還是 96；fw-01 還是 62，中 |
| 任務 | `dueSoonerFindingCount` 3（F5、F12、F13），`dueLaterFindingCount` 0，`inTaskFindingCount` 2；`affectedTaskCount` 2，`dueChangedTaskCount` 2（T1 變成 12 月 8 日，T2 變成 1 月 18 日）；`overdueAtOnceTaskCount` 1（T2：1 月 18 日已經過了；T1 本來就逾期，不算）；`autoOpenFindingCount` 0、`autoOpenTaskCount` 0（自動開是關的） |
| 降噪 | `unmutedFindingCount` 1（F12：重大的蓋不住）；`newlyMutedFindingCount` 0 |

- `listScoringFormulaChangeTrialWeaknesses`：一筆，CVE-2099-0001：`currentScore` 81、`currentSeverity` `high`、`score` 81、`severity` `critical`、`movement` `raised`。帶 `movement=lowered`：空的。
- 這時 `hasCurrentTrial` 是 true。

**兩份別的草稿**

- 丙起草 P2，把「高」的門檻從 65 改成 75：422 `scoring-formula-change.content-invalid`，`errors` 兩筆：`/definition/definedSeverityScores/high`（`outside-level`：控制項定義的高是 70 分，落在中裡面）、`/definition/residualRiskScores/high`（`outside-level`）。沒有建出東西。
- 丙起草 P0，內容和第 1 版一樣：201，`changedSettingCount` 0。試算出來會動的數字都是 0（三個總數照舊：7 個弱點、10 筆發現、3 台資產），兩張「從哪一級到哪一級」的表和會動的弱點都是空的。送出：422 `scoring-formula-change.no-change`。丙把它刪掉。

**送出和核准**

- 甲送出 P1：`state` 是 `proposed`。上一次試算還算數，不另外開一個。丙再開一份草稿可以；丙送出自己的另一份：409 `scoring-formula-change.pending-exists`。
- 甲自己核准 P1：403 `scoring-formula-change.own-proposal`。
- 1 月 20 日，乙核准 P1，寫「同意，T2 會當場逾期，已經通知辦公室網路組」：200，`state` 是 `approved`，`resultNumber` 2。`getScoringFormula`：`number` 2、`changeId` 是 P1、`isRecalculating` true。

**重算做完之後**

- 重算的紀錄一列：原因 `formula`、`changeId` 是 P1、`formulaNumber` 2；算了 7 個弱點、0 個分數變了、1 個換了嚴重度；寫了 3 筆發現、3 筆顯示的等級變了；`changedAssetCount` 1。`isRecalculating` 回到 false。
- CVE-2099-0001：81 分、重大，`scoreSeverity` 是重大，`formulaNumber` 2，沒有套用任何規則。其餘六個弱點分數和嚴重度不變，`formulaNumber` 都是 2。
- F5、F12、F13 是重大，各一個「嚴重度變了」的事件（`previousSeverity` 是高）。其餘七筆沒有事件。
- F12 離開 R1，處置變回沒有（一個「處置變了」的事件）；它回到「還沒有任務」，到期日照 FEAT-0024、FEAT-0025：至少是七天後（1 月 27 日）。這一筆是試算裡任務那一段沒有算到的。
- T1 的到期日是 12 月 8 日；T2 是 1 月 18 日，逾期。兩張任務的紀錄各多一筆，寫到期日從哪一天變成哪一天、因為嚴重度變了。
- 資產：web-01 還是 86、重大；dc-01 還是 80 分、**重大**；fw-01 還是 62、中。三列的 `formulaNumber` 都是 2。`countAssetScores` 依等級分：重大 2、中 1。
- P1 的試算 `isOutdated` 是 true（現行的已經是第 2 版）；數字還讀得到。
- 丙那份對著第 1 版寫、還沒送出的草稿：`isStale` 是 true；送出是 409 `scoring-formula-change.stale`；帶 `baseNumber` 2 換掉內容之後送得出去。

### 一份修改

**內容**：`reason`（1 到 2,000 個字）、`definition`（整份，形狀和 `ScoringFormulaDefinition` 一樣，每一欄都要有）、`baseNumber`（對著哪一版寫的）。建立時 `baseNumber` 要是現行的那一版，不是就 409 `scoring-formula-change.stale`。

**狀態**

| 狀態 | 怎麼來的 | 可以做什麼 |
|---|---|---|
| `draft` | 建立；收回 | 作者：換掉、刪、試算、送出。只有作者看得到（別人讀是 404，清單裡沒有） |
| `proposed` | 送出 | 作者：收回。有 `scoring:write` 的人：試算。有 `scoring:approve`、不是作者的人：核准、退回。有 `scoring:read` 的人都看得到 |
| `approved` | 核准 | 只能讀。`resultNumber` 是它做出的那一版 |
| `rejected` | 退回 | 只能讀。要再提就另外開一份 |

- **哪幾個數字不一樣**（`changedSettings`）：建立和換掉時，把內容和 `baseNumber` 那一版逐欄比，不一樣的每一個葉子寫一條點分開的路徑，順序照定義裡的順序。核准之後它說的就是「這一版改了什麼」。`definitionBefore` 是 `baseNumber` 那一版的整份。
- **過時**（`isStale`）：還沒決定的修改，`baseNumber` 不是現行的那一版。內容是整份的數字，照著送會把中間那一版改的數字改回去，所以送出和核准都擋（409 `scoring-formula-change.stale`）。作者帶著 `baseNumber` 換掉內容，就是說「我看過新的那一版了」：`changedSettings` 改成對著新的那一版比。
- **送出**：只有作者。內容再檢查一次；和現行的一模一樣是 422 `scoring-formula-change.no-change`；已經有一份在等是 409 `scoring-formula-change.pending-exists`。送出時，最後一次試算已經完成而且沒過期就沿用，不然開一個（`isAutomatic` 是 true）。
- **收回**：只有作者，變回草稿，試算留著。
- **核准**：不是作者（403 `scoring-formula-change.own-proposal`）；帶 `If-Match`（核准的是他讀到的那一版）；寫一段話。內容再檢查一次。要有完成而且沒過期的試算（409 `scoring-formula-change.trial-required`）。上一次公式改版的重算還沒做完時不能核准（409 `scoring-formula-change.recalculation-running`）。之後的事見〈核准之後〉。
- **退回**：不是作者；帶 `If-Match`；寫原因。
- **刪掉**：只有作者，只有草稿；它的試算一起刪。
- 檢查的順序：存不存在（404）、權限和是不是作者（403）、`If-Match`（428、412）、狀態（409）、內容（422）、試算和重算（409）。
- 分數關著的時候（`smc.scoring.enabled`）這些操作照常，包含核准：公式照樣換版，只是不重算；打開之後第一次每天的那一趟照新的那一版算。

### 內容的檢查

schema 管每個數字自己的範圍（不合是 400，平台回）。數字之間合不合得起來由 `scoring` 檢查，不合是 422 `scoring-formula-change.content-invalid`，`errors` 裡每個不合的設定一筆，全部列出來，不是遇到第一個就停：

| 規則 | `pointer`（前面都有 `/definition`） | `code` |
|---|---|---|
| 門檻由低到高：中 < 高 < 重大，重大不超過 100 | `/thresholds/high`、`/thresholds/critical`（不合的那一個） | `out-of-order` |
| 緩衝比任何兩個門檻的間距小，也比「中」的門檻小 | `/downgradeMargin` | `margin-too-wide` |
| 評分 10 分、利用的情資拿到最多分的時候不超過 100：評分每一級的分數 × 10，加上「已知被利用」和「機率加攻擊程式」裡大的那一個 | `/vulnerability` | `over-100` |
| 「機率」加「有攻擊程式」最多拿到的，不超過「已知被利用」的：已經有人在用的不該比可能有人用的低 | `/vulnerability/knownExploitedPoints` | `known-exploited-too-low` |
| 代替評分的四個數字在 0 到 10 之間；由重大到低不往上 | `/vulnerability/reportedSeverityAsRating/<級>` | `out-of-range`、`out-of-order` |
| 合規和違規四級的分數各自落在同名的那一級裡：重大的不低於重大的門檻，高的在高的門檻和重大的門檻之間，以此類推 | `/definedSeverityScores/<級>` | `outside-level` |
| 剩餘風險三級對到的分數各自落在同名的那一級裡 | `/residualRiskScores/<級>` | `outside-level` |
| 資產的每個係數大於 0、不超過 1；關鍵度的四個由關鍵到低不往上；內網的不超過對外的 | `/asset/criticalityFactors/<級>`、`/asset/unratedCriticalityFactor`、`/asset/internetFacingFactor`、`/asset/intranetFactor` | `out-of-range`、`out-of-order` |
| 其餘的發現最多加的分數，不低於一筆加的 | `/asset/otherFindingsMaxPoints` | `out-of-order` |

- 第 1 版每一條都過。
- 這些規則寫在 `smc-scoring-engine` 裡一個不碰資料庫的函數；建立、換掉、送出、核准、開始試算都呼叫它。
- 因子的種類（用哪些輸入）不在內容裡：加一種因子要改程式。使用者不能寫運算式。

### 試算

**一次試算**是背景的工作。`startScoringFormulaChangeTrial` 建一列、回 202；同一時間全系統只跑一個，其餘排隊（`queued`），照開始的先後。同一份修改已經有一個在排隊或在跑：409 `scoring-formula-change-trial.running`。開始新的試算就取代前一個（前一個的數字和它的弱點刪掉）；每一份修改只留最後一次。服務重啟時，排隊中和跑到一半的重新排進去。哪一步做不了（別的模組那一段丟出例外）：`failed`，log 一行（只有識別碼），要再開一次。

**誰算哪一段**

| 段 | 誰 | 怎麼算 |
|---|---|---|
| 弱點 | `scoring` | 每個弱點的輸入（`vuln.pub_weakness`）交給引擎，用草稿的數字算：分數、分數對到的那一級、嚴重度（已知被利用至少是高；不套緩衝）。沒有評分的弱點算四組。和現在存著的比 |
| 發現 | `core` | `scoring` 把會變的依據和它新的那一列（來源給重大、高、中、低時各是哪一級）交給 `core` 的入口；`core` 數那些依據還在的發現，照「現在顯示的」和「會顯示的」分，只回不一樣的 |
| 資產 | `scoring` | 每一台有分數的資產，用草稿的數字和每個弱點試算出來的分數重算一遍（讀 `core.pub_finding`，例外的效果照 FEAT-0031），和存著的分數、等級比 |
| 任務 | `workflow` | 同一批依據交給 `SeverityTrialSource`；`workflow` 用自己記的每一筆發現的那一列、現在的期限政策和分組規則回八個數字 |
| 降噪 | `exception` | 同一批依據；`exception` 用生效中的規則回兩個數字 |

- **交過去的是會變的依據**：試算出來的那一列，和 `scoring` 現在替它存的不一樣的（還沒有分數的弱點也算）。平常是幾百到幾千個。分數從來沒開過的時候沒有存著的，就是全部。交的是值（識別碼和四個等級），不是讓別的模組來讀 `scoring` 的表。
- **「現在顯示的」**是發現的 `severity`；還沒有的話是來源給的那一級（FEAT-0029 的 `previousSeverity` 同一個意思）。所以分數關著的時候試算，數出來的就是「打開之後有幾筆會換」。
- **八個任務的數字**：
  - `dueSoonerFindingCount`、`dueLaterFindingCount`：嚴重度會變的發現裡，期限會提前、會延後的各幾筆。期限從同一個起算的時刻、照它的區域現在的期限政策算（FEAT-0016）；兩級的天數一樣就都不算。有例外的、被降噪的也在裡面（它們那一列也有期限）。
  - `inTaskFindingCount`：上面兩個數字裡，在一張還沒結束的任務裡的。
  - `affectedTaskCount`：裡面有這種發現的任務。`dueChangedTaskCount`：其中到期日（還在的發現裡最早的那一筆）會變的。
  - `overdueAtOnceTaskCount`：現在沒有逾期、新的到期日已經過了的任務。
  - `autoOpenFindingCount`：沒有任務、沒有例外、沒被降噪的發現裡，嚴重度會變、而且變了之後在自己那一種發現的自動開門檻以上的。自動開是關的就是 0。`autoOpenTaskCount`：它們照分組的鍵合起來、扣掉已經有任務在收的鍵，剩下幾組；每一組至少開一張（一張有上限，可能更多）。
- **兩個降噪的數字**：`unmutedFindingCount` 是現在被降噪、嚴重度變了之後一條規則都不符合的（變成重大，或比規則收的上限嚴重）；`newlyMutedFindingCount` 是現在沒有例外也沒被降噪、變了之後會符合某一條規則的。已知被利用的弱點照舊不會被降噪。
- **任務那一段不知道降噪那一段的答案。** 會從降噪裡出來的發現之後會回到「還沒有任務」或被自動開，這不在任務的八個數字裡。契約的說明和畫面都寫明。量的時候，87,100 筆升級的發現裡 1,214 筆從降噪裡出來，多開了 889 張任務。
- **試算不看的**：合規和違規的發現的嚴重度（它們照定義的那一級，公式改不到；它們在資產的分數裡算幾分會變，算在資產那一段）；生效中的例外（例外照依據和範圍蓋，不看嚴重度；已經簽的不因為嚴重度變了而重簽）；通知；試算之後才進來的發現和情資。

**算不算數**

- `isOutdated`：這一份的內容在試算開始之後換過；或現行的公式已經不是試算對著的那一版（`baseNumber`）；或試算完成超過 `smc.scoring.trial-max-age`（部署的設定，預設 7 天）。過期的試算照樣讀得到。
- `hasCurrentTrial`：最後一次試算是 `finished` 而且沒過期。核准要它是 true。
- 核准的人沒有 `scoring:write` 時自己開不了試算：過期了要請有的人重跑。要不要讓核准的人也能開是 SCORE-Q25 的一部分。

**會動的弱點**（`listScoringFormulaChangeTrialWeaknesses`）：試算時把分數或嚴重度會變的弱點各存一列；清單照「升了幾級」由多到少、再照分數差得多的在前、再照識別碼，可以分頁，可以依 `movement` 篩：`raised`（嚴重度變重）、`lowered`（變輕）、`score-only`（只有分數變）。沒有評分的弱點，四個等級裡有一個嚴重度變重就是 `raised`，沒有變重、有一個變輕是 `lowered`。弱點的編號和名稱從 `vuln.pub_weakness` 來。不受區域管轄。最後一次試算還沒完成：404 `scoring-formula-change-trial.not-found`。

**打開分數之前**（SCORE-Q17）：開一份內容和現行一樣的草稿、試算、看完刪掉。這種草稿建得出來、試得了，送不出去（`no-change`）。分數開著、而且沒有弱點正被緩衝撐著的時候，這樣試出來會動的數字都是 0：這是實作時要留的一個檢查。

**量到的**（2 萬個弱點、254 萬筆還在的發現、30 萬台資產，SQL 這一層）：一次試算 6.5 到 13.5 秒。每個弱點 0.3 秒；發現 1 到 1.4 秒；每一台資產 6 到 7.5 秒；任務和降噪各 0.5 到 2.6 秒。交全部弱點的那一種（分數沒開過）：任務 8.3 秒、降噪 13.1 秒。

### 核准之後

**核准的請求裡**（一個交易）：檢查；`scoring.formula` 多一列，版本是現行的加 1，`effective_at` 是現在，`change_id` 是這一份；這一份變成 `approved`、記下 `resultNumber`；重算的紀錄多一列（原因 `formula`、`change_id`、狀態 `running`）；稽核紀錄。請求到這裡就回應；回應的那一刻起，`getScoringFormula` 回的是新的那一版。

**背景的重算**照 FEAT-0029〈什麼時候算〉的步驟，差在四個地方：

1. **每個弱點都算，每一列都寫。** `scoring.weakness_score` 的每一列帶上新的版本，因子和規則照新的數字重寫；`computed_at` 只有分數或嚴重度變了才動。
2. **不套往下降的緩衝**（SCORE-Q27）：嚴重度就是新分數對到的那一級，已知被利用至少是「高」那一條照舊；`appliedRules` 裡不會有 `downgrade-held`。所以原本被緩衝撐著的弱點，任何一次公式修改之後都會降到分數對到的那一級；試算把它們算在裡面。之後情資引起的重算照樣有緩衝，對著這一次留下的嚴重度比。
3. **發現那一邊照舊**：`core` 替依據記的那一列有變的才寫；那些依據還在的發現對齊，一萬筆一個交易，嚴重度存著的值變了的每一筆一個 `smc.core.finding-severity-changed`。任務（期限）、弱點的清單（排序欄）、資產的分數（放進佇列）、降噪（重看規則）各自訂了它，不用為這一份多做什麼。
4. **每一台資產都重算，每一列都寫**：兩萬台一個交易，每一列帶上新的版本。**存的時候要連版本和等級一起比**，不是只比分數：門檻動了之後，分數不變、等級該變的資產，只比分數會漏掉（量的時候漏了 508 台）。`changedAssetCount` 數的是分數或等級變了的。

- **做到一半**：弱點和資產的每一列記著自己的版本。`getWeaknessScore`、`getFindingScore`、`getAssetScore` 回那一列的 `formulaNumber`，解釋照那一版的數字算（`scoring.formula` 每一版都留著）。`getScoringFormula` 的 `isRecalculating` 是 true。清單在這段時間裡可能新舊混在一起；量到的是一分鐘左右。
- **中斷了接著做**：重算的紀錄停在 `running`、沒有實例在做的時候，服務啟動時接著做；最晚由下一次每天的那一趟補完（它照現行的版本算每個弱點、對齊每一筆發現、重算每一台資產）。接著做的時候，已經是新版本的列不用再算。做完之前不能核准下一份。
- **別的重算不用等**：情資引起的、新的弱點引起的，都照現行的版本算；它們和這一次搶的是同一把 advisory lock（FEAT-0029），不會同時寫同一個弱點。
- **和試算一樣**：中間沒有新的發現、情資、例外進來的話，重算之後弱點換了嚴重度的個數、發現顯示的等級變了的筆數（照從哪一級到哪一級）、資產換了等級的台數，和核准時的那一份試算一樣。這是驗收的條件，也是實作時要留的第二個檢查。
- **期限**（SCORE-Q26）：`workflow` 收到「嚴重度變了」照 FEAT-0016 重算，不分是情資變了還是公式改了。升級的發現期限提前，可能當場逾期。
- **分數關著**：不重算，也不建重算的紀錄；`isRecalculating` 是 false。

**量到的**（核准一份讓 553 個弱點、87,100 筆發現從高變成重大的修改，整批用 SQL 做）：55 秒、1.2 GB 的 WAL。弱點 2 萬列 0.14 秒；`core` 的 553 列 0.08 秒；發現對齊 11.4 秒（每千筆約 0.13 秒、6.7 MB，幾乎都是整頁的影像）；降噪重看 4.2 秒；每一台資產 32.7 秒（每一列都寫）；任務 7 秒。權重整個換掉的那一種（40 萬筆發現換級）照比例是對齊約 52 秒、2.7 GB，沒有量。四個訂閱者一個事件一個事件追上要多久，還沒量。

### 讀

- **`getScoringFormula`**：現行的那一版，多 `changeId` 和 `isRecalculating`。
- **`listScoringFormulaChanges`**：新的在前（照建立的時間、再照識別碼），可以依狀態篩、可以只看自己的或別人的（`isMine`）。別人的草稿不在裡面，也不算在筆數裡。每一筆沒有整份數字，有 `changedSettingCount`。帶 `state=approved` 就是公式的歷史。
- **`getScoringFormulaChange`**：整份數字、`definitionBefore`、`changedSettings`、`hasCurrentTrial`，決定過的帶誰、什麼時候、寫了什麼。回應帶 `ETag`。
- **`getScoringFormulaChangeTrial`**：最後一次試算。排隊中和在跑的只有狀態；完成的帶全部的數字。沒有試過：404 `scoring-formula-change-trial.not-found`。
- **`listScoringRuns`**：可以用 `trigger=formula` 篩出公式改版的那幾次。

### 誰看得到什麼

- 公式、修改、試算都不受區域管轄。有 `scoring:read` 的人看得到現行的公式、每一份不是草稿的修改和它的試算；草稿只有作者。
- 試算只有筆數，是全公司的。一個只看得到一個區域的資安人員，看得到「全公司有 87,100 筆發現會升級」，看不到是哪些；會動的弱點的清單列的是弱點（公開的知識）和它的分數，沒有它在哪些資產上、有幾筆。
- 任務處理人員沒有 `scoring:read`，這幾個畫面他都看不到。
- 平台管理者看得到、不能提也不能核准。

### 給其他模組的

- **`core` 的第四個入口**（前三個是 FEAT-0029 的；一樣只授權給 `scoring`）：給一種發現和一批依據各自的四個值，回「那些依據還在的發現，照現在顯示的和會顯示的各幾筆」，只回兩邊不一樣的。只讀，不寫任何東西，不發事件。依據是用陣列交進去的；找發現走已經有的（依據的種類、依據）那個索引。
- **`core` 公開的型別多一個介面**（暫名 `SeverityTrialSource`，和 `MetricSource`、`FindingSubjectSource`、`FindingAccessSource` 同一種做法）：給一種發現和同樣的一批依據，回這個模組會跟著動的幾個數字（名稱和整數）。`workflow` 回任務的八個，`exception` 回降噪的兩個。實作在自己的模組、自己的交易裡，只讀，帶全部區域。之後有別的模組照嚴重度做事（通知、儀表板的快照），加一個實作就進得了試算；契約要跟著加欄位。
- `scoring` 不開新的 view，不發事件。

### 資料

- **`scoring.formula`** 多一欄 `change_id`（第 1 版是空的）。每一版都留著，不刪。
- **`scoring.formula_change`**：`state`、`base_number`、`reason`、`definition`（`jsonb`）、`changed_settings`（`text[]`）、`result_number`、`created_by`、`submitted_at`、`decided_by`、`decided_at`、`decision_comment`，和共同欄位。一個只對 `proposed` 的唯一索引：同時只有一列在等。`CHECK`：`decided_by` 不等於 `created_by`；`approved` 一定有 `result_number`。不受區域管轄。
- **`scoring.formula_trial`**：`change_id`（一份修改一列，換新的時候取代）、`state`、`is_automatic`、`started_by`、`base_number`、`content_version`（試算開始時那一份修改的 `version`，用來看內容後來有沒有換）、`finished_at`、每一段的數字（`jsonb`），和共同欄位。
- **`scoring.formula_trial_weakness`**：`trial_id`、`weakness_id`（合起來是主鍵）、現在的和會是的分數與嚴重度、沒有評分的四組（`jsonb`）、`movement`、排序用的兩個差。只存會動的弱點。跟著試算刪。
- **`scoring.recalc_run`** 多一欄 `change_id`；`trigger` 多 `formula`。
- **`scoring.weakness_score`、`scoring.asset_score`** 不改欄位（`formula_number` 本來就有）。
- `core`、`workflow`、`exception` 不加表、不加欄位、不加索引。

### 規則和錯誤碼

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 修改不存在，或是別人的草稿 | 404 | `scoring-formula-change.not-found` |
| 不是作者：換掉、刪、送出、收回 | 403 | `scoring-formula-change.not-author` |
| 核准、退回自己提的 | 403 | `scoring-formula-change.own-proposal` |
| 換掉、刪、送出一份不是草稿的 | 409 | `scoring-formula-change.not-draft` |
| 收回、核准、退回一份不在等核准的 | 409 | `scoring-formula-change.not-proposed` |
| `baseNumber` 不是現行的那一版（建立、帶著它換掉、送出、核准） | 409 | `scoring-formula-change.stale` |
| 送出時已經有一份在等核准 | 409 | `scoring-formula-change.pending-exists` |
| 數字合不起來 | 422 | `scoring-formula-change.content-invalid`（`errors` 每個設定一筆） |
| 送出的內容和現行的一樣 | 422 | `scoring-formula-change.no-change` |
| 核准時沒有完成而且沒過期的試算 | 409 | `scoring-formula-change.trial-required` |
| 核准時上一次公式改版的重算還沒做完 | 409 | `scoring-formula-change.recalculation-running` |
| 開始試算：這一份已經有一個在排隊或在跑 | 409 | `scoring-formula-change-trial.running` |
| 開始試算：這一份已經核准或退回 | 409 | `scoring-formula-change-trial.change-decided` |
| 沒有試過；讀會動的弱點時試算還沒完成 | 404 | `scoring-formula-change-trial.not-found` |
| 要 `If-Match` 的操作沒帶、帶的不是現在的 | 428、412 | 平台的 |

### 稽核和讀取紀錄

寫法照 FEAT-0003。

- 七個改變狀態的操作各記一筆，種類 `scoring-formula-change`：建立和換掉記理由和 `changedSettings` 裡每個設定的改前改後；其餘記狀態從什麼變成什麼；核准和退回帶決定的人寫的話。
- 核准另外記一筆，種類 `scoring-formula`：第幾版變成第幾版、每個改了的設定的改前改後、修改的識別碼、核准時那一份試算的五組數字。「誰」是核准的人。這一筆就是稽核的人要找的「哪一天起換了公式」。
- 開始試算記一筆（種類 `scoring-formula-change`）：誰、是不是送出時自己開的。
- 重算是背景的工作：開始和結束在 `scoring.recalc_run`，不另外記稽核；它寫的每一筆發現由 `core` 發事件。
- 這幾個讀的操作不留讀取紀錄：公式不是祕密（FEAT-0029），試算只有全公司的筆數。
- 被拒絕的請求不記稽核。log 只有識別碼和數字。

### 畫面

都在 Console。`SPEC-GAP(FEAT-0032)`：**這幾塊沒有設計稿**；先照下面的文字和設計系統做，截圖給使用者看過再定。

| 畫面 | 誰 | 內容 | API |
|---|---|---|---|
| 設定 › 分數（FEAT-0029，`/scoring/formula`） | 有 `scoring:read` 的人 | 標題旁多「第 2 版，1 月 20 日起生效」，連到做出它的那一份修改。重算中的時候上方一條：「正在照第 2 版重算，這段時間裡有些分數還是照前一版」，做完自己消失。多一塊「修改」：等核准的那一份排最前面；自己的草稿；決定過的，新的在前。有 `scoring:write` 的人看得到「提出修改」 | `getScoringFormula`、`listScoringFormulaChanges` |
| 一份修改（`/scoring/formula/changes/{id}`） | 看得到這一份的人 | 上方：狀態、誰提的、理由、對著第幾版；過時的時候一條警告和「改成對著現行的」。下面是每個數字一列，分五組（弱點的發現、合規和違規的發現、門檻和規則、有補償控制的發現、資產）：現行的值、這一份的值，不一樣的標出來。決定過的多一塊：誰、什麼時候、寫了什麼、變成第幾版 | `getScoringFormulaChange` |
| 同一頁，作者看草稿時 | 作者 | 每個數字可以改。存的時候不合的數字在那一列下面寫原因（照 `errors` 的 `code` 對到固定的句子）。「試算」「送出」「刪除」。送出前如果沒有算數的試算，寫「送出時會自己試算一次」 | `replaceScoringFormulaChange`、`submitScoringFormulaChange`、`deleteScoringFormulaChange` |
| 同一頁的「試算」那一塊 | 看得到這一份的人 | 狀態：排隊中、計算中、完成（什麼時候算的）、過期（為什麼）、失敗。完成的：弱點三個數字；發現一張小表（現在顯示的那一級 → 會顯示的那一級，各幾筆）；資產一張同樣的小表，上面一句「幾台的分數會變」；任務六句；降噪兩句。「看是哪些弱點」開清單：編號、名稱、現在幾分哪一級、會是幾分哪一級，可以篩升級、降級、只有分數變。固定的三句：「數字是全公司的」「任務的數字沒有算進會從降噪裡出來的發現」「之後進來的發現和情資不在裡面」 | `startScoringFormulaChangeTrial`、`getScoringFormulaChangeTrial`、`listScoringFormulaChangeTrialWeaknesses` |
| 核准和退回的 Dialog | 有 `scoring:approve`、不是作者的人 | 核准的 Dialog 重寫三個數字：幾筆發現會換嚴重度、幾張任務會當場逾期、幾筆會從降噪裡出來；一句「核准之後馬上生效，不能收回；要改回來要再提一份」。兩個 Dialog 都要寫一段話才送得出去。沒有算數的試算時核准的按鈕不能按，旁邊寫原因 | `approveScoringFormulaChange`、`rejectScoringFormulaChange` |
| 重算的紀錄（FEAT-0029） | 有 `scoring:read` 的人 | 原因多一種「公式改版」，連到那一份修改 | `listScoringRuns` |

- 試算在排隊或計算中的時候，那一塊每幾秒問一次，直到完成或失敗。
- 作者自己看 `proposed` 的那一份：沒有核准和退回的按鈕，有「收回」。
- 數字的名稱和說明用 FEAT-0029 公式頁已經有的那一組字。
- 選單上「設定 › 分數」旁邊，有一份在等核准、而且看的人可以核准它的時候顯示一個點（`listScoringFormulaChanges` 帶 `state=proposed`、`isMine=false`、一頁一筆）。

### 請別的規格多做的事

1. **FEAT-0005（`core`）**：第四個入口（數會顯示成另一級的發現）；公開的介面 `SeverityTrialSource`。在這一份的票 04 做，放在 `core` 的資料夾。
2. **FEAT-0016（`workflow`）**：實作 `SeverityTrialSource`，回八個數字。訂閱者不用改。票 04。
3. **FEAT-0025（`exception`）**：實作 `SeverityTrialSource`，回兩個數字。訂閱者不用改（FEAT-0031 已經讓它訂「嚴重度變了」）。票 04。
4. **FEAT-0029**：`scoring.formula` 多 `change_id`；重算多一種原因、多三個不一樣的地方（每一列都寫、不套緩衝、中斷了接著做）；三個讀分數的操作照那一列的版本解釋；公式頁多幾塊。票 05、06。它的 Out of Scope 寫的「公式的修改」就是這一份。
5. **FEAT-0030**：存資產的分數時連版本和等級一起比；整張重算在公式改版時每一列都寫；`changedAssetCount` 的意思放寬。票 05。
6. **FEAT-0031**：`residualRiskScores` 從這一份起可以改，有一條檢查（落在同名的那一級裡）。

### 平台要先做的事

沒有新的。背景的工作、時鐘、訂閱者、advisory lock 都是前幾份已經要的；`scoring`、`workflow`、`exception` 對 `core` 的相依本來就有。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，等背景的工作做完（不等時間：測試推工作），看回應和之後讀到的東西。
- **兩段不碰資料庫的計算寫單元測試**（`smc-scoring-engine`）：
  - 內容的檢查：〈內容的檢查〉那張表每一條各一個不合的例子，加第 1 版全部都過、一份有三個地方不合的回三筆。
  - 用草稿的數字算一個弱點：有評分的、沒有評分的四組、已知被利用的至少是高、不套緩衝。
- **〈例子〉從頭走到尾是一個測試**（票 07），接在 FEAT-0031 的例子後面。
- **兩個要留在程式裡的檢查各有一個測試**：內容和現行一樣的草稿，試算出來會動的數字都是 0；核准之後重算的數字和核准時的試算一樣（中間不放任何東西進來）。第二個用三種修改各跑一次：只動門檻、動權重、只動資產的係數。
- **狀態的每一條路**：四個狀態之間允許的每一步各一個測試；不允許的每一步各回寫明的 `code`。`If-Match` 沒帶、帶舊的，各一個。
- **自己不能核准自己**：有兩個角色的人核准、退回自己提的都是 403；直接對資料庫寫 `decided_by` 等於 `created_by` 被 `CHECK` 擋下。
- **同時送出**：兩個人同時送出各自的草稿，只有一份變成 `proposed`，另一份 409。
- **試算**：排隊的順序；同一份第二個 409；新的取代舊的；三種過期各一個（內容換了、現行的換了、把時鐘撥過七天）；別的模組那一段丟例外時是 `failed`，而且之後開得了新的。
- **`core` 的入口和兩個實作**在各自模組的測試：直接呼叫，資料用各模組自己的測試資料。`core` 的那一個另外測「還沒有 `severity` 的發現照來源給的那一級比」。別的模組的帳號呼叫不了 `core` 的入口。
- **重算**：每一列都帶新的版本；不套緩衝（先做出一個被緩衝撐著的弱點，核准任何一份修改之後它降下來）；門檻動了、分數沒變的資產等級有變；跑到一半停掉、啟動之後接著做完，結果和一次做完一樣；做完之前核准下一份是 409。
- **做到一半的讀**：測試讓重算停在弱點做完、資產還沒做的地方：資產的 `formulaNumber` 還是舊的，解釋的每一項加起來等於它的分數。
- **每個新操作的 401、403**；別人的草稿是 404。
- **要附的數字，不當門檻**（票 03、04、05）：照量測的做法在 smc-backend 量一次試算、一次核准之後的重算，和 SQL 這一層量到的並排。
- **前端**用契約產生的 msw mock：表單的每一種錯誤句子、五組數字的對照、試算那一塊的五種狀態、兩張小表、三句固定的話、核准的 Dialog 在沒有算數的試算時不能按、重算中的那一條、選單上的點，各有測試；AC 涉及的畫面有截圖。

## Out of Scope

- **排定生效的日期、改版前的通知**（SCR-05，P2）。核准就生效。
- **保留和比較過去的分數**（SCR-05，P2）。只留現在的分數和它的版本；公式每一版的內容都留著。
- **把公式改回前一版的按鈕。** 要改回來就再提一份、再核准；畫面可以之後加「照第 N 版開一份草稿」。
- **改因子的種類、自己寫運算式。**
- **試算列出是哪些發現、哪些資產、哪些任務。** 只有全公司的筆數和會動的弱點。要看「我的區域會動多少」等有人要。
- **試算算進降噪放出來的發現會開幾張任務**，和別的跨模組的連鎖。
- **嚴重度升級之後，生效中的例外要不要重簽。** 例外那一頁的題目；這一份不動已經簽的例外。
- **因為公式改了而讓期限從核准那一天起算**（SCORE-Q26 的選項 2）。
- **通知核准的人有一份在等、通知任務的負責人期限變了。** 通知是 P2；先靠畫面上的點和核准的人寫的話。
- **區域裡的修法照「做了能降多少」排**（SCORE-C10）。`vuln` 的讀取面那一份。
- **區域和組織的分數**（SCR-03，P2）。

## Further Notes

- FEAT-0036 的草稿多一張跟著資產的分數寫的表（`scoring.asset_fix_impact`：一個修法在一台資產上降幾分、降不降一級）。核准之後的整張重算會把它一起重寫：門檻動了，「降不降一級」跟著變。試算不算這張表：試算的結果裡沒有「修法的排行會動多少」。這一份不用改。

- 元件頁：分數那一頁新提四題（SCORE-Q24 到 Q27），〈資料模型〉的 `scoring.formula` 和重算的那兩段照這一份改了。
- **定案時加進 `GLOSSARY.md` 的詞**：公式的修改（formula change）、試算（trial，FEAT-0021 已經用在矩陣上，定案時兩邊一起列）、公式的版本（formula number）。
- 票在 `issues/`，七張，都是 `draft`。01、02 是修改本身；03 是試算裡 `scoring` 自己的那一半；04 是別的模組的那一半；05 是核准之後的重算；06 是前端；07 是例子從頭走到尾。02 要 01；03 要 01；04 要 03；05 要 02；06 對著契約產生的 mock 可以同時做；07 要全部。
- **為什麼改公式不套緩衝。** 緩衝是擋每天的情資讓一個弱點在門檻上下跳。公式改版是有人決定、有人核准的一次：把「重大」的門檻從 85 提到 90，就是要 87 分的不再是重大；套了緩衝，87 到 89 分的會被撐住，核准的人看到的結果和他核准的數字對不起來，試算也說不清楚。
- **為什麼每一列都帶版本、都重寫。** 省下來的是三十萬列的一次寫入（量到 6 秒左右）；換到的是三件事：做到一半時每個分數說得出自己是哪一版，中斷了知道從哪裡接，稽核的人問「這個分數是哪一版算的」不用推。
- **為什麼試算要問別的模組，不是自己算。** 任務的期限照區域的期限政策，降噪照每一條規則的條件和上限：那些是 `workflow` 和 `exception` 的資料和規則，`scoring` 讀不到，也不該再寫一份。代價是跨模組的連鎖算不到，所以寫明。
- **量的時候抓到的兩個錯**，都是靠那兩個檢查：拿現行的對自己試，資產那一段不是 0（測試資料裡發現和弱點的等級沒有對齊）；核准之後資產的重大比試算少 508 台（存的時候只比分數）。所以這兩個檢查寫進了驗收。
