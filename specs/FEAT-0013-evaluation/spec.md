# FEAT-0013 規則評估：設定快照、檢查、結果（MVP-4 的第三份）

**草稿，還不能實作（2026-11-25）。** 這份規格從元件頁 `domains/compliance/evaluation.md` 寫出來，是那一頁的第一份；「只觀察」和「檢查的內容」來自 `domains/compliance/controls.md`。兩頁的題目都還沒有人決定，這裡先照建議寫，下面〈先假設的答案〉列出假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

| 元件頁的編號 | 做什麼 | 在哪一份 |
|---|---|---|
| EVAL-C01 到 C05、C08、C12；CONTROL-C02 的「檢查的內容」；CONTROL-C06 | 設定進來、遮掉密碼、存成快照；檢查寫在控制項裡；設定一進來就評；結果和證據；不合格的登記成發現；只觀察 | 這一份 |
| EVAL-C11 | 只做到「每一種平台的設定都分成同一種區塊」，沒有做到「和廠牌無關的寫法」。見〈和元件頁不一樣的地方〉第 1 點 | 這一份做一半 |
| EVAL-C06、C07、C09、C10、C13；CONTROL-C05 | 規則或參數改了就重評、手動重評、每一次評估的清單、設定太舊；試算 | FEAT-0014 |
| CONTROL-C14、C07 | 合規率和合規總覽；用檔案匯入規則 | 合規率在 FEAT-0015，匯入在 FEAT-0017 |
| EVAL-C14、C15、C16 | 防火牆的規則、直接向設備下指令、雲端和主機 | MVP-5、P2-1 |

這一份做完，MVP-4 的第一個出場條件驗得到：一組黃金規則對一個區域的網路設備設定評估，結果附當時的設定片段（票 04 的 AC-0013-37、AC-0013-38）。第二個出場條件（子區域的參數只能更嚴）在 FEAT-0011 驗過寫入；這一份的 AC-0013-39 驗它真的讓同一份設定在兩個區域得到不同的結果。

這一份疊在 smc-docs #60 上面。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| EVAL-Q01 規則的檢查怎麼寫 | 選項 1 的前一半：樣式。一行一行比，可以限定在區塊裡，行裡的值可以和參數比；不開放正規表示式。「對解析出來的每一條 ACL 寫條件」那一半等有事實的時候做 | 〈檢查怎麼寫〉整節；契約的 `ControlLineRuleInput` |
| EVAL-Q02 解析自己寫還是用現成的 | 這一份用不到解析器：只把設定分成區塊，不懂每一行的意思。題目留著，做 ACL 和防火牆規則之前要定 | 選了之後多一張事實的表、多一種檢查；這一份的樣式照舊 |
| EVAL-Q03 第一批支援哪幾種設備 | 平台是資料，不是程式。內建三種通用的寫法；公司有哪些平台，在公司的環境裡定義 | 〈平台〉 |
| EVAL-Q04 設定從哪裡拿 | 選項 1。這一份只有「上傳檔案」這條路（FEAT-0006）；收集器在資料來源的第二份 | 〈設定怎麼進來〉 |
| EVAL-Q05 密碼和金鑰怎麼處理 | 選項 1：進了後端、放進任何一張表之前就換成記號。「是不是眾所周知的預設值」在換掉之前看，記成另一種記號 | 〈遮密碼〉。選 2 時遮蔽搬到收集器，這一節的規則要另外給它一份 |
| EVAL-Q06 過去的設定和結果留不留 | 選項 1：只留最新的 | 〈資料〉 |
| EVAL-Q07 評估什麼時候跑、跑在哪裡 | 選項 1 的一部分：設定進來就評那一台；資產換了區域、平台的定義改了也評。「規則或參數改了就重評」和「每天全部跑一次」在 FEAT-0014。跑在 `compliance` 的背景工作裡，analysis-worker 做出來之後由它接手 | 〈什麼時候評〉 |
| EVAL-Q08 一個結果評的是什麼 | 這一份只有「整台設備」。資源的種類和鍵兩欄先留著 | 選項 1 的另外兩種（一個 ACL、一條防火牆規則）跟著事實做 |
| EVAL-Q09 區域矩陣走不走同一個評估器 | 不在這一份（MVP-5） | 沒有 |
| EVAL-Q10 設定多舊就不算數 | 不在這一份（FEAT-0014）。這一份的結果不會因為設定舊了而改變 | FEAT-0014 |
| EVAL-Q11 誰可以看整份設定 | 選項 1：要 `compliance:admin`，只看得到資料範圍內的，每一次都留讀取紀錄 | `getConfigSnapshotText` 的權限 |
| EVAL-Q12 評估不了的要不要有人負責 | 選項 1 的前一半：不算合格也不算不合格，依原因列得出來。「持續一段時間就開任務給平台管理者」之後做 | 選 2 時 `error` 的結果也登記發現 |
| EVAL-Q13 試算要多快 | 不在這一份。這一份只有「拿一台設備試一條檢查」，當下回 | FEAT-0014 |
| EVAL-Q14 遮到哪裡（新題目） | 選項 1：認得密碼前面的那個字，把那個字之後整行剩下的都換成記號 | 〈遮密碼〉 |
| EVAL-Q15 一條規則要不要只寫一次（新題目） | 選項 1：同一條控制項，每一種平台各寫一組檢查 | 選 2 時要先有 EVAL-Q02 的解析器 |
| EVAL-Q16 規則核准人看不看得到整份設定（新題目） | 選項 1：看得到，因為他有 `compliance:admin` | `security/authorization.md`〈內建的角色〉 |
| EVAL-Q17 設定怎麼對到資產（新題目） | 選項 1：序號、名稱、管理位址依序找；找不到或有兩台以上就不評，列給管理者 | 〈對到資產〉 |
| EVAL-Q18 控制項沒有這個平台的檢查算什麼（新題目） | 選項 1：評估不了（`check-missing`），不是「不適用」 | 〈評哪些〉 |
| EVAL-Q19 結果怎麼跟著資產（新題目） | 選項 1：資產換區域、併入別台、退場、改類型時，那一台馬上重評 | 〈跟著資產〉 |
| EVAL-Q20 遮蔽用的字可不可以拿掉（新題目） | 選項 1：只能加，不能拿掉 | 〈平台〉 |
| CONTROL-Q06 新規則什麼時候開始算數 | 選項 1：可以先只觀察 | 〈只觀察〉 |
| CONTROL-Q25 只觀察由誰選、到期怎麼辦（新題目） | 選項 1：寫在變更的內容裡，核准的人看得到才核准；到期不會自己轉成正式，列成「觀察逾期」 | 選 2（核准時才選）時 `ControlChangeDecision` 多兩欄；選 3（到期自動轉）時多一個排程 |

### 和元件頁不一樣的地方

1. **沒有做到「規則只寫一次」。** 元件頁（和 GRC-03）要的是：不同廠牌的設定先轉成同一種寫法，規則寫一次。這一份只做到一半：每一種平台的設定都分成同一種區塊和行，證據、結果、參數的格式都一樣；但檢查的樣式比的是設備自己的字，所以同一條控制項要替每一種平台各寫一組。要做到寫一次，得有懂每一家寫法的解析器（EVAL-Q02），那一題在雲端的環境裡試不了，也還沒定。先做得出來、看得懂的那一半；之後加事實和條件時，這一份的樣式照舊可以用。新題目 EVAL-Q15。
2. **沒有事實的表**（`compliance.config_fact`）。理由同上。
3. **`parse_status` 四個值變三個**：`readable` 分得出區塊、`unreadable` 分不出來（括號對不起來）、`platform-unknown` 來源說的平台沒有人定義過。沒有「部分讀懂」：分區塊不是全有就是全無。沒有 `parser_version`，換成「遮蔽用的是第幾版的字」。
4. **結果上沒有評估的時間。** 一台設備的每一條規則是一起評的，最後一次評估的時間記在那台設備的快照上；結果只在內容變了才改寫（〈資料〉，量過）。API 回的 `evaluatedAt` 是快照上的那一個。
5. **只觀察寫在變更的內容裡，不是核准時才選。** 元件頁（CONTROL-Q06）寫「核准時選」。這一份讓送出的人寫、核准的人看到才核准：核准的人當場改內容，生效的就不是送出的那一份。新題目 CONTROL-Q25。
6. **對不到資產的設定放在內建的區域「未分區」底下**，不是「沒有區域」。和 FEAT-0007 的想法一樣：受區域管轄的表不用另外處理沒有區域的列，看得到未分區的人才看得到它們。
7. **試算只有一台。** 元件頁的試算（EVAL-C07）是「這樣改會有幾個不合格」，在 FEAT-0014。這一份給訂規則的人一個小得多的東西：拿一台設備的設定跑一條還沒送出的檢查。

### 慣例沒寫到、草稿先這樣寫的

1. **設定快照的 `raw` 是遮過的**（DC-115 寫「存來源回傳的原樣」）。`raw_hash` 算的是遮過的內容：原文的雜湊可以拿來猜密碼，不算也不存。EVAL-Q05 的建議已經說這一點要寫進資料設計慣例。
2. **這種來源整批的原始資料不另外存**（DC-112 寫「另外存到物件儲存」）。沒遮過的設定不落在任何地方。
3. **匯入的那條路多一步「收到時的處理」**（FEAT-0006 的連接器是「純的轉換，不碰資料庫」）。見〈設定怎麼進來〉。
4. **一份很長的文字分段讀。** `getConfigSnapshotText` 不是清單：它用 `fromLine` 和 `lineLimit` 取一段，回 `nextLine`。API-30 到 API-36 講的分頁是清單的。
5. **用 POST 讀，但原因不是敏感資料。** `tryControlCheck` 照 API-71 的寫法（`GET with body payload`），因為它要送的是一整組規則，放不進 query。
6. **`core` 以外的模組存著資產的區域。** `compliance` 不能對 `core.asset` 建外鍵（DC-14），所以快照和結果上的 `zone_id` 靠訂閱資產的事件跟著換（〈跟著資產〉）；FEAT-0007 自己的表用的是外鍵的 `ON UPDATE CASCADE`。
7. **同一張清單有兩種查法，照要看幾個區域選。** 見〈資料〉。這是量出來的，之前的規格沒有碰到。

## Problem Statement

規則庫裡有標準，設備上有實際的設定，中間沒有人在比。現在要知道「哪些交換器還開著 Telnet」，是網路團隊的人登進去一台一台看，或寫一支只有他自己懂的腳本；看完的結果在一張試算表裡，過兩週就不準了。同一條要求在辦公室和廠區的門檻不一樣，腳本裡寫死的是其中一個。

資安人員要的是每天都知道：哪一台、違反哪一條、是哪幾行、照的是哪個區域的門檻。處理的人要的是「改哪一台的哪一行」。稽核要的是這個結果依據哪一版規則、哪一份設定。

設定檔本身是另一個問題：它裡面有密碼、金鑰和 community。把全公司網路設備的設定收進一個系統，那個系統就變成最值得偷的東西。

## Solution

- **設定進來就遮。** 設備的設定用資料來源的那條路進來（先做上傳檔案）。每一份在放進任何一張表之前，密碼、金鑰和 community 就換成記號；原文不落地。整份遮過的文字只有管理者看得到，而且每一次都留紀錄。
- **平台是資料。** 一種平台說的是：設定怎麼分區塊（縮排、大括號、不分）、哪些字後面是密碼。內建三種通用的；公司的平台由管理者在畫面上定義，遮蔽用的字只能加、不能拿掉。
- **檢查寫在控制項裡。** 一條檢查是幾條「行的規則」：這個區塊裡必須有這樣的一行、不得有這樣的一行、每一行都要符合。行裡的值可以和控制項的參數比，所以同一條檢查在不同區域用不同的門檻。它是資料，不是程式，也沒有正規表示式；跟著控制項的變更一起核准、一起有版本。
- **設定一進來就評。** 那台設備所在的區域生效的每一條控制項，各得到一個結果：合格、不合格，或評估不了和原因。不合格的附上是哪個區塊的哪幾行，或少了哪一行。
- **不合格的變成發現**，之後合格了就標成已解決。任務和例外接的是發現。
- **新規則可以先只觀察**：看得到會有哪些不合格，不登記發現。

## User Stories

1. 身為資安人員，我想要設備的設定一進來，它適用的每一條規則就評好，這樣我每天看到的是昨天晚上備份的設定的結果。（EVAL-C01）
2. 身為資安人員，我想要每個結果寫明：哪一台、哪條規則的第幾版、用的是哪個區域訂的值、什麼時候評的、用的是哪一份設定。（EVAL-C02）
3. 身為處理的人，我想要不合格的結果直接告訴我是哪個區塊的哪幾行，或少了哪一行，這樣我不用自己去翻設定。（EVAL-C03）
4. 身為平台管理者，我想要「評估不了」和「不合格」分開，而且寫原因，這樣我知道是設備的問題還是我們的問題。（EVAL-C04）
5. 身為資安人員，我想要依區域、規則、類型、嚴重度、結果篩選；點一台設備看它每一條規則的結果。（EVAL-C05）
6. 身為資安人員，我想要不合格的結果變成發現，之後變合格就自己標成已解決。（EVAL-C08）
7. 身為資安主管，我想要設定檔裡的密碼、金鑰和 community 不顯示，也不存明文。（EVAL-C12）
8. 身為訂規則的人，我想要在控制項裡寫清楚「設備上要有什麼、不能有什麼」，而且門檻用參數，這樣各區域可以訂自己的值。（CONTROL-C02）
9. 身為訂規則的人，我想要送出之前拿一台真的設備試一下這條檢查，看它抓到什麼。（EVAL-C07 的一小部分）
10. 身為訂規則的人，我想要新規則先只觀察一段時間：看得到結果，不開任務。（CONTROL-C06）
11. 身為核准規則的人，我想要在核准「轉成正式」之前，看到現在有幾台會因此多一筆發現。（CONTROL-C06）
12. 身為平台管理者，我想要定義公司有的平台，並且在發現遮漏了什麼的時候加一個字，已經存的設定跟著重遮。（EVAL-C12）
13. 身為平台管理者，我想要看到哪些設定對不到資產、為什麼，這樣我知道資產清冊缺了哪幾台。（EVAL-S04）
14. 身為稽核人員，我想要誰看過哪一台的結果和整份設定都有紀錄。（LOG-08）

## Implementation Decisions

### 模組和契約

- 都在 `compliance` 模組，tag 是 `compliance`。契約是 `contracts/openapi/console-api.yaml`，這個 PR 加了十個操作（共 135 個）。
- FEAT-0011 的契約跟著多了幾樣：控制項的內容多 `checks`、`mode`、`observeUntil`；`ControlSummary` 多 `mode`、`observeUntil`、`isObservationOverdue`、`checkPlatforms`；`listControls` 多三個條件（`mode`、`isObservationOverdue`、`hasChecks`）；變更的 `impact` 多 `observedFailCount`。
- 不新增權限。`compliance:admin` 多管三件事：看整份設定、看對不到資產的設定、定義平台。已經寫進 `security/authorization.md`。
- 種類代碼多四個：`config-platform`、`config-snapshot`、`evaluation-result`、`evaluation-run`，都沒有自己的頁面。
- **動到 `core` 的一個地方**：匯入的那條路多一步「收到時的處理」（下一節）。
- **`compliance` 第一次訂 `core` 的事件**：資產的五個事件（〈跟著資產〉）。這一份自己不發事件；發現的四個事件由 `core` 在登記和解決時發。

### 操作

| 操作 | 方法和路徑 | 權限 | 看得到哪些 | 稽核 |
|---|---|---|---|---|
| `listConfigPlatforms` | `GET /api/v1/config-platforms` | `compliance:read` | 全部 | 不記 |
| `createConfigPlatform` | `POST /api/v1/config-platforms` | `compliance:admin` | 全部 | 記 |
| `getConfigPlatform` | `GET /api/v1/config-platforms/{platformId}` | `compliance:read` | 全部 | 不記 |
| `updateConfigPlatform` | `PATCH /api/v1/config-platforms/{platformId}` | `compliance:admin` | 全部 | 記改前和改後 |
| `listConfigSnapshots` | `GET /api/v1/config-snapshots` | `compliance:read` | 資料範圍內的設備。沒有全文 | 讀取紀錄 |
| `getConfigSnapshotText` | `GET /api/v1/config-snapshots/{snapshotId}/text` | `compliance:admin` | 資料範圍內的；範圍外的回 404 | 讀取紀錄，每一次 |
| `listUnmatchedConfigSnapshots` | `GET /api/v1/unmatched-config-snapshots` | `compliance:admin` | 範圍裡有「未分區」的人才看得到東西 | 讀取紀錄 |
| `listEvaluationResults` | `GET /api/v1/evaluation-results` | `compliance:read` | 資料範圍內的設備。沒有證據 | 讀取紀錄 |
| `getEvaluationResult` | `GET /api/v1/evaluation-results/{resultId}` | `compliance:read` | 資料範圍內的；範圍外的回 404 | 讀取紀錄 |
| `tryControlCheck` | `POST /api/v1/control-check-trials` | `compliance:write` | 那一份快照要在資料範圍內 | 讀取紀錄。不改任何資料，所以沒有稽核紀錄 |

- 平台不受區域管轄（AUTHZ-14）：它說的是一種寫法，不是哪一台設備。
- 快照和結果受區域管轄，區域就是那台資產的區域。兩張清單都收 API-39 的三個條件。
- 清單的條件裡沒有名稱和位址（API-71）：要看某一台，用資產的識別碼（`assetId`）；找資產用 FEAT-0007 的搜尋。
- `updateConfigPlatform` 照 API-50 帶 `If-Match`。

### 設定怎麼進來

設定是外部資料，走 FEAT-0006 的那條路：資料來源、批次、預覽、放行、來源紀錄。這一份提供一個連接器和它寫入的那一側。

**連接器 `network-config`**（`compliance` 擁有）。它產生的是設定快照的來源紀錄；送法先只有上傳。上傳的檔案是 FEAT-0006 的 CSV：一列一台設備，整份設定放在一個用引號包起來的格子裡（RFC 4180 允許格子裡換行）。可以對應的欄位：

| 欄位 | 必要 | 說明 |
|---|---|---|
| `deviceName` | 是 | 來源怎麼叫這台設備 |
| `platform` | 是 | 來源怎麼叫它的平台。對不對得到 SMC 的平台見〈平台〉 |
| `collectedAt` | 是 | 這份設定是什麼時候從設備上取的，RFC 3339。它就是來源紀錄的 `source_updated_at` |
| `config` | 是 | 整份設定的文字 |
| `serialNumber` | 否 | 序號，用來對到資產 |
| `managementAddress` | 否 | 管理位址，用來對到資產。位址空間看這個來源的 `addressSpaceId`（FEAT-0007） |
| `recordKey` | 否 | 這一列在來源系統裡的鍵。沒有對應就用 `deviceName` |

**收到時的處理（`core` 多的那一步）。** FEAT-0006 的第 1 步把收到的每一筆原樣放進暫存，第 2 步才交給連接器。設定不能這樣：原樣一放進暫存，沒遮過的密碼就在資料庫裡了，預覽和「被拒絕的資料」也會帶著它。所以連接器可以多帶一個「收到時的處理」：

- 第 1 步每讀到一筆，先交給它，**放進暫存的是它回的那一份**。之後的每一步（對應、預覽、被拒絕的資料、寫進來源紀錄、`raw_hash`）拿到的都是這一份。
- 它由擁有那種資料的模組實作，可以讀那個模組自己的表（這裡是平台的定義）。它拿到的是這一筆和這個來源的欄位對應；回的是對應到的那幾欄，其中 `config` 那一欄換成遮過的文字。
- **檔案裡沒有對應到的欄位，這個連接器不留。** FEAT-0006 的做法是多出來的欄位照樣留在原樣裡；備份系統匯出的檔案可能另外有一欄就是密碼，所以設定的連接器只留它認得的七欄。
- 它處理不了的那一筆記成被拒絕的資料，原因 `invalid-format`，**不帶原樣**（原樣沒遮過，不能留）。
- 沒有帶這一步的連接器（資產的 CSV）照舊。
- 這種來源整批的原始資料不另外存到任何地方。

**一筆什麼時候被拒絕**（FEAT-0006 的四個代碼）：

| 狀況 | 代碼 |
|---|---|
| 必要的欄位是空的 | `missing-field` |
| `collectedAt` 不是時間，或比現在晚超過一天；`managementAddress` 不是位址 | `invalid-format` |
| 設定超過 100,000 行或 5 MB | `over-limit` |
| 同一個檔案裡同一個鍵出現第二次（FEAT-0006 的規則） | `invalid-format` |

- 來源說的平台沒有人定義過，**不拒絕**：照樣存，狀態是 `platform-unknown`，等有人定義。
- **預覽**（FEAT-0006 的 `getIngestRunPreview`）看得到的是：名稱、來源說的平台和對到 SMC 的哪一種、取得的時間、幾行、對到哪一台資產。沒有設定的文字。
- **內容有沒有變**看的是遮過之後的 `raw_hash`。只換了密碼的設定，遮過之後一樣，算沒變。
- **完整清單**的批次結束後，這次沒出現的來源紀錄照 DC-117 記下 `source_gone_at`。這一份不因此改結果：設備還在不在、設定算不算太舊，是 FEAT-0014 的事。清單上看得到這個時間。
- 沒遮過的原文只在處理那個請求的記憶體裡出現過：不進任何一張表、不進 log、不進稽核紀錄。上傳的暫存檔見〈平台要先做的事〉第 2 項。

### 遮密碼

每一份設定在放進暫存之前照下面的順序處理。輸入是文字，輸出也是文字，**行數不變**：證據上的行號就是網路團隊手上那一份的行號。註解和空行都留著，註解也照樣遮。

1. **金鑰的區塊**：從含有 `-----BEGIN` 的那一行到含有 `-----END` 的那一行，每一行換成記號。
2. **這個平台指定的開頭**（`secretLinePrefixes`）：一行以這幾個字開頭，後面全部換成一個記號。用在「密碼前面沒有任何字提示」的寫法。
3. **密碼前面的字**：一行裡第一個「密碼字」之後，整行剩下的都換成一個記號。密碼字是：
   - 每個平台都有的：`password`、`passwd`、`secret`、`key`、`community`、`passphrase`、`psk`，加上這個平台自己的（`secretWords`）。一個字是它們其中之一，或以連字號或底線接著它們結尾（`encrypted-password`、`pre-shared-key`、`auth_key`），都算。
   - 只認整個字的：`key-string`、`md5`、`sha`。
   - 密碼字後面如果是一個個位數再接別的字（設備用來標「這是哪一種存法」），那個數字也一起換掉。
   - `password=值` 這種寫在同一個字裡的也算。
   - 不分大小寫。密碼字是那一行最後一個字的時候，什麼都不換（`service password-encryption`）。
4. **看起來像密碼的字**：前三步都沒動到的行裡，以 `$`、一兩個英數字、`$` 開頭的字（存下來的雜湊），或 32 個字元以上、只有英數和 `+/=`、同時有字母和數字的字，各自換成記號，那一行其餘的字留著。
5. **放金鑰的區塊**（知道平台怎麼分區塊之後才做得到）：區塊第一行有 `certificate` 或 `private-key`（或以連字號接著它們結尾）的，區塊裡每一行換成記號。

記號有兩種。`[masked]` 是一般的。`[masked-default]` 表示原本的值是眾所周知的預設值：換掉之前拿它（去掉引號、不分大小寫）比這十一個字：`public`、`private`、`admin`、`root`、`guest`、`test`、`password`、`default`、`changeme`、`123456`、`12345678`。只有明文比得出來；存成雜湊或加密過的一律是 `[masked]`。這張清單是程式裡固定的，畫面上不能加：讓人把公司真正在用的密碼填進來比對，等於把它明文存進 SMC。

縮排、行尾的 `{` 和 `;` 都留著，不然區塊會對不起來。

| 設備上的那一行 | 存下來的 |
|---|---|
| `enable secret 9 $9$abcdefg$hijklmnopqrstuv` | `enable secret [masked]` |
| `snmp-server community public RO` | `snmp-server community [masked-default]` |
| `snmp-server community Xk29vQ RO` | `snmp-server community [masked]` |
| `user x auth sha AAAA priv aes BBBB` | `user x auth sha [masked]` |
| `encrypted-password "$6$abcdefgh$ijklmnopqrstuvwxyz";` | `encrypted-password [masked];` |
| `radius server-key 7 0822455D0A16` | `radius server-key [masked]` |
| `community public {` | `community [masked-default] {` |
| `set admin password=changeme timeout 5` | `set admin password=[masked-default]` |
| `peer 192.0.2.9 hash $1$aaaa$bbbbbbbbbbbbbbbbbbbbbb mode x` | `peer 192.0.2.9 hash [masked] mode x` |
| `service password-encryption` | 不變 |
| `security passwords min-length 12` | 不變（`passwords` 不是 `password`） |
| `ip ssh key-exchange group14` | 不變（`key` 不在最後） |
| `interface HundredGigabitEthernet1/0/1` | 不變 |
| `logging host loghost01.corp.example.com` | 不變 |
| `snmp-server host 192.0.2.5 version 2c Xk29vQ` | **不變：這是漏掉的。** 平台加了開頭 `snmp-server host` 之後是 `snmp-server host [masked]` |

這張表的每一列，和下面幾個性質，都用參考實作跑過：

- **再遮一次不會變。** 遮過的文字再照同樣的規則處理一次，一個字都不變；`[masked-default]` 不會被洗成 `[masked]`。
- **規則變多，只會遮更多。** 所以平台加了字之後，可以直接拿存著的文字再遮一次，不用回頭找原文（原文也不在了）。
- **行數不變。**

**它的極限，寫在這裡讓使用者決定夠不夠**（EVAL-Q14）：

- 它認的是字，不是語法。密碼前面沒有任何認得的字、長得也不像雜湊的寫法會漏掉，表裡最後一列就是一個真的例子。這種要靠平台的 `secretLinePrefixes` 一條一條補。
- **第一次收真的設定之前，要在公司的環境裡拿每一種平台各幾份真的設定跑過，人看過輸出**，把漏的補進平台的定義。這件事自動化不了，列在〈Further Notes〉當成上線前要做的事。
- 密碼字之後整行都不留，所以同一行後面的東西檢查不到。例如 community 是唯讀還是可寫，寫在 community 後面，遮掉之後看不到。常見的備份工具也是這樣做的：寧可少看到，不要多留。
- 會遮過頭：`key chain` 這種把 `key` 當一般名詞用的行，後面會被換掉。不會漏東西，但那一行寫不出檢查。

### 平台

一種平台說三件事：設定怎麼分區塊、哪些字後面是密碼、來源怎麼稱呼它。

| 欄位 | 說明 |
|---|---|
| `code` | 檢查裡用它指名平台。建立之後不能改 |
| `name` | 畫面上的名稱 |
| `structure` | `indented`：一行屬於它上面最近的、縮排比它少的那一行。`braced`：兩個大括號之間的行屬於開括號的那一行，行尾的分號不算內容。`flat`：沒有區塊。建立之後不能改 |
| `commentPrefixes` | 註解用什麼開頭。這些行留著、遮過，但不檢查。沒給就是 `!` 和 `#`。建立之後不能改 |
| `sourceNames` | 來源怎麼稱呼這個平台，不分大小寫。一個名稱只能屬於一個平台 |
| `secretWords`、`secretLinePrefixes` | 這個平台自己的密碼字和開頭（上一節的第 3 和第 2 步）。**只能加，不能拿掉**（EVAL-Q20） |

- **內建三種**：`generic-indented`、`generic-braced`、`generic-flat`，各只有結構，沒有自己的密碼字。`isBuiltIn` 只是標示，可以像別的平台一樣改。它們讓這份規格的例子和測試有平台可以用；公司真的有哪些平台，由管理者在公司的環境裡定義，名稱不進這個 repo。
- **來源說的平台怎麼對到 SMC 的平台**：先當成 `code` 比，再比每個平台的 `sourceNames`，都不分大小寫。對不到就是 `platform-unknown`：設定照樣存（只做前四步的遮蔽，第 5 步要知道結構），不評。
- **`structure` 和 `commentPrefixes` 不能改**：改了等於已經存的每一份設定都要重新解讀，寫好的檢查也可能全部失效。要換就定義一個新的平台。契約的 `ConfigPlatformPatch` 沒有這兩欄，帶了是 400。
- **加了密碼字或開頭之後**，這個平台存著的每一份設定在背景重遮一次，然後重評。重遮只會讓記號變多；行數不變，所以結果上的行號還對得上。
- **新定義的平台，或 `sourceNames` 多了名稱**：原本 `platform-unknown`、而來源說的名稱現在對得到的設定，補做第 5 步、改成 `readable` 或 `unreadable`，然後評。
- **「只能加」防的是手滑，不是管理者。** 加錯了（例如把一個太常見的字當成密碼字，整個平台的檢查都看不到東西）的補救是：定義一個新的平台，把來源的名稱從舊的搬過去；之後收到的設定照新的遮，已經存的不會變回來。管理者因此也能讓之後收到的設定少遮一點。真正的防線是兩件事：每個平台都有的那幾個字和五個步驟寫在程式裡，誰都拿不掉；平台的每一次修改都留稽核紀錄，改前和改後。
- 這一份沒有刪除平台。

### 對到資產

寫進來源紀錄時，照下面的順序找這台設備是清冊裡的哪一台，用的是 `core` 公開的兩個函數（FEAT-0007）：

1. 有 `serialNumber`：用種類 `serial` 找。
2. `deviceName`：先當 `fqdn` 找，再當 `hostname` 找。
3. 有 `managementAddress`：用位址找，位址空間是這個來源的。

- 第一個「剛好找到一台」的步驟就是答案。那兩個函數在找不到和有兩台以上符合時都回空的，所以這裡分不出是哪一種；兩種都往下一步，三步都沒有結果就是對不到。
- 找到的那一台如果已經併入別台（`merged`），用它併進去的那一台。
- **對得到的**：來源紀錄記下 `asset_id`，區域是那台資產的區域。它就是那台設備的快照。
- **對不到的**：`asset_id` 是空的，區域是內建的「未分區」。不評，列在 `listUnmatchedConfigSnapshots`。
- **重對**：同一個來源下一次送來時每一筆都重對一次（清冊可能變了）。另外，`core` 發出「多了一台資產」的事件之後十分鐘內，對不到的那些重對一次；這段時間內再多的事件只排這一次。
- **一台資產有兩份以上的設定**（兩個來源都送，或手動上傳過一份）：取得時間（`collectedAt`）最晚、而且來源還在回報的那一份是「目前的」，評估只用它；一樣晚就取比較晚收到的。`listConfigSnapshots` 只列目前的那一份。
- 這一份不替對不到的設備建資產：清冊由資產的來源決定（FEAT-0007 的整併規則）。

### 檢查怎麼寫

控制項的 `checks` 是幾組檢查。每一組寫明給哪幾種平台（`platforms`，用平台的 `code`）和一到二十條**行的規則**（`rules`）。一種平台只能出現在一組裡。設備照它的平台用那一組：每一條有檢查到的規則都符合，就是合格；有一條不符合就是不合格。

它是資料，不是程式：沒有正規表示式、沒有迴圈、沒有可以執行的東西（`security/threat-model.md` 的 T-15）。比對一行花的時間只和那一行的長度成正比。

**設定先排成區塊。** 照平台的 `structure` 把遮過的文字排成一棵樹：一行底下是它那個區塊裡的行。註解和空行不算在內，但行號照原本的算。一個區塊的第一行，同時也是它上一層的一行。

**樣式**用空白分成一個一個字，和設定的一行從第一個字比到最後一個字。字和字中間隔幾個空白不管；分大小寫。一個字就是它自己；用角括號包起來的是一個型別的值，前面可以取名字（`<minutes:int>`），條件用名字指它。最多 200 個字元、24 個字。

| 型別 | 吃掉幾個字 | 什麼算 |
|---|---|---|
| `int` | 1 | 只有數字，最多十位 |
| `word` | 1 | 任何一個字 |
| `ip` | 1 | 一個 IPv4 或 IPv6 位址，不帶長度 |
| `cidr` | 1 | 位址、斜線、長度。讀成它所在的網段 |
| `netmask` | 2 | IPv4 位址和遮罩。遮罩的 1 要連續。讀成網段 |
| `wildcard` | 2 | IPv4 位址和反過來寫的遮罩。讀成網段 |
| `secret` | 1 | 遮過的記號，兩種都算 |
| `default-secret` | 1 | 只有 `[masked-default]` |
| `rest` | 剩下的全部，可以一個都沒有 | 只能放在最後 |

| 樣式 | 設定裡的行 | 對不對得上 |
|---|---|---|
| `exec-timeout <m:int> <rest>` | `exec-timeout 10 0` | 對得上，`m` 是 10 |
| `exec-timeout <m:int> <rest>` | `exec-timeout ten 0` | 對不上 |
| `ip http server` | `no ip http server` | 對不上：從第一個字比 |
| `ip http server` | `ip http server vrf x` | 對不上：要比到最後一個字 |
| `ip http server <rest>` | `ip http server vrf x`、`ip http server` | 都對得上 |
| `ip http server` | `Ip Http Server` | 對不上：分大小寫 |
| `permit <src:wildcard>` | `permit 192.0.2.0 0.0.0.255` | 對得上，`src` 是 `192.0.2.0/24` |
| `permit <src:wildcard>` | `permit 192.0.2.0 0.0.255.0` | 對不上：遮罩不連續 |
| `ip address <a:netmask>` | `ip address 192.0.2.1 255.255.255.0` | 對得上，`a` 是 `192.0.2.0/24`：位址所在的網段 |
| `ip address <a:cidr>` | `ip address 192.0.2.1/24` | 對得上，`a` 是 `192.0.2.0/24` |
| `ip address <a:ip>` | `ip address 192.0.2.1/24` | 對不上：`ip` 不帶長度 |
| `ntp server <s:ip>` | `ntp server 2001:db8::10` | 對得上 |

**一條行的規則**：

| 欄位 | 意思 |
|---|---|
| `within` | 到哪些區塊裡找：最多三個樣式，由外到內，各比一層區塊的第一行。符合的每一個區塊各自檢查一次。沒寫就是設定的最上層 |
| `having`、`lacking` | 再縮小：只看裡面有（或沒有）符合這些樣式的行的區塊。各最多五個 |
| `line` | 選出哪些行。只在那個區塊直接底下的行裡找，不往更裡面的區塊找 |
| `expect` | `present`：至少有一行被選到，而且符合條件。`absent`：一行都不能被選到。`each`：被選到的每一行都要符合條件，一行都沒選到也算符合 |
| `where` | 條件，最多五個，全部要成立。`absent` 的規則不能有 |
| `whenTrue`、`whenFalse` | 一個是非參數的名字：只有在它的值是真（或假）的區域才檢查這一條。兩個不能同時給 |
| `label` | 這一條在查什麼。顯示在證據旁邊 |

**條件**拿樣式裡取了名字的值，和控制項的一個參數（`parameter`）或一個寫死的值（`value`）比；兩個剛好給一個。

| 運算 | 拿什麼比 | 可以用在哪種型別的值上 |
|---|---|---|
| `gte`、`lte`、`eq`、`ne` | 一個整數 | `int`、`word` |
| `in`、`not-in` | 字的清單 | `word`、`int` |
| `within`：整個落在清單合起來的範圍裡 | 網段的清單 | `ip`、`cidr`、`netmask`、`wildcard`、`word` |
| `outside`：和清單的每一個網段都沒有共同的位址 | 網段的清單 | 同上 |
| `has-all`、`has-none`、`only`：清單的字全都在、全都不在、剩下的字全都在清單裡 | 字的清單 | `rest` |

三件事是為了不要「靜靜地合格」，這是合規檢查最不能有的錯：

- **值讀不成那種比較要的樣子，條件就不成立。** `word` 的值拿去比網段，它卻是一個名稱：不成立。
- **型別是選行用的，條件是要求用的。** 要求「每一個時間伺服器都在允許的網段裡」，樣式要寫 `ntp server <s:word> <rest>`、條件寫 `s within`：設備上寫的是名稱的那一行會被選到、條件不成立、算不合格。寫成 `<s:ip>` 的話，那一行根本沒被選到，剩下的都合格，結果是合格。下面的例子裡兩種都有。這和 OVAL 分開「選哪些東西」和「它們要符合什麼」是同一個想法。
- **`absent` 不能帶條件。** 「不能有超過門檻的」一律寫成 `each` 加正面的條件。不然讀不出值的那一行條件不成立，就不算「有」，又是靜靜地合格。

`within` 把清單當成一個位址的集合，相鄰或重疊的網段先併起來：清單是 `192.0.2.0/25` 和 `192.0.2.128/25` 時，`192.0.2.0/24` 算在裡面。原本寫的是「落在某一個網段裡」；FEAT-0040 的草稿替設備規則的檢查定了這個算法，這裡跟著改，兩種檢查的 `within` 才是同一個意思。只有一個值橫跨清單裡相鄰的兩個網段時才有差別。

**設備上沒有那種區塊**（`within` 一個都沒對到）：沒有東西可以檢查，這一條算符合；結果上會寫這一條看了 0 個地方。要求「一定要有那種區塊」，另外寫一條在上一層 `present` 的規則。

**例子。** 一台假的設備，下面是它存下來的樣子（左邊是行號；原本第 5、6、11、12 行有密碼和 community，第 11 行的是 `public`；最後是一段憑證）：

```text
  1  hostname sw-lab-01
  3  service password-encryption
  4  security passwords min-length 12
  5  enable secret [masked]
  6  username netops privilege 15 secret [masked]
  8  no ip http server
  9  ip ssh version 2
 11  snmp-server community [masked-default]
 12  snmp-server community [masked]
 14  ntp server 192.0.2.10
 15  ntp server time.example.com
 16  logging host 198.51.100.20
 18  interface Ethernet1/1
 19    description uplink
 20    switchport mode trunk
 21  interface Ethernet1/2
 22    description desk
 23    switchport mode access
 24    switchport port-security
 25  interface Ethernet1/3
 26    switchport mode access
 27  interface Vlan10
 28    ip address 192.0.2.1 255.255.255.0
 30  line vty 0 4
 31    exec-timeout 10 0
 32    transport input ssh
 33  line vty 5 15
 34    exec-timeout 30 0
 35    transport input ssh telnet
 37  crypto pki certificate chain lab
 38    [masked]
 39      [masked]
 40      [masked]
```

| 控制項要的 | 行的規則 | 這個區域的參數 | 結果 |
|---|---|---|---|
| 不開網頁管理 | `present` `no ip http server`；`absent` `ip http server <rest>` | | 合格 |
| 密碼長度的下限 | `present` `security passwords min-length <n:int>`，`n gte minLength` | `minLength` 12 | 合格 |
| | | `minLength` 14 | 不合格：第 4 行的值不對 |
| | | 沒有值 | 評估不了：缺參數 |
| 遠端登入只用允許的方式 | 在 `line vty <rest>` 裡：`present` `transport input <how:rest>`；`each` `transport input <how:rest>`，`how only allowedTransports` | `allowedTransports` 是 `ssh` | 不合格：第 33 行那個區塊的第 35 行 |
| | | `ssh`、`telnet` | 合格 |
| 閒置會登出 | 在 `line vty <rest>` 裡：`present` `exec-timeout <m:int> <rest>`，`m lte maxIdleMinutes`、`m gte 1` | `maxIdleMinutes` 30 | 合格 |
| | | 10 | 不合格：第 33 行那個區塊的第 34 行 |
| 時間伺服器都在允許的網段 | `present` `ntp server <rest>`；`each` `ntp server <s:word> <rest>`，`s within timeServers` | `192.0.2.0/24` | 不合格：第 15 行（是名稱，讀不成位址） |
| | | `203.0.113.0/24` | 不合格：第 14、15 行 |
| 同上，樣式寫成 `<s:ip>` | `each` `ntp server <s:ip> <rest>`，`s within timeServers` | `192.0.2.0/24` | **合格：第 15 行沒有被選到。這就是上面說的那個錯** |
| 不用眾所周知的 community | `absent` `snmp-server community <default-secret>` | | 不合格：第 11 行 |
| 存取埠要開埠安全 | 在 `interface <rest>` 裡、`having` `switchport mode access`：`present` `switchport port-security` | | 不合格：第 25 行那個區塊少了這一行 |
| 登入前顯示警語 | `whenTrue needsBanner`：`present` `banner login <rest>` | `needsBanner` 否 | 合格：這一條沒有檢查 |
| | | 是 | 不合格：少了這一行 |
| | | 沒有值 | 評估不了：缺參數 |
| 介面的位址不在訪客的網段 | 在 `interface <rest>` 裡：`each` `ip address <a:netmask>`，`a outside guestNetworks` | `203.0.113.0/24` | 合格 |
| | | `192.0.2.0/25` | 不合格：第 27 行那個區塊的第 28 行 |

契約裡的寫法（其中一條，給兩種平台各一組）：

```json
{
  "parameters": [
    { "name": "allowedTransports", "valueType": "string-list", "strictness": "subset",
      "defaultValue": { "stringListValue": ["ssh"] } },
    { "name": "maxIdleMinutes", "valueType": "integer", "strictness": "max",
      "defaultValue": { "integerValue": 30 } }
  ],
  "checks": [
    { "platforms": ["generic-indented"],
      "rules": [
        { "label": "每一組遠端登入的線路都寫了登入方式",
          "within": ["line vty <rest>"], "expect": "present", "line": "transport input <how:rest>" },
        { "label": "登入方式都在允許的清單裡",
          "within": ["line vty <rest>"], "expect": "each", "line": "transport input <how:rest>",
          "where": [{ "capture": "how", "operator": "only", "parameter": "allowedTransports" }] },
        { "label": "閒置時間有設，而且不超過上限",
          "within": ["line vty <rest>"], "expect": "present", "line": "exec-timeout <minutes:int> <rest>",
          "where": [{ "capture": "minutes", "operator": "lte", "parameter": "maxIdleMinutes" },
                    { "capture": "minutes", "operator": "gte", "value": { "integerValue": 1 } }] }
      ] },
    { "platforms": ["generic-braced"],
      "rules": [
        { "label": "沒有開 telnet", "within": ["system", "services"], "expect": "absent", "line": "telnet" },
        { "label": "閒置時間有設，而且不超過上限",
          "within": ["system", "login"], "expect": "present", "line": "idle-timeout <minutes:int>",
          "where": [{ "capture": "minutes", "operator": "lte", "parameter": "maxIdleMinutes" }] }
      ] }
  ],
  "mode": "observe",
  "observeUntil": "2027-01-15"
}
```

上面那台設備照預設值評，是不合格：第 2 條規則，第 33 行那個區塊的第 35 行。區域把 `maxIdleMinutes` 訂成 10 的話，第 3 條也不合格（第 34 行）。這段 JSON 補上名稱、類型、嚴重度這幾個必填的欄位之後，用契約的 `ControlDefinitionInput` 驗過；結果用參考實作跑過。

**檢查是控制項內容的一部分**：跟著 FEAT-0011 的變更一起起草、送出、核准，每一版都留著。它和內容的其他部分用同一套檢查，在起草、修改、送出、核准時各檢查一次（平台和參數都可能在中間變了）；不合規則就是 FEAT-0011 的 422 `control-change.content-invalid`，`errors` 多下面這幾種（`pointer` 前面都是 `/definition`）：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/checks/N/platforms/M` | `control.check-platform-unknown` | 沒有這個代碼的平台 |
| `/checks/N/platforms/M` | `control.check-platform-repeated` | 這個平台已經在前面的一組裡 |
| `/checks/N/rules/R/line`，或 `within/K`、`having/K`、`lacking/K` | `control.check-pattern-invalid` | 樣式超過 24 個字；角括號裡不是認得的型別；`<rest>` 不在最後 |
| 同上 | `control.check-capture-repeated` | 同一個樣式裡兩個值取了同一個名字 |
| `/checks/N/rules/R/where` | `control.check-where-not-allowed` | `absent` 的規則帶了條件 |
| `/checks/N/rules/R` | `control.check-switch-invalid` | `whenTrue` 和 `whenFalse` 同時給 |
| `…/where/W/capture` | `control.check-capture-unknown` | `line` 的樣式裡沒有這個名字 |
| `…/where/W/operator` | `control.check-operator-mismatch` | 這種運算不能用在這種型別的值上 |
| `…/where/W` | `control.check-operand-invalid` | 參數和寫死的值都給了，或都沒給 |
| `…/where/W/value` | `control.check-operand-invalid` | 寫死的值不是這種運算要的那一種；清單是空的；網段寫錯 |
| `…/where/W/parameter`、`…/whenTrue`、`…/whenFalse` | `control.check-parameter-unknown` | 這一版的內容沒有這個參數 |
| 同上 | `control.check-parameter-type-mismatch` | 參數的型別不是這種運算要的；`whenTrue`、`whenFalse` 指的不是是非的參數 |
| `/observeUntil` | `control.observe-until-required` | `mode` 是 `observe`，沒有給日期 |
| `/observeUntil` | `control.observe-until-invalid` | 日期不在明天到 90 天後之間；或 `mode` 是 `enforce` 卻給了日期 |

- 一組超過二十條、超過十組、樣式超過 200 個字元，由平台照契約回 400。
- 規則裡空的 `within`、`having`、`lacking`、`where` 等於沒寫：`absent` 的規則帶空的 `where` 不算錯。回應裡這四個清單一定在，原樣送回來要收得下（FEAT-0017 的草稿靠這一點把讀出來的規則庫匯回去）。
- 拿掉一個參數，而檢查還在用它：`control.check-parameter-unknown`。所以參數和用到它的檢查要在同一次變更裡一起改。
- 檢查用的網段參數照 FEAT-0011 的規則（沒有主機位元）；設定裡讀到的位址不要求，讀成它所在的網段。

**它寫不出來的**，要等有事實和條件的時候（EVAL-Q01 的另一半）：跨兩個區塊的關係（「這個介面套用的 ACL 裡要有某一條」）；行的先後順序；數有幾行；ACL 的一條規則「實際上允許了什麼」。它也看不到設定檔裡沒有的東西：設備的預設值不會寫出來，所以「沒有寫」和「是預設值」分不出來，檢查要照那個平台的預設來寫。 防火牆的每一條規則另外有一種檢查：FEAT-0040 的草稿對 FEAT-0019 收進來的設備規則的欄位寫條件。

### 只觀察

- 控制項的內容多兩欄：`mode`（`enforce` 正式、`observe` 只觀察，沒給就是正式）和 `observeUntil`（打算觀察到哪一天）。
- **只觀察的時候**：照常評估、照常有結果和證據，結果上標 `isObserved`；不合格**不登記發現**，所以不會有任務。FEAT-0015 算合規率時不算它。
- `observeUntil` 在 `mode` 是 `observe` 時必填，要在明天到 90 天後之間（照 UTC 的日期算）。起草、修改、送出、核准時各檢查一次：放太久才核准、日期已經過了的，核准時會被擋下。
- **到期不會自己轉成正式。** 過了那一天還在觀察，控制項上的 `isObservationOverdue` 是真的，規則庫有一個篩選列得出來。要不要轉、什麼時候轉，是人決定的事：那一刻會一次多出一批發現。
- **轉成正式是一次修改**，走 FEAT-0011 的變更和核准，產生新的版本。變更的 `impact` 多一個數 `observedFailCount`：這條控制項現在有幾台不合格。核准的人看的就是它。和 `impact` 的其他數一樣，只算核准的人看得到的區域，看不全時 `isPartial` 是真的。
- 核准之後，每一台設備下一次評估時才登記發現（〈什麼時候評〉）。
- 正式也可以改回只觀察（發現規則寫錯的時候）：每一台下一次評估時，它的那筆發現標成已解決。
- 要延長觀察，也是一次修改，日期一樣要在那一天起算的 90 天內。

### 評哪些

一台資產有「目前的」快照，就評。對它的每一條這樣的控制項各產生一個結果：

- 在那台資產的區域**生效**（FEAT-0011 的黃金規則：這個區域自己綁的，或從上層繼承的；退役的不算）；
- **適用它的類型**：控制項的 `assetTypes` 是空的，或包含這台資產的類型。資產沒有類型時，只有 `assetTypes` 是空的才算；
- **有檢查**：`checks` 至少有一組。一組都沒有的控制項不評，不產生結果。（FEAT-0040 的草稿：有 `ruleChecks` 的控制項照設備規則評，是另一種結果；兩種檢查都沒有的才不評。）

結果照這個順序決定，前面的成立就不看後面的：

| 狀況 | `outcome` | `errorReason` |
|---|---|---|
| 來源說的平台沒有人定義 | `error` | `platform-unknown` |
| 設定分不出區塊 | `error` | `config-unreadable` |
| 控制項有檢查，但沒有給這個平台的 | `error` | `check-missing` |
| 會檢查到的規則用到一個參數，它在這個區域沒有值 | `error` | `parameter-missing`，結果上列出是哪幾個 |
| 每一條有檢查到的規則都符合 | `pass` | |
| 有一條不符合 | `fail` | |

- 「評估不了」不算合格也不算不合格（EVAL-Q12）。前兩種是整台設備的事，那台設備的每一個結果都是同一個原因；照樣一條控制項一筆，這樣每條控制項「評了幾台、幾台評估不了」數得出來。
- `check-missing` 是「還沒替這個平台寫」，不是「不適用」（EVAL-Q18）：要讓一條控制項不適用於某一種設備，用 `assetTypes` 或不要綁在那個區域。
- 資產的狀態是 `active` 和 `missing` 的都評；`retired` 和 `merged` 的不評。
- 內建的「未分區」和別的區域一樣：資產在那裡，就照那裡生效的控制項評。

### 什麼時候評

| 什麼事 | 評哪些設備 |
|---|---|
| 一批設定寫進來（FEAT-0006 的第 5 步） | 這一批裡的每一台，**內容沒變的也評**：設定沒變，規則可能變了 |
| 資產的事件（〈跟著資產〉） | 那一台 |
| 平台多了密碼字或開頭；新定義了平台或多了 `sourceNames` | 這個平台的每一台，先重遮 |
| 對不到的設定後來對到了 | 那一台 |

- **這一份沒有的**：控制項或區域規則核准之後馬上重評受影響的設備、手動要求重評、每天全部跑一次。這三樣在 FEAT-0014。在那之前，一次核准要等每一台下一次有設定進來才反映到它的結果上；結果上寫著它是照第幾版評的，看得出來還沒跟上。
- **怎麼做**：上面每一件事只在快照那一列記下「要評」（和寫入在同一個交易）。背景工作取等最久的幾台，一台一個交易：重新確認資產和區域、算出要評哪些控制項、評、寫結果、登記和解決發現、把「要評」清掉。兩個工作不會拿到同一台；做到一半重啟，沒做完的還在等；同一台在等的時候又被要求一次，只評一次。 FEAT-0040 的草稿讓規則集那一列也有「要評」：一台設備的快照或規則集有一個在等就評，兩種檢查在同一個交易裡做。
- **背景工作用系統身分**，每個交易明確把全部區域放進範圍（AUTHZ-17）。
- **一次評估**（`compliance.evaluation_run`）：上面每一件事開一筆，記為什麼跑、要評幾台；每評完一台加到它的數字上；它的最後一台評完就結束，寫一筆稽核紀錄。這一份沒有讀它的操作，清單在 FEAT-0014。
- **跑在哪裡**：`compliance` 裡一個可以用設定開關的背景工作，在 all-in-one 和 console-api 開著。架構上它屬於 analysis-worker；那個部署單位做出來之後由它接手，程式不用改。和 FEAT-0006 處理批次的工作同一種做法。

### 結果和證據

- 一台設備對一條控制項只有一筆結果，留最新的。
- 每一筆寫明：哪一台、它的區域、哪條控制項的第幾版、嚴重度和類型（照那一版）、合格或不合格或評估不了和原因、當時是不是只觀察、這個結果從什麼時候開始是這樣（`outcomeChangedAt`）、用的是哪一份快照和它是什麼時候取的、設備最後一次評估是什麼時候。
- **用的參數**：這一組檢查用到的每一個參數，值是多少、是誰訂的（控制項的預設、哪一個區域、還是好幾層合起來的），照 FEAT-0011 黃金規則的算法。
- **每一條規則看了什麼**：有沒有檢查（`whenTrue`、`whenFalse` 讓它跳過的話沒有）、看了幾個區塊、選到幾行、符不符合。「看了 0 個區塊」就是設備上沒有那種區塊。
- **證據**：每一個不符合的地方一筆。是哪一條規則、在哪個區塊（第一行的行號和文字；最上層的沒有）、哪一種：
  - `missing` 應該有的那一行沒有（沒有行可以列）；
  - `wrong-value` 有那樣的行，但不符合條件；
  - `unexpected` 不該有的行出現了。

  後兩種列出那幾行的行號和文字，最多五行，另外寫一共幾行。再加一句「要的是什麼」：樣式和條件，條件裡的參數換成這個區域實際的值。
- 一個結果最多存二十個地方的證據，另外寫一共幾個。一行最多顯示 300 個字元。
- 證據裡的文字是遮過的。它仍然是設定內容：不進 log、不進稽核紀錄的內容、不進事件、不進瀏覽器的儲存（`AGENTS.md` 底線 6）。
- **結果只在內容變了才改寫**（結果、原因、證據、版本、參數、是不是只觀察、區域）。什麼都沒變的重評只更新快照上的時間。
- **不再適用的結果刪掉**：控制項退役了、不在這個區域生效了、資產的類型變了、資產退場了。下一次評那一台的時候刪，它的發現同時解決。
- 評估不了的結果沒有證據。

### 發現

不合格的結果照 FEAT-0005 的入口登記成發現，和寫結果在同一個交易。

| 欄位 | 值 |
|---|---|
| 種類 | `compliance` |
| 鍵 | 控制項的識別碼、冒號、資產的識別碼 |
| 標題 | 控制項的名稱 |
| 區域、資產 | 那台資產和它的區域 |
| 依據 | 種類 `control`，那條控制項 |
| 資料來源 | 快照的資料來源 |
| 來源給的嚴重度 | 控制項寫的嚴重度。分數由 `scoring` 算（`AGENTS.md` 底線 5） |
| 資料的時間 | 那一份設定取得的時間（`collectedAt`）。FEAT-0016 的草稿加的：任務用它判斷回報做完之後還看不看得到（MODEL-Q15） |

| 這一次評出來 | 做什麼 |
|---|---|
| 不合格，控制項是正式的 | 登記。已經有就是同一筆；解決過的會重新打開（FEAT-0005） |
| 不合格，控制項只觀察 | 解決這個鍵。原本沒有就什麼都不發生 |
| 合格 | 解決這個鍵 |
| 評估不了 | 不動。原本開著的留著：看不到不等於修好了 |
| 結果被刪掉（不再適用） | 解決這個鍵 |

- 還不合格的，每一次評估都再登記一次；要不要真的寫，由 FEAT-0005 的入口決定（內容沒變、不到一小時就不寫）。
- 結果上的 `findingId` 是開著的那筆發現；解決之後就沒有。
- 登記和解決不各寫一筆稽核紀錄；一次評估那一筆寫登記了幾筆、解決了幾筆（AUDIT-Q14）。
- 發現之後怎麼變成任務在 FEAT-0016（草稿）；怎麼申請例外不在這一份。`compliance` 另外替控制項實作 `core` 公開的一個介面，回它的編號、名稱、說明和怎麼修，給任務顯示（FEAT-0016〈依據的說明〉）。

### 跟著資產

FEAT-0007 把「發現怎麼跟著資產換區域、換識別碼」留給第一個產生發現的規格。這一份的做法是訂閱 `core` 的五個資產事件，每一個都只做一件事：讓那一台重評。重評的時候會重新讀資產現在的區域、類型和狀態，所以事件重複收到、順序顛倒都沒有關係。

| 事件 | 重評之前先做 | 重評的結果 |
|---|---|---|
| `smc.core.asset-created` | 十分鐘內把對不到的設定重對一次 | 新對到的那幾台第一次有結果 |
| `smc.core.asset-changed` | | 類型變了的話，適用的控制項跟著變 |
| `smc.core.asset-zone-changed` | 這台資產的來源紀錄和結果上的區域換成新的 | 照新區域的黃金規則和參數評。還不合格的發現再登記時帶的是新區域，FEAT-0005 會更新它 |
| `smc.core.asset-lifecycle-changed` | | 變成 `retired`：結果刪掉、發現解決。回到 `active`：照常評 |
| `smc.core.asset-merged` | 這台的來源紀錄改記到它併進去的那一台 | 舊的那一台：結果刪掉、發現解決（鍵裡有資產的識別碼）。併進去的那一台：用「目前的」那一份重評 |

- 換區域這一步是在背景做的，中間有一小段時間結果還掛在舊的區域。事件是和資產的變更同一個交易發的（FEAT-0005 的 outbox），所以不會漏；延遲是輪詢的間隔。
- 區域樹本身的變動（區域搬到別的上層、區域的範圍指派變了）不發資產事件。前者讓黃金規則變了，屬於「規則改了就重評」，在 FEAT-0014。

### 試一條檢查

`tryControlCheck` 給訂規則的人在送出之前用：給一組行的規則、要用的參數值、一份快照，回的是「照這樣評，這一台會得到什麼」：結果、每一條規則看了什麼、證據。格式和真的結果一樣。

- 不存任何東西，不登記發現，不影響真的結果。
- 快照要在呼叫者的資料範圍內，不在回 404 `config-snapshot.not-found`。
- 參數的值由呼叫者給（畫面先帶入那個區域現在生效的值，可以改）。參數的型別就是給的值的型別。規則用到、卻沒給值的參數，結果是 `error`、`parameter-missing`。
- 規則不合規則回 422 `control-check-trial.content-invalid`，`errors` 用上面那張表的代碼，`pointer` 從 `/rules` 開始。
- 快照的平台沒有定義、或分不出區塊，結果是對應的 `error`。試的時候不看規則是給哪個平台的：呼叫者選了這一份快照，就是要拿它試。
- 它回的證據是設定內容，所以留讀取紀錄。
- 和真的評估是同一段程式（EVAL-Q13 的建議）。

### 資料

都在 `compliance` schema。

- **`compliance.config_platform`**：`code`（唯一）、`name`、`structure`、`comment_prefixes`、`secret_words`、`secret_line_prefixes`（三個清單存 `jsonb`）、`masking_revision`（密碼字或開頭每多一次就加一）、`is_built_in`，和 DC-32 的共同欄位。不受區域管轄。
- **`compliance.config_platform_source_name`**：`platform_id`、`name`，和正規化之後的名稱（DC-40，全表唯一）。「一個名稱只屬於一個平台」由它的唯一鍵擋。
- **`compliance.config_source_record`**：設定快照的來源紀錄，一個資料來源的一台設備一列，只留最新的（DC-112）。
  - DC-113 的九個來源欄位。`raw` 是遮過的那一筆（〈慣例沒寫到〉第 1 點），整份文字只存在這裡，不另外開欄位再存一次；`text_field` 記它在 `raw` 的哪一欄。`source_updated_at` 就是 `collectedAt`。
  - 對應後的欄位：`device_name`、`serial_number`、`management_address`（`inet`）、`source_platform`（來源怎麼叫它）、`platform_id`（對到的平台，可以是空的）、`read_status`、`line_count`、`masked_revision`（遮的時候平台是第幾版；0 是只做了每個平台都有的那幾步）。
  - 對到的資產：`asset_id`（可以是空的）、`zone_id`（那台資產的區域；對不到時是未分區）、`is_current`（這台資產目前用的是不是這一列）。一台資產只有一列是目前的，用只管這種列的唯一索引擋。
  - 評估用的：`pending_since`（什麼時候被要求評；空的就是沒有在等）、`pending_run_id`、`evaluated_at`、`pass_count`、`fail_count`、`error_count`。
  - **它受區域管轄，加標準的 row policy。** FEAT-0007 的來源紀錄沒有加（它們是「還沒歸區的原料」）；這一張加，是因為它存著整份設定，而且對不到的列有地方放（未分區）。寫進去的是背景工作，交易裡帶著全部區域。
- **`compliance.evaluation_result`**：`asset_id`、`control_id`、`zone_id`、`resource_kind`（這一份都是 `device`）、`resource_key`（這一份都是空字串）、`control_code`、`control_version`、`severity_rank`、`rule_type`、`platform_code`、`outcome`、`error_reason`、`is_observed`、`parameters`、`missing_parameters`、`rules`、`evidence`（這四個是 `jsonb`）、`evidence_count`、`snapshot_id`（那一列來源紀錄）、`outcome_changed_at`、`finding_id`，和 DC-32 的共同欄位。同一台資產、同一條控制項、同一個資源只有一筆。標準的 row policy。
  - 它帶著清單要篩、要排的欄位（編號、嚴重度、類型，照評估時的那一版），清單只讀這一張表。
  - 沒有「評估的時間」：那在來源紀錄上（〈和元件頁不一樣的地方〉第 4 點）。
  - FEAT-0040 的草稿加了 `check_kind`、`rule_set_id`、`invalid_parameters`、`finding_count`、`excepted_finding_count`，和底下一張 `compliance.evaluation_result_rule`（照設備規則評的結果，一條不符合的規則一列、一筆發現）。回應跟著多 `checkKind`、`ruleSetId`、`findingCount`、`exceptedFindingCount`。
- **`compliance.evaluation_run`**：`trigger`（`snapshot`、`asset`、`platform`）、`scope`（哪一個批次、哪一台資產、哪一個平台）、`started_at`、`finished_at`、要評幾台、評了幾台、合格、不合格、評估不了各幾個、登記和解決了幾筆發現、重遮之後文字變了的有幾份。它記的是一次執行，不帶共同欄位（DC-111）。
- **`compliance.control`**（FEAT-0011 的表）多三欄給規則庫的篩選用：`mode`、`observe_until`、`check_platforms`。檢查的內容本身在那一版的 `definition` 裡。
- 元件頁的 `compliance.config_fact` 這一份沒有。
- 這一份沒有 `pub_` 的 view：別的模組要的是發現，從 `core.pub_finding` 讀。

**結果的清單怎麼查**（量過，`docs/measurements/2026-11-23-postgres18/README.md`〈評估結果：一張大表，照和區域無關的欄位排序〉）。120 萬筆結果（20,000 台、60 條控制項、400 個區域）時：

- row policy 把區域當成一個值交給資料庫的規劃器，它看不出這個人有 1 個區域還是 400 個。順著排序的索引往下讀、讓 policy 濾掉範圍外的，範圍在 20 個區域以上時第一頁 0.4 到 0.6 毫秒；範圍只有 1 個區域時要 6 到 61 毫秒，因為要跳過三百多倍的列。
- 所以清單有兩種查法，照**這個請求實際要看幾個區域**選（資料範圍和請求帶的區域條件取交集之後）：
  - 20 個以內：一個區域一個區域各取最前面的一頁，合起來再取一頁。1 個區域 0.4 毫秒，20 個 1.3 毫秒。
  - 超過 20 個：順著排序的索引走，並且在那一筆交易裡關掉 bitmap scan（`SET LOCAL enable_bitmapscan = off`）。不關的話，有全部區域的人看一條控制項的不合格要 48 毫秒，關了 0.5 毫秒。
  - 只看一條控制項或一台設備的清單，不管範圍多大都用第二種。
- 索引九個，照 `d11-setup.sql`：主鍵；（資產、控制項、資源）的唯一鍵；全表照嚴重度排的三個（全部、只有不合格、只有評估不了）；以區域開頭照嚴重度排的兩個（全部、不是合格的）；（控制項、結果、識別碼）；（結果變的時間、識別碼）。換索引會換計畫，量的時候看到過兩次；之後要加或拿掉，四種範圍都要重量。
- 總筆數照 API-35 數到 10,001 為止：1 到 2 毫秒。
- 一台設備重評、什麼都沒變：1.3 毫秒，只寫來源紀錄那一列。有幾筆結果變了：2.6 毫秒。換區域（1 列加 60 筆結果）：4.3 毫秒。
- 這些都只到 SQL 這一層，沒有經過 JPA；票 04 要在後端再量一次。

設定快照那一張小得多（一台設備一兩列），清單照取得的時間排，不用兩種查法。

### 規則和錯誤碼

平台已經回的（401、403、400、412、428）不在這裡。檢查和只觀察的代碼在〈檢查怎麼寫〉那張表，它們是 FEAT-0011 的 `control-change.content-invalid` 裡的 `errors`。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 平台不存在 | 404 | `config-platform.not-found` |
| 快照不存在、不在資料範圍內、不是那台資產目前的那一份，或還沒對到資產 | 404 | `config-snapshot.not-found` |
| 結果不存在，或不在資料範圍內 | 404 | `evaluation-result.not-found` |
| 平台的代碼已經有人用 | 409 | `config-platform.code-taken` |
| `sourceNames` 裡的名稱已經屬於別的平台，或和別的平台的代碼一樣 | 422 | `config-platform.source-name-taken` |
| 修改平台時，原本有的密碼字或開頭不在送來的清單裡 | 422 | `config-platform.secret-rule-removed` |
| 試的規則不合規則 | 422 | `control-check-trial.content-invalid`，`errors` 用〈檢查怎麼寫〉的代碼 |

- 兩個 422 的平台代碼帶 `errors`，`pointer` 指到是清單裡的第幾個（`/sourceNames/N`、`/secretWords`）。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。
- 匯入時一筆被拒絕的原因是 FEAT-0006 的四個代碼，在〈設定怎麼進來〉。

### 稽核和讀取紀錄

寫法照 FEAT-0003。

- **稽核紀錄**：
  - 定義和修改平台各一筆（種類 `config-platform`），修改記改前和改後。密碼字和開頭本身不是祕密，可以記。
  - 每一次評估一筆（種類 `evaluation-run`）：為什麼跑、評了幾台、三種結果各幾個、登記和解決了幾筆發現、重遮之後文字變了的有幾份。
  - 檢查和只觀察的修改是控制項變更的一部分，照 FEAT-0011 記。上傳和放行照 FEAT-0006 記。
  - 被拒絕的不記。
- **讀取紀錄**（契約的 `x-smc-read-audit`）：

| 操作 | 記在哪一種東西上 | 記哪些 |
|---|---|---|
| `listConfigSnapshots` | `config-snapshot` | 這一頁每一筆的識別碼和區域 |
| `getConfigSnapshotText` | `config-snapshot` | 那一份的識別碼和區域。每取一段記一次 |
| `listUnmatchedConfigSnapshots` | `config-snapshot` | 這一頁每一筆的識別碼和區域（未分區） |
| `listEvaluationResults` | `evaluation-result` | 這一頁每一筆的識別碼和區域 |
| `getEvaluationResult` | `evaluation-result` | 那一筆的識別碼和區域 |
| `tryControlCheck` | `config-snapshot` | 那一份快照的識別碼和區域 |

- 稽核紀錄、讀取紀錄、log、事件的內容裡都沒有設定的文字和證據（LOG-03）。匯入時「被拒絕的原因」只寫哪個欄位、哪裡不對，不引用內容。
- 平台的清單和內容不留讀取紀錄：它不是敏感資料。

### 畫面

都在 Console。元件照 `design/components/`，清單照 `design/patterns.md`。側邊欄的「合規」底下，在規則庫和框架後面多「評估結果」和「設定快照」；「平台」在「設定」底下。

`SPEC-GAP(FEAT-0013)`：**這幾個畫面都沒有設計稿。** prototype 的 `RuleEditor.dc.html` 只畫了「必須包含」和「不得包含」兩欄文字；結果、證據、快照和平台都沒有畫過。先照下面的文字和設計系統做，截圖給使用者看過再定。

| 畫面 | 誰 | 內容和操作 | 讀取的 API |
|---|---|---|---|
| 評估結果（`/evaluation-results`） | 有 `compliance:read` 的人 | 清單：嚴重度、控制項、設備、區域、結果、從什麼時候開始、最後一次評估。預設只列不合格的。篩選：結果、評估不了的原因、控制項、類型、嚴重度、只觀察、區域（API-39 的三個）。點一列開面板 | `listEvaluationResults` |
| 結果的面板（Drawer） | 同上 | 結果和從什麼時候開始；控制項和第幾版（點得進去）；設備和區域；用的參數和是誰訂的；每一條規則看了幾個區塊、幾行、符不符合；證據；開著的發現（點得進去）；用的是什麼時候取的設定 | `getEvaluationResult` |
| 資產明細的「合規」分頁（FEAT-0007 的那一頁多一個分頁） | 同上 | 這台設備的設定：平台、取得的時間、幾行、讀不讀得懂、來源還有沒有在回報。它每一條規則的結果。有 `compliance:admin` 的人多一個「看整份設定」 | `listConfigSnapshots`、`listEvaluationResults` |
| 控制項頁的「檢查」和「結果」分頁（FEAT-0011 的那一頁） | 同上 | 檢查：每一種平台的每一條規則，唯讀。結果：這條控制項在每一台設備的結果，三種各幾個 | `getControl`、`listEvaluationResults` |
| 變更的編輯畫面多「檢查」和「模式」兩段（FEAT-0011 票 03 的畫面） | 有 `compliance:write` 的人 | 見下面 | `listConfigPlatforms`、`listConfigSnapshots`、`tryControlCheck` |
| 設定快照（`/config-snapshots`） | 有 `compliance:read` 的人；兩個分頁要 `compliance:admin` | 清單：設備、區域、平台、取得的時間、讀不讀得懂、三種結果各幾個。管理者多「對不到資產的」分頁，和每一列的「看整份設定」 | `listConfigSnapshots`、`listUnmatchedConfigSnapshots`、`getConfigSnapshotText` |
| 平台（`/settings/config-platforms`） | 有 `compliance:read` 的人；改要 `compliance:admin` | 清單和內容。新增；修改名稱、來源的名稱、加密碼字和開頭 | `listConfigPlatforms`、`getConfigPlatform` |

- **證據怎麼顯示**：等寬的字。一個地方一組：這一條規則的 `label`、要的是什麼、區塊的第一行，底下是有問題的那幾行，每一行前面是行號。`missing` 沒有行，寫「這個區塊裡沒有這樣的一行」。超過五行、超過二十個地方時寫明一共幾個。`[masked]` 和 `[masked-default]` 照樣顯示，旁邊有說明這是什麼。
- **評估不了**的原因用人看得懂的話，並且說接下來誰要做什麼：`platform-unknown`「來源說這台是『某某』，還沒有人定義這個平台」；`config-unreadable`「這份設定的括號對不起來」；`check-missing`「這條控制項還沒有替這個平台寫檢查」；`parameter-missing`「這個區域沒有訂『某某』的值，控制項也沒有預設值」。
- **只觀察**的結果在清單和面板上都有標示。規則庫（FEAT-0011 的畫面）多一欄模式、一個「觀察逾期」的篩選和標示；沒有檢查的控制項標「還沒有檢查，不會評」。
- **檢查的編輯**：一種平台一個分頁（可以把幾種平台放在同一組）。一條規則是一張卡片：要找的區塊（由外到內，各一個樣式）、區塊還要有或沒有什麼、「必須有、不得有、每一行都要」三選一、行的樣式、條件。樣式裡取了名字的值會出現在條件的選單裡；選了值之後，運算的選單只列這種型別能用的；參數的選單只列型別對的。這三個只是方便，對不對以後端回的 `errors` 為準，照 `pointer` 標回哪一張卡片的哪一欄。
- **試一下**：在編輯畫面旁邊。選一份快照（可以用平台篩），參數先帶入那個區域現在生效的值，可以改；按了之後顯示的格式和結果的面板一樣。試的結果不存、也不放進瀏覽器的儲存，離開畫面就沒有了。
- **模式**：選「只觀察」時要填觀察到哪一天。把只觀察的控制項改成正式時，送出前和核准的畫面都顯示「現在有 N 台不合格，核准之後它們下一次評估時各登記一筆發現」。
- **看整份設定**：一個全頁的唯讀畫面，等寬、有行號，一次取一段、往下捲再取；可以跳到某一行（從證據點過來時跳到那一行）。不提供下載和複製整份的按鈕。頁首提醒這份內容每一次讀取都有紀錄。
- **平台**：修改時密碼字和開頭只能新增，原本的不能刪（畫面上沒有刪的按鈕）。存檔前說明：存了之後，這個平台已經存的每一份設定會照新的字重遮一次，遮掉的拿不回來。
- 寫入的按鈕只有有那個權限的人看得到（AUTHZ-04，只是方便）。
- 設定的文字、證據、試的結果都不寫進瀏覽器的儲存（`AGENTS.md` 底線 6）。
- 評估結果和設定快照這兩頁跟著頂部列的環境範圍。

### 平台要先做的事

1. **匯入的那條路多一步「收到時的處理」。** 在 `core` 模組，不是 harness；放在這一份的票 01 做，測試用一個只存在測試裡的連接器。FEAT-0006 的規格跟著加了一句。
2. **上傳的暫存檔。** 帶檔案的請求如果被伺服器先寫到磁碟的暫存目錄，沒遮過的設定就在磁碟上待過。要確認現在的平台程式是怎麼做的：請求結束（不管成功或失敗）暫存檔就刪掉，而且暫存目錄不在會被備份的地方。這在 `libs/smc-runtime`，是 harness，要人處理；票 02 加一個從真的伺服器打進去的測試來驗。
3. **一個錯誤回應帶好幾個錯**（`errors`）。FEAT-0011〈平台要先做的事〉第 1 項。
4. **背景工作的開關和間隔**是設定值，和 FEAT-0006 處理批次的那一個同一種做法。

用到的其他平台功能都在別份規格：資料範圍和 row policy（FEAT-0002）、稽核和讀取紀錄（FEAT-0003）、事件的訂閱（FEAT-0005）、匯入的批次（FEAT-0006）、找資產的函數和資產的事件（FEAT-0007、FEAT-0008）、黃金規則和變更（FEAT-0011）。

## Testing Decisions

- **好的測試只看外面看得到的行為**。AC 的測試從 HTTP 打進去：上傳一個 CSV、放行、等背景工作做完、讀結果。背景工作在測試裡要能「跑到沒有東西在等」才斷言，不靠等幾秒。
- **遮蔽、分區塊、樣式、條件、規則是不碰資料庫的計算**，在模組裡寫單元測試（後端 `AGENTS.md` 允許）。這份規格的每一張表一列一個案例：遮蔽的十五列、樣式的十二列、例子的十八列、存的時候擋下的每一種。
- **遮蔽的三個性質另外用隨機的輸入測**（固定的種子，一千行）：再遮一次不變；多加一個字只會讓記號變多；行數不變。
- **不留痕跡**：一個測試上傳帶著幾個獨一無二的假密碼的檔案，放行、評估之後，在 `core` 和 `compliance` 的每一張表、每一個 API 的回應、稽核紀錄、讀取紀錄和 log 裡都找不到那幾個字。被拒絕的那一筆也一樣。
- **每個操作至少三個測試**（AUTHZ-50）：401、403、資料範圍外。受區域管轄的兩張表另外有資料庫層的測試：沒有範圍讀到 0 筆、寫不進範圍外的區域。
- **被拒絕的操作不留副作用**（AUTHZ-52）。
- **花的時間有上限**：40 萬個字的一行、5 萬行的一份設定，二十條規則各在 5 秒內評完（參考實作是 0.03 秒和 0.6 秒）。這是防止有人把比對寫成會倒退重試的做法，不是效能的門檻。
- **試和真的評估同一段程式**：同一份快照、同一組規則和參數，`tryControlCheck` 回的和之後真的結果一樣。
- **前端**用契約產生的 msw mock。檢查的編輯（樣式裡有哪些名字、哪種型別能用哪些運算）有單元測試；錯誤照 `pointer` 標回欄位有測試。
- **量一次，不當成門檻**：票 04 附上經過 JPA 的清單（兩種查法、四種範圍）和重評一台各多久。

## Out of Scope

- **規則或參數改了就重評、手動重評、每天全部跑一次、每一次評估的清單、設定太舊**（EVAL-C06、C09、C10、C13）。FEAT-0014。
- **試算**（EVAL-C07、CONTROL-C05）：這樣改會讓幾台變成不合格。FEAT-0014。這一份只有拿一台試。
- **合規率和合規總覽**（CONTROL-C14）；規則庫上「各區域檢查了幾個、幾個不合格」；總覽上的小工具。FEAT-0015。
- **用檔案匯入一批規則**（CONTROL-C07）。FEAT-0017。
- **和廠牌無關的事實、對 ACL 和防火牆規則寫條件**（EVAL-C11 的另一半、EVAL-C14）。等 EVAL-Q02 定了，MVP-5。
- **正規表示式、把檢查寫成程式**。不做（T-15）。
- **收集器、直接登入設備**（EVAL-Q04、EVAL-C15）。資料來源的第二份、P2-1。
- **過去的設定和過去的結果**（GRC-06、GRC-07）。只留最新的。
- **評估不了的自動開任務**（EVAL-Q12 的後一半）。
- **任務和例外**。它們接的是發現：任務的第二份（FEAT-0016）和例外的規格。
- **刪除平台、拿掉密碼字**。
- **替對不到的設備建資產**。
- **下載或匯出設定**。

## Further Notes

- **參考實作。** 遮蔽、分區塊、樣式和例子的每一張表，是用一份大約四百行的參考實作跑出來的。它不在 repo 裡：它不是要交付的程式，後端照這份規格重寫，表就是測試的案例。它量到的時間（5 萬行的設定：遮 0.12 秒、分區塊 0.03 秒、二十條規則 0.46 秒）只說明做法是線性的。
- **上線前要做的三件事，都在公司的環境裡，不經過這個 repo**：
  1. 定義公司有的每一種平台（結構、註解、來源怎麼叫它）。
  2. 每一種平台拿幾份真的設定跑遮蔽，人看過輸出，把漏的補成那個平台的密碼字和開頭。沒有做完這一步，不收那個平台真的設定。
  3. 公司的規則照這一份的寫法輸入（CONTROL-Q09 的建議）。
- **這一份替別的規格補的**：FEAT-0007 留下的「發現怎麼跟著資產」定在〈跟著資產〉；FEAT-0006 的連接器介面多一步，那份規格加了一句指到這裡。
- **FEAT-0015 改到這一份的三個地方**：`listEvaluationResults` 的條件在契約裡搬到共用的參數（意思沒有變），多一個 `frameworkId`；結果表多一張由觸發器維護的彙總表，和第十個索引（只放評估不了的結果）；控制項頁「結果」分頁的「三種各幾個」改用那一份的數字。這一份的驗收條件不變。
- **回頭要量的**：發現、任務、資產的清單在只有一兩個區域的人身上各要多久。這三份規格是在量到〈資料〉寫的那件事之前寫的。
- **元件頁**：`domains/compliance/evaluation.md` 的「規格」那一格指到這一份，新提的七題（EVAL-Q14 到 Q20）加在後面；`domains/compliance/controls.md` 多一題 CONTROL-Q25。
- **定案時加進 `GLOSSARY.md` 的詞**：平台（config platform）、區塊（block）、樣式（pattern）、行的規則（line rule）、遮蔽（masking）、只觀察（observe）。元件頁〈用詞〉已經有評估、設定快照、結果、證據、評估不了。
- **票**在 `issues/`，六張，都是 `draft`：01 平台、遮蔽和分區塊，02 設定快照，03 檢查和只觀察，04 評估、結果和發現（後端）；05 檢查的編輯和試一下，06 結果、快照和平台的畫面（前端）。
