# FEAT-0021 沒有政策管的流量、矩陣變更的試算、小工具（MVP-5 的第四份）

**草稿，還不能實作（2026-11-30）。** 這份規格從元件頁 `domains/connectivity/zone-matrix.md` 寫出來。擋住它的題目還沒有人決定；這裡先照每一題的建議寫，下面〈先假設的答案〉列出假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不能拿去 `/implement`。

元件頁的後一半寫成三份，這是最後一份：

| | FEAT-0019 | FEAT-0020 | FEAT-0021（這一份） |
|---|---|---|---|
| 內容 | 防火牆的規則怎麼進來 | 規則比矩陣、違規和發現 | 沒有政策管的流量的清單，和「照現況起草一格」；矩陣變更的試算；總覽上的兩種小工具 |
| 元件頁的編號 | MATRIX-S02 | MATRIX-S04、C08 到 C11、C13、C14 | MATRIX-C06、C12；DASH-C13 的違規那一部分 |

MVP-5 的三個出場條件在前三份已經都有驗收條件。這一份補的是「矩陣怎麼從現況訂出來」和「改矩陣之前先知道後果」：沒有它們 MVP-5 也驗得過，但訂矩陣的人要自己猜。

這一份疊在 smc-docs #68 上面。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| MATRIX-Q01 沒訂的格子 | 選項 1。沒有政策管的流量列成清單，並且在矩陣上看得到每一對有幾條規則 | 選 2 時沒有這張清單：它們都是違規 |
| EVAL-Q13 試算在哪裡算 | 和 FEAT-0014 一樣，一律在背景算 | 〈試算〉 |
| EVAL-Q21 試算的結果誰看得到 | 清單只列歸在呼叫者資料範圍內的；**總數是全部設備的**，每個看得到這份變更的人都看得到（和 FEAT-0014 不一樣，見下面） | `ZoneMatrixChangeTrial` 的 `total…` 那幾欄 |
| EVAL-Q22 送出時要不要自動算 | 要：送出的那一刻排一次 | 〈試算〉 |
| DASH-C13 違規的小工具 | 兩種：區域矩陣的違規、判斷不了的規則 | `domains/widgets.md` |
| MATRIX-Q28 試算的總數給不給範圍外的（新題目） | 選項 1：給數字，不給內容 | 上面 EVAL-Q21 那一列 |
| MATRIX-Q29 照現況起草一格（新題目） | 選項 1：畫面把這一對現在放行的服務合起來，預填成一格「限制」，放進一份草稿；一樣要核准 | 〈照現況起草一格〉 |

### 和元件頁不一樣的地方

1. **試算的總數是全部設備的。** FEAT-0014 的試算每個人只數得到自己資料範圍內的設備。矩陣是全公司的一份政策，核准的人要知道整個後果；所以多了幾個只有數字的總數。清單（哪一條規則、哪一對區域）仍然只列歸在自己範圍內的。
2. **試算另外數「沒有政策管的流量」前後各幾筆。** 元件頁只寫「多出或少掉幾筆違規」。拿掉一格會讓違規變少，同時讓那些流量變成沒有人管；只看違規的話，拿掉格子看起來永遠是改善。
3. **多一個「這一對現在放行什麼」的查詢**（`summarizeUncoveredFlows`）。元件頁只寫列出來；訂政策的人要的是下一步：照這個起草一格。

### 慣例沒寫到、草稿先這樣寫的

- **清單的條件改成共用的參數。** FEAT-0020 的 `listMatrixViolations` 和 `listRuleComparisons` 的條件原本寫在操作裡；這個 PR 把它們搬成共用的參數，兩個筆數操作引用同一組（`scripts/check.sh` 會比）。行為沒有變。

## Problem Statement

矩陣一開始是空的。範本（FEAT-0018）給得出結構，給不出內容：「機房到對外服務區該放行什麼」要有人知道現在實際開了什麼。這個答案就在設備的規則裡，但 FEAT-0020 只把它數成「沒有政策管的流量幾筆」。

改矩陣的人也看不到後果。把一格改嚴，會多出幾筆違規、是哪些規則；把一格拿掉，哪些違規會消失、那些流量是不是變成沒有人管；把只觀察改成算數，一次會冒出幾筆發現。現在只能核准了再看，看到不對再改一次、再核准一次。

主管登入後的總覽（FEAT-0010）也還沒有網路分區的數字。

## Solution

- **沒有政策管的流量列出來。** 哪一台設備的哪一條規則、在哪兩個區域之間、放行什麼。矩陣上每一對區域看得到有幾條這樣的規則。
- **這一對現在放行什麼。** 選一對區域，回這一對底下所有沒有政策管的規則合起來的服務。畫面拿它預填一格「限制」放進草稿：從現況起草，再由人改嚴。
- **試算。** 對一份還沒核准的變更，把每一台設備的規則和「核准之後的矩陣」比一次，和現在的違規對照：會多哪幾筆、會少哪幾筆、沒有政策管的流量從幾筆變幾筆、會登記和解決幾筆發現。送出時自動算一次，核准的人打開就看得到。試算不改任何東西。
- **兩種小工具。** 區域矩陣的違規、判斷不了的規則；各有筆數操作，可以依區域分。

## User Stories

1. 身為訂政策的人，我想要看到哪些規則放行了矩陣還沒訂的流量，這樣我知道哪幾對區域要先訂。（MATRIX-C12）
2. 身為訂政策的人，我想要在矩陣上直接看到每一對沒訂的區域之間有幾條規則在放行，這樣我不用另外對一張清單。（MATRIX-C12）
3. 身為訂政策的人，我想要選一對區域就看到它們之間現在實際放行了哪些服務，這樣我訂這一格的時候有依據。（MATRIX-C12）
4. 身為訂政策的人，我想要把現況預填成一格限制、放進草稿再改，這樣我不用把服務一個一個抄過來。（MATRIX-C12）
5. 身為訂政策的人，我想要送出之前先試算這樣改會多出或少掉哪些違規，這樣我不會核准之後才發現改錯。（MATRIX-C06）
6. 身為核准矩陣的人，我想要打開一份送來的變更就看得到試算的結果，這樣我知道我核准的是什麼。（MATRIX-C06）
7. 身為核准矩陣的人，我想要知道把只觀察改成算數會一次產生幾筆發現，這樣我可以先和處理的團隊講好。（MATRIX-C13）
8. 身為訂政策的人，我想要試算告訴我拿掉一格之後有多少流量變成沒有政策管，這樣「違規變少」不會被誤會成變好了。（MATRIX-C06）
9. 身為區域的負責人，我想要在試算裡看到會進到我的區域的那幾筆違規是哪些規則。（MATRIX-C06）
10. 身為資安主管，我想要在總覽上看到區域矩陣的違規有幾筆、哪個區域最多，這樣我每天不用點進矩陣也知道狀況。（DASH-C13）
11. 身為資安主管，我想要在總覽上看到有幾條規則判斷不了，這樣我知道「沒有違規」有多少是因為沒比到。（MATRIX-C11）

## Implementation Decisions

### 模組和契約

- 都在 `connectivity` 模組，tag 是 `connectivity`。這個 PR 加了七個操作（共 200 個）。
- FEAT-0020 的 `ZoneMatrixViolationSummaryCell` 多一欄 `uncoveredRuleCount`；`listMatrixViolations`、`listRuleComparisons` 的條件改成共用的參數。
- `WidgetKind` 和 `DashboardWidget` 多兩個代碼；`domains/widgets.md` 多兩列。
- 不新增權限、不新增種類代碼。

### 操作

| 操作 | 方法和路徑 | 權限 | 看得到哪些 | 稽核 |
|---|---|---|---|---|
| `listUncoveredFlows` | `GET /api/v1/uncovered-flows` | `connectivity:read` | 歸在資料範圍內區域的 | 讀取紀錄 |
| `summarizeUncoveredFlows` | `POST /api/v1/uncovered-flow-summaries` | `connectivity:read` | 只算資料範圍內的 | 不記：只有數字、服務和區域 |
| `getZoneMatrixChangeTrial` | `GET /api/v1/zone-matrix-changes/{changeId}/trial` | `connectivity:read` | 看得到那份變更的人。總數是全部的 | 不記 |
| `startZoneMatrixChangeTrial` | `POST /api/v1/zone-matrix-changes/{changeId}/trial` | `connectivity:write` | 同上 | 記 |
| `listZoneMatrixChangeTrialResults` | `GET /api/v1/zone-matrix-changes/{changeId}/trial/results` | `connectivity:read` | 歸在資料範圍內區域的 | 讀取紀錄 |
| `countMatrixViolations` | `GET /api/v1/matrix-violation-counts` | `connectivity:read` | 和 `listMatrixViolations` 一樣 | 不記 |
| `countRuleComparisons` | `GET /api/v1/rule-comparison-counts` | `connectivity:read` | 和 `listRuleComparisons` 一樣 | 不記 |

### 沒有政策管的流量

FEAT-0020 比矩陣的時候已經把它寫進 `connectivity.uncovered_flow`：一條規則、一對最上層的區域一筆，帶著底下實際碰到的幾對（最多留 20 對）和位置。這一份讓它讀得到。

- `listUncoveredFlows` 的每一筆：哪一台設備、哪一條規則、最上層的那一對、位置（底下實際碰到的區域裡包住全部的最小那一個）、底下有幾對、是哪幾對、規則放行的服務。歸在哪個區域照違規的規則（目的的位置；目的是外面時是來源的位置）。
- 條件和違規的清單同一組想法：設備、規則、來源和目的各自「在這個區域或它底下」或「是外面」、區域、API-39 的三個。
- 矩陣的 `defaultPolicy` 是 `block` 的時候這張清單是空的：那些流量是違規（FEAT-0020）。
- 一條規則變成判斷不了的時候，它原本的這幾筆留著，和違規一樣（看不到不等於沒有了）。
- **矩陣上的數字**：`summarizeZoneMatrixViolations` 的每一對多 `uncoveredRuleCount`：位置在這一對或它底下的沒有政策管的流量，是幾條規則造成的。算法和 `violationCount` 一樣照位置、只算呼叫者看得到的。

### 照現況起草一格

`summarizeUncoveredFlows` 收一對端點（來源、目的），回這一對和它底下：

- 幾條規則、幾台設備（`ruleCount`、`deviceCount`）。
- **合起來的服務**（`services`）：這些規則寫明的服務全部併在一起，相接或重疊的埠併成一段，照 FEAT-0018 的寫法。最多 200 段，超過時 `isServiceListCapped` 是 true。
- `isAnyService`：其中有規則放行任意服務。
- 是哪幾對區域之間（`pairs`，每一對有幾條規則，最多 50 對）。

用來起草的做法是畫面的事（MATRIX-Q29）：

1. 在矩陣上點一對沒訂的區域，看到「這兩個區域之間有 N 條規則在放行」和合起來的服務。
2. 按「照現況起草這一格」：畫面在一份草稿裡加一格，政策是限制、服務是合起來的那一組、理由預填「照現況起草，還沒有檢視過」。已經有自己的草稿時加進那一份，沒有就建一份（FEAT-0018 的 `createZoneMatrixChange`、`replaceZoneMatrixChange`）。
3. 人再把它改嚴或改成封鎖，送出，另一個人核准。

- `isAnyService` 是 true 時不能預填成限制：畫面說明有規則放行任意服務，請先決定這一格要允許、限制還是封鎖。
- 這不是「把現況變成政策」的捷徑：照現況起草的格子核准之後，現有的規則都合乎它，違規是 0。這是起點；畫面在這個按鈕旁邊寫明。
- 預填的格子一樣受 FEAT-0018 的規則管：不能比上面合起來的寬（那一對有上層的格子時根本不會是沒有政策管，所以通常沒有上面的格子）。

### 試算

對象是一份還沒決定的變更（草稿或已送出）。

**算什麼。** 把每一台有在比的設備的規則，和「這份變更核准之後的矩陣」比一次（格子和 `defaultPolicy` 照變更；規則、對照表、網段用現在的），做法就是 FEAT-0020 的〈比矩陣〉，不寫任何結果。再和現在的違規對照：

| 結果 | 意思 |
|---|---|
| 會多的（`added`） | 核准之後是違規、現在不是。同一條規則、同一格（或同一個最上層的一對）才算同一筆 |
| 會少的（`removed`） | 現在是違規、核准之後不是 |
| 留著的 | 兩邊都有。不列，只數 |

- 現在是 `unconfirmed` 的違規（那條規則判斷不了）算留著：試算也比不出它。
- 另外數：沒有政策管的流量現在幾筆、核准之後幾筆；核准之後會登記幾筆發現、解決幾筆發現。後兩個照變更之後的 `enforcement` 算：
  - 變更把只觀察改成算數：核准之後的每一筆違規都會登記。
  - 變更把算數改回只觀察：現在的每一筆發現都會解決。
  - `enforcement` 沒變而且是算數：會多的那幾筆登記，會少的那幾筆解決。
  - 沒變而且是只觀察：都是 0。
- 只改 `enforcement` 或嚴重度、沒有動格子的變更也可以試算：違規沒有多也沒有少，要看的是發現的那兩個數字。

**什麼時候算。**

- 手動：`startZoneMatrixChangeTrial`，有 `connectivity:write`、看得到那份變更的人（別人的草稿看不到，是 404）。
- 自動：變更送出的那一筆交易裡排一次（`isAutomatic`）。核准的人打開就有。
- 一份變更只留最後一次；新的一次開始時把舊的結果清掉。正在算的時候再要求一次回 409 `zone-matrix-change-trial.running`。變更已經核准或退回之後回 409 `zone-matrix-change-trial.change-decided`；最後那一次留著可以讀，是核准的人當時看到的。
- **過時**（`isOutdated`）：試算開始之後變更被改過，或矩陣已經不是試算當時的那一版。規則每天都在進來，不算過時的原因；試算上寫著它是什麼時候算的。
- 背景做，一台一個交易（只讀），和 FEAT-0020 的比對同一個工作。狀態是 `queued`、`running`、`finished`；`deviceCount` 和 `comparedCount` 是進度。

**誰看得到什麼。**

- `getZoneMatrixChangeTrial` 的 `total…` 那幾欄、`registeredFindingCount`、`resolvedFindingCount` 是全部設備的，看得到這份變更的人都看得到（MATRIX-Q28）。`addedViolationCount`、`removedViolationCount` 是其中歸在呼叫者資料範圍內的。
- `listZoneMatrixChangeTrialResults` 只列歸在呼叫者資料範圍內的：會多的歸在它核准之後會歸的區域，會少的歸在它現在歸的區域。會多的排前面。可以依 `effect`、設備、區域篩選。

**例子。** 接 FEAT-0020 的例子：矩陣第 1 版、只觀察；`fw-edge-01` 的十二條規則；另外一台 `fw-core-01`（沒有對照表）有一條 `c-201`：`198.51.100.128/26` 到 `203.0.113.0/25`，tcp/8443。現在有三筆違規（`r-105`、`r-108`、`r-109`）和兩筆沒有政策管的流量（`r-110`、`c-201`，都是內網 → 對外服務區，位置機房 → 對外服務區）。

| 變更 | 會多的 | 會少的 | 留著 | 沒有政策管的流量 | 發現 |
|---|---|---|---|---|---|
| 甲：新竹 → 機房改成限制 tcp/443、tcp/3389；新增內網 → 對外服務區封鎖 | 2：`r-110`、`c-201` 違反內網 → 對外服務區，位置機房 → 對外服務區，歸在對外服務區 | 1：`r-105` | 2 | 2 變 0 | 登記 0、解決 0 |
| 乙：`defaultPolicy` 改成 `block` | 2：同樣兩條，依據是 `default` | 0 | 3 | 2 變 0 | 0、0 |
| 丙：拿掉外面 → 對外服務區那一格 | 0 | 1：`r-108` | 2 | 2 變 4（`r-101` 和 `r-108` 現在沒有格子管了） | 0、0 |
| 丁：只把 `enforcement` 改成 `enforce` | 0 | 0 | 3 | 2 變 2 | 登記 3、解決 0 |
| 甲加上丁 | 2 | 1 | 2 | 2 變 0 | 登記 4、解決 0 |

資料範圍只有機房的人看變更甲的試算：總數一樣（多 2、少 1、留 2）；他範圍內的是多 0、少 1，清單只有 `r-105` 那一筆。

`summarizeUncoveredFlows` 問內網 → 對外服務區：2 條規則、2 台設備，服務是 tcp/443、tcp/8443，`isAnyService` 是 false，底下一對：機房 → 對外服務區 2 條。照它起草的那一格是「限制 tcp/443、tcp/8443」。

### 筆數操作和小工具

- `countMatrixViolations`、`countRuleComparisons` 照 FEAT-0010 的做法：收的條件和它的清單完全一樣，回實際的筆數（不停在一萬），可以帶 `groupBy`。
  - 違規可以依 `zone`（歸屬的區域自己的，不含下層）、`basis`、`state` 分。
  - 規則的結果可以依 `zone`（設備的區域）、`outcome` 分。**不能依原因分**：一條規則可以有好幾個原因，分組之後加不回總數（`CountResult` 的規則）。
- 兩種小工具（`domains/widgets.md`）：

  | 代碼 | 名稱 | 筆數操作 | 條件 | 可以分 |
  |---|---|---|---|---|
  | `matrix-violations` | 區域矩陣的違規 | `countMatrixViolations` | | `zone` |
  | `rules-undetermined` | 判斷不了的規則 | `countRuleComparisons` | `outcome=undetermined` | `zone` |

- 兩種都跟頂部列的環境範圍、都存每天的快照。快照的數字由 `connectivity` 給（FEAT-0010 的 `MetricSource`）：每個區域一個數字，違規照歸屬的區域、判斷不了的規則照設備的區域。
- 矩陣只觀察的時候違規的小工具照樣數：它數的是違規，不是發現。小工具的定義上寫明。

### 資料

- **`connectivity.change_trial`**：`change_id`（唯一）、`state`、試算當時變更的版本和矩陣的版本、誰開始的、是不是自動的、開始和結束的時間、要比幾台、比了幾台、七個總數（會多、會少、留著的違規；沒有政策管的流量前後；會登記、會解決的發現）。不受區域管轄：只有數字。
- **`connectivity.change_trial_result`**：`trial_id`、`effect`、`asset_id`、`rule_id`、`rule_key`、`rule_name`、那一格的來源和目的、`basis`、`policy`、`is_any_service`、`excess_services`、位置的來源和目的、`zone_id`、`violation_id`（會少的才有）。標準的 row policy，看的是 `zone_id`。新的一次試算開始時整批刪掉。
- `connectivity.uncovered_flow` 是 FEAT-0020 的表，這一份多兩個索引：`(zone_id, first_detected_at)` 和位置的兩欄。
- 合起來的服務（`summarizeUncoveredFlows`）是讀的時候算的：先照資料範圍和那一對篩出規則，再把它們的服務併起來。照假設的規模（沒有政策管的流量幾千筆）不用先存。

### 規則和錯誤碼

| 情況 | 狀態 | `code` |
|---|---|---|
| 變更不存在，或是別人的草稿 | 404 | `zone-matrix-change.not-found`（FEAT-0018） |
| 這份變更沒有試算過 | 404 | `zone-matrix-change-trial.not-found` |
| 正在算的時候又要求 | 409 | `zone-matrix-change-trial.running` |
| 變更已經核准或退回 | 409 | `zone-matrix-change-trial.change-decided` |
| 問「這一對現在放行什麼」時端點不對、區域不存在、兩邊都是外面 | 422 | `uncovered-flow-summary.content-invalid`，`errors` 用 FEAT-0018 的端點代碼 |

### 稽核和讀取紀錄

- 開始試算記一筆稽核紀錄（對象是那份變更）；自動的那一次記在送出那一筆裡。試算本身不改資料，沒有別的。
- `listUncoveredFlows`、`listZoneMatrixChangeTrialResults` 標了 `x-smc-read-audit`，種類用 `device-rule`（讀到的是規則落在哪裡）。
- 規則的名稱、區域的名稱不進 log 和事件。

### 畫面

| 頁面 | 內容 | 用到的操作 |
|---|---|---|
| 區域矩陣（FEAT-0018、FEAT-0020 的頁面） | 沒訂的那一對多一個數字：幾條規則在放行。點下去開面板：合起來的服務、是哪幾對區域、哪些規則；「照現況起草這一格」 | `summarizeZoneMatrixViolations`、`summarizeUncoveredFlows`、`listUncoveredFlows` |
| 區域矩陣 › 沒有政策管的流量（`/zone-matrix/uncovered`） | 清單：設備、規則、最上層的那一對、位置、放行的服務、底下幾對。篩選和違規的清單一樣 | `listUncoveredFlows` |
| 一份變更（FEAT-0018 的 `/zone-matrix/changes/{changeId}`） | 多一段「試算」：會多幾筆、會少幾筆、留著幾筆；沒有政策管的流量從幾筆變幾筆；會登記和解決幾筆發現；什麼時候算的、是不是過時；「重新試算」。底下是會多和會少的清單（你的資料範圍內的） | `getZoneMatrixChangeTrial`、`startZoneMatrixChangeTrial`、`listZoneMatrixChangeTrialResults` |
| 核准的 Dialog（FEAT-0018、FEAT-0020） | 「影響」那一段改用試算的數字；沒有試算或已經過時時寫明，並且可以先重新試算 | `getZoneMatrixChangeTrial` |
| 總覽（FEAT-0010） | 兩種新的小工具，照 `domains/widgets.md` | `countMatrixViolations`、`countRuleComparisons` |

- 會少的違規用和「會多的」不同的樣子顯示；**沒有政策管的流量變多時另外標出來**，旁邊寫「這些流量之後沒有任何格子管」。
- 試算的總數旁邊寫「全部設備」；清單上方寫「只列你的資料範圍內的」。兩個數字不一樣的時候看得出為什麼。
- 過時的試算用灰色顯示，旁邊是「重新試算」。
- 規則的內容、區域的名稱不寫入瀏覽器的儲存。

### 請別的規格多做的事

- **FEAT-0018**：送出變更的那一筆交易多排一次試算（這一份的票 02 加）；核准的 Dialog 的「影響」改用試算的數字（票 06）。
- **FEAT-0020**：`ZoneMatrixViolationSummaryCell` 多一欄；兩張清單的條件改成共用的參數（契約已經改）。FEAT-0020 的 AC-0020-86 寫「改成算數時帶上違規清單的筆數」：有了試算之後改用 `registeredFindingCount`（票 06 的 AC-0021-52 取代那一句）。
- **FEAT-0010**：`MetricSource` 多一個實作（`connectivity`）。

## Testing Decisions

- **試算和真的比對用的是同一段計算**：測試要驗的是「試算說會多的那幾筆，核准之後真的多了」。每一個例子的變更都這樣驗一次：先試算、記下結果，再核准、等比對做完，兩邊對起來（AC-0021-20）。
- **試算不改任何東西**另外驗：試算前後，違規、發現、規則的結果、沒有政策管的流量逐筆一樣（AC-0021-19）。
- **筆數操作**照 `domains/widgets.md` 第 5 步：數字等於清單的總筆數；分組加起來等於總數。
- **每個操作三個測試**（AUTHZ-50）。試算的清單用歸屬的區域測範圍；總數那幾欄另外驗「範圍外的人看到的數字一樣」。
- **畫面**：`pnpm screenshot` 截矩陣上的面板（照現況起草）、沒有政策管的流量的清單、變更上的試算（有會多和會少的）、過時的試算、兩種小工具。

## Out of Scope

- **把矩陣的違規算進合規率、對到條文。** MATRIX-Q23。
- **照現況自動訂整張矩陣。** 一次只起草一格，而且要人看過、另一個人核准。
- **試算規則的變更**（「我想在這台設備上加這條規則，會不會違規」）。那是 NET-06（P3）；`lookupZoneMatrix` 已經答得出「這一對、這個服務准不准」。
- **試算對照表或網段的變更。**
- **沒有政策管的流量的小工具。** 它是訂政策的人在矩陣上看的，不放總覽。
- **依原因分判斷不了的規則。** 上面〈筆數操作和小工具〉。

## Further Notes

- 元件頁在 `domains/connectivity/zone-matrix.md`。這個 PR 在上面加了兩題（MATRIX-Q28、Q29），並把規格那一格改了。
- **例子是算出來的**：`/home/claude/work/feat0020/trial.mjs`（只在雲端，不進 repo）。
- **沒有量的**：試算花的時間和全部設備重新比一次一樣（FEAT-0020 的票 05 要量的那個數字）。
- 做完這一份，元件頁「區域矩陣與違規」的每一個編號（MATRIX-C01 到 C14）都有規格草稿了。
- 票在 `issues/`，六張，都是 `draft`：01 沒有政策管的流量；02 試算怎麼算；03 讀試算；04 筆數操作和小工具；05 矩陣上的面板和清單；06 變更上的試算和總覽。
