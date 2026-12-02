# FEAT-0039 依資產的關鍵度看弱點的發現

**草稿，還不能實作（2026-12-01）。** 這份規格補上元件頁 `domains/vuln/findings.md` 的 FINDING-C05 剩下的一項：發現的清單依資產的關鍵度篩選和排序。元件頁的題目還沒有人決定；這裡先照建議寫，下面〈先假設的答案〉列出假設了什麼。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

FINDING-C05 要清單能依五樣東西篩：區域和嚴重度在 FEAT-0027，有沒有人在利用在 FEAT-0028，有沒有修補在 FEAT-0035。資產的關鍵度是最後一樣；FEAT-0033 的草稿寫了「關鍵度是資產的屬性，要另外量」。量了：`docs/measurements/2026-11-23-postgres18/README.md`〈依資產的關鍵度看弱點的發現〉。

| | 內容 |
|---|---|
| 篩 | 發現的清單和筆數多兩個條件：資產是哪幾級（`assetCriticality`）、資產有沒有分級（`hasAssetCriticality`） |
| 排 | 多一種排序：關鍵的資產上的發現在最前面，同一級裡照嚴重度 |
| 看 | 清單和明細的每一筆寫出資產的關鍵度 |
| 怎麼做到 | 每一筆發現帶一份資產的關鍵度，資產換級時跟著改 |

這一份疊在 smc-docs #86 上面。契約沒有新的操作（還是 290 個）：兩個參數、一個排序的值、一個欄位。模組是 `vuln`，MVP-7。它要 FEAT-0026（資產有關鍵度）和 FEAT-0027（發現的清單）。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| FINDING-Q31 資產的關鍵度從哪裡讀（新題目） | 選項 1：在每一筆發現上存一份，資產換級時跟著改 | 選 2（讀的時候接資產）時不用存、不用訂閱者，但總筆數要零點幾秒到幾秒、沒有「先照關鍵度排」，查法要看範圍裡符合的資產有幾台來選（量測的 A）。選 3（清單上不做，從資產的風險排行點進去）時這一份不用做 |
| ASSET-Q09 關鍵度分幾級 | 不變：四級，沒有分級的自成一類 | 沒有「未分級」時 `hasAssetCriticality` 拿掉 |
| FINDING-Q23 筆數哪些組合要快 | 不變：存的筆數不加關鍵度這個維度；帶關鍵度的筆數從索引數 | 要「依關鍵度分開數」時加這個維度（〈Out of Scope〉） |

### 和元件頁不一樣的地方

1. **多一種排序。** 元件頁寫「篩選和排序」，沒有說照什麼排。這一份加「關鍵的資產在前」：存了那一份之後它就是索引的順序，不多花東西；處理的人最常問的就是「關鍵資產上最嚴重的是哪幾筆」。
2. **回應裡的關鍵度是發現帶著的那一份**，不是當下去問資產的。篩的和顯示的是同一個值，清單自己前後一致；它比資產晚幾秒。

## Problem Statement

- 一個範圍裡有幾十萬筆弱點的發現。處理的人要先看「重要的機器上的」：網域控制站上的高，比測試機上的重大急。
- 現在只能照嚴重度看，或一台一台從資產的風險排行點進去。要回答「關鍵資產上還有幾筆重大的」，得自己拿兩張清單對。
- 資產的關鍵度在資產清冊（`core`），發現在 `vuln`。讀的時候才把兩邊接起來，量到在大範圍數一次要幾秒。

## Solution

- **每一筆發現帶著它那台資產的關鍵度。** 發現建立的時候寫上；資產的關鍵度變了，`vuln` 收到事件之後把那台資產的發現改過來；每天對一遍當保險。
- **清單和筆數依它篩**：哪幾級（可以好幾級），或有沒有分級。和別的條件是「而且」。
- **清單可以先照它排**：關鍵、高、中、低、沒有分級的；同一級裡照原本的順序（嚴重度，再照第一次看到）。
- **每一筆寫出資產的關鍵度**，處理的人不用點進資產才知道。
- 這份資料只在 `vuln` 裡：不進 `core` 的發現，沒有新的事件，分數和任務不受影響。

## User Stories

括號裡是元件頁上的編號。

1. 身為資安人員，我想要只看關鍵和高的資產上的發現，這樣先處理重要的機器。（FINDING-C05）
2. 身為資安人員，我想要同時用嚴重度和資產的關鍵度篩，這樣找得到「關鍵資產上的重大弱點」。（FINDING-C05）
3. 身為資安人員，我想要清單先照資產的關鍵度排，這樣不用篩就先看到重要機器上最嚴重的。（FINDING-C05）
4. 身為資安人員，我想要在清單的每一筆看到資產的關鍵度。（FINDING-C05）
5. 身為資安人員，我想要找出沒有分級的資產上的發現，這樣知道哪些機器該先去分級。（FINDING-C05）
6. 身為資安人員，我想要知道符合條件的一共幾筆，超過一萬筆也要有實際的數字。（FINDING-C05）
7. 身為資安人員，我想要把篩好的清單用網址傳給同事，他打開看到的是同樣的條件。（FINDING-C05）
8. 身為資安人員，我想要在一個弱點的頁面上只看它在關鍵資產上的那幾筆。（FINDING-C05）
9. 身為資安主管，我想要資產改了級別之後，清單很快跟上，不用等下一次掃描。

## Implementation Decisions

### 模組和契約

模組是 `vuln`。契約已經寫進這個 PR，沒有新的操作：

| 改了什麼 | 在哪裡 |
|---|---|
| 參數 `assetCriticality`（`critical`、`high`、`medium`、`low`，可以給好幾個） | `listVulnerabilityFindings`、`countVulnerabilityFindings` |
| 參數 `hasAssetCriticality`（`true`：資產有分級；`false`：沒有） | 同上 |
| 排序多一個值 `assetCriticality` | `listVulnerabilityFindings` 的 `sort` |
| 欄位 `assetCriticality`（沒有分級的不帶） | `VulnerabilityFinding`、`VulnerabilityFindingDetail` |
| 回應多一個 409（`vulnerability-finding.asset-criticality-not-ready`，見〈上線時補填〉） | `listVulnerabilityFindings`、`countVulnerabilityFindings` |

- 權限不變（`vuln:read`）。沒有新的事件、種類代碼、小工具。
- 參數的名字和意思照資產那幾張清單已經有的 `criticality`、`hasCriticality`（FEAT-0026、FEAT-0030），前面加 `asset`：這裡篩的是發現，關鍵度是它的資產的。

### 例子

驗收照這一節。資產和它們的關鍵度是 FEAT-0026 的例子；公開編號是編的。

| 發現 | 資產（區域） | 資產的關鍵度 | 弱點 | 嚴重度 | 第一次看到 |
|---|---|---|---|---|---|
| G1 | dc-01（機房） | 關鍵 | CVE-2099-0001 | 高 | 12 月 1 日 |
| G2 | web-01（對外服務區） | 關鍵 | CVE-2099-0002 | 重大 | 12 月 2 日 |
| G3 | fw-01（辦公室） | 高 | CVE-2099-0005 | 重大 | 11 月 29 日 |
| G4 | cam-09（未分區） | 中（人指定的） | CVE-2099-0006 | 高 | 12 月 3 日 |
| G5 | lab-03（新竹） | 低 | CVE-2099-0008 | 高 | 12 月 4 日 |
| G6 | pc-17（台北） | 未分級 | CVE-2099-0007 | 重大 | 11 月 30 日 |
| G7 | pc-17（台北） | 未分級 | CVE-2099-0001 | 中 | 12 月 5 日 |

七筆都還在。不帶條件時的順序（嚴重度，再照第一次看到）：G3、G6、G2、G1、G4、G5、G7。

**甲**的範圍是全部的區域，也看得到未分區：

| 條件 | 回來的，照順序 |
|---|---|
| `assetCriticality=critical` | G2、G1 |
| `assetCriticality=critical&assetCriticality=high` | G3、G2、G1 |
| `assetCriticality=medium` | G4 |
| `hasAssetCriticality=false` | G6、G7 |
| `hasAssetCriticality=true` | G3、G2、G1、G4、G5 |
| `assetCriticality=critical&hasAssetCriticality=false` | 沒有（兩個條件是「而且」） |
| `assetCriticality=high&severity=critical` | G3 |
| `assetCriticality=low&severity=critical` | 沒有 |
| `weaknessId` 是 CVE-2099-0001、`assetCriticality=critical` | G1 |
| `sort=assetCriticality` | G2、G1、G3、G4、G5、G6、G7 |
| `sort=assetCriticality&severity=high` | G1、G4、G5 |
| `sort=-firstSeenAt&assetCriticality=critical&assetCriticality=high` | G2、G1、G3 |

- 筆數：`assetCriticality=critical` 是 2；`hasAssetCriticality=false` 是 2；`assetCriticality=critical&groupBy=severity` 是重大 1、高 1。
- 回應裡 G1、G2 的 `assetCriticality` 是 `critical`，G3 是 `high`，G4 是 `medium`，G5 是 `low`；G6、G7 沒有這個欄位。
- **乙**的範圍只有機房：不帶條件是 G1；`assetCriticality=critical` 是 G1；`hasAssetCriticality=false` 沒有。

**接著發生的事**（每一步之後等訂閱者處理完）

| 做了什麼 | 結果 |
|---|---|
| 把 fw-01 指定成中（FEAT-0026 例子的第一步） | G3 的 `assetCriticality` 是 `medium`；`assetCriticality=high` 沒有；`assetCriticality=medium` 是 G3、G4 |
| 掃描器在 fw-01 上報了新的一筆 | 新的那一筆一建立就是 `medium` |
| 把 pc-17 指定成高 | G6、G7 是 `high`；`hasAssetCriticality=false` 沒有 |
| 還原 pc-17 | G6、G7 回到沒有這個欄位；`hasAssetCriticality=false` 是 G6、G7 |
| lab-03 併進 dc-01（FEAT-0008） | G5 搬到 dc-01，`assetCriticality` 是 `critical` |
| G1 解決了 | 它還帶著 `critical`：`state=resolved&assetCriticality=critical` 找得到它 |

### 發現帶著的那一份

- `vuln.finding_detail` 多一欄 `asset_criticality_rank`（小整數，必填，預設 5）：1 是關鍵、4 是低、5 是沒有分級。和 `core.pub_asset.criticality_rank` 同一組數字，是「算數的那個值」（人指定的優先，否則規則算的）。
- 多兩個索引：（區域、狀態、這一欄、嚴重度、第一次看到、識別碼）和（狀態、這一欄、嚴重度、第一次看到、識別碼、區域）。量到 300 萬筆發現時各不到 0.3 GB。
- 還在的和已經解決的發現都帶：解決了的照樣跟著資產改。
- **不進 `core` 的發現**（`core.finding`），也不在 `vuln.pub_finding_detail` 裡：資產換級不會讓發現發出 `finding-changed`。分數和任務要關鍵度的時候讀的是資產，不是這一份。

### 什麼時候寫

照 FEAT-0027〈跟著資產〉的做法：不照事件的內容做事，收到就回頭讀 `core.pub_asset` 現在怎麼說；重複收到、順序顛倒，結果都一樣。

| 什麼時候 | 做什麼 |
|---|---|
| 發現建立（處理一批掃描結果、對不到的主機後來對到了） | 寫上那台資產現在的級別，和建立在同一個交易 |
| `smc.core.asset-criticality-changed` | 那台資產的每一筆發現改成現在的級別；已經一樣的不寫。FEAT-0027 那張表原本寫「不用做事」，這一份改掉 |
| `smc.core.asset-merged` | 搬到留下的那一台的發現，在搬的那一句裡一起換成它的級別 |
| 每天對一遍（FEAT-0027 的那一趟） | 多比這一欄：和 `core.pub_asset` 不一樣的改過來；有任何一筆要改就寫一行 WARN 的 log（只有數字） |

- 資產換區域、改名、換標籤，不動這一欄。規則因為區域或標籤讓級別變了的話，`core` 另外發級別變了的事件。
- 事件一批一批收（FEAT-0005）：一個交易最多 500 台資產（設定值 `smc.vuln.asset-criticality.batch-size`）。量到：一台 1.6 毫秒；1,000 台（一萬筆發現）0.7 到 1.4 秒。
- **規則改了、一次很多台換級**（FEAT-0026：一條選到一萬台的規則就是一萬個事件）：量到一萬台是十萬筆發現、6 到 18 秒、0.9 到 2.1 GB 的 WAL（剛做完 CHECKPOINT 的最壞情形）。這是背景的事，清單在這段時間照常回答，只是還沒輪到的發現帶著舊的級別。
- 只改這一欄的寫入不動 `vuln` 存的筆數（FEAT-0033）：那兩張表沒有這個維度，觸發器看到數的東西沒變就不寫。
- 處理事件的程式沒有登入的人：身分是訂閱者的名稱，範圍明確給全部的區域（AUTHZ-17）。不記稽核：這是跟著資產的資料，資產那一邊已經記了誰改的級別。

### 篩和排

- `assetCriticality`：資產是這幾級之一。沒有分級的資產上的發現，哪一級都不符合。
- `hasAssetCriticality`：`true` 是資產有分級的，`false` 是沒有的。
- 兩個條件之間、它們和別的條件之間都是「而且」，`assetCriticality` 的幾個值之間是「或」，和這張清單其他的條件一樣。同時給 `assetCriticality` 和 `hasAssetCriticality=false` 是空的，不是錯誤。
- `sort=assetCriticality`：關鍵的在最前面，沒有分級的在最後；同一級裡照嚴重度、再照第一次看到、再照識別碼（就是 `sort=severity` 的順序）。可以和任何條件一起用。
- 回應的 `assetCriticality` 是發現帶著的那一份，沒有分級的不帶這個欄位。資產的名稱和類型照舊是讀的時候從 `core.pub_asset` 拿的。
- 資料範圍不變：發現歸在資產的區域，看不到的區域的發現不出現，也不算進任何數字。

### 清單怎麼查

接著 FEAT-0027〈清單怎麼查〉，同一條界線（100 個區域，設定值）：

- **帶這兩個條件之一，或照關鍵度排，而且沒有帶 `weaknessId`、`assetId`、`remediationId`**：看這個請求實際要看幾個區域。100 個以內：一個區域一個區域、一級一級各取最前面的一頁（只讀索引），合起來再讀那一頁的列。超過 100 個：一級一級順著（狀態、級別、嚴重度…）的索引走，合起來。量到四種範圍都在 7 毫秒以內。
- `hasAssetCriticality=true` 是 1 到 4 這四級，`false` 是 5 那一級；照關鍵度排是五級照順序。
- 再帶嚴重度：同一個索引裡再縮一段（量到 5 毫秒以內）。
- `sort=-firstSeenAt`：每一級、每一個嚴重度各取最新的一頁再合（FEAT-0027 的做法多乘一個級別）。量到 100 個區域 19 毫秒，其餘 4 毫秒以內。
- **帶了 `weaknessId`、`assetId` 或 `remediationId`**：照原本那一條路查，級別當成多一個條件；照關鍵度排時把那一組取出來排（一個弱點、一台資產、一個修法的發現有限）。
- 帶 `isKnownExploited`、`category`、`dataSourceId` 這些原本就要讀資料列的條件時，級別先從索引縮小，其餘照舊。
- **`totalSize`**（數到一萬）從索引數：量到 3 毫秒以內。

### 筆數

- `countVulnerabilityFindings` 帶了這兩個條件之一時不讀存的那兩張表，從索引數到底：量到全部區域、三成資產的那一級（75 萬筆）是 0.11 秒，其餘更快。
- `groupBy=severity`、`groupBy=zone` 也從索引數。`groupBy=category` 要讀資料列（和 FEAT-0035 的 `hasRemediation` 一樣）：大範圍會慢，沒有量。
- 沒有帶這兩個條件的筆數完全照舊。

### 上線時補填

- **和 FEAT-0027 一起上線就沒有這一步**：欄位和索引在建表的時候就有，每一筆發現建立時就寫上級別。建議照這樣排。
- **已經有發現才上線的環境**：migration 加欄位（預設 5）和兩個索引；一個背景的工作（`vuln.asset-criticality-backfill`）照識別碼一次一萬筆把級別填上，兩批之間停 30 秒（`smc.vuln.asset-criticality.backfill.pause`）。做到哪裡記在 `vuln.asset_criticality_backfill`（一列）；中斷了從那裡接著做，做完不再跑。
- 這一步很貴，事先要知道：量到照順序改十萬筆發現要 21 秒、3.1 GB 的 WAL（發現的表有七個索引，改一列就是每個索引各多一筆；這個量是剛做完 CHECKPOINT 的最壞情形）。300 萬筆是三十批，WAL 幾 GB 到幾十 GB，看那段時間做了幾次 CHECKPOINT。
- **補填做完之前，這個功能是關的**：帶 `assetCriticality`、`hasAssetCriticality` 或 `sort=assetCriticality` 的請求回 409 `vulnerability-finding.asset-criticality-not-ready`，回應不帶 `assetCriticality` 這個欄位。沒有東西要補（表是空的）或已經補完就是開的。這樣不會有人拿到少了一半的清單。
- 補填的時候事件照常收、新的發現照常寫：兩邊讀的都是 `core.pub_asset`，先後不影響結果。

### 規則和錯誤碼

平台已經回的（401、403、400）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 補填還沒做完，請求帶了關鍵度的條件或排序 | 409 | `vulnerability-finding.asset-criticality-not-ready` |

- `assetCriticality` 給了契約沒有的值、給了五個以上：400（平台回）。
- 沒有新的 404、422。

### 量到的

量測〈依資產的關鍵度看弱點的發現〉（`d28`）：300 萬筆發現、30 萬台資產、1,000 個區域；1 個、20 個、100 個、全部區域四種範圍。

| | 存一份（這一份的做法） | 讀的時候接資產 |
|---|---|---|
| 一頁 | 7 毫秒以內 | 四種走法各有幾格是秒；每一格挑對才在 14 毫秒以內 |
| 總筆數（數到一萬） | 3 毫秒以內 | 20 個區域以上 0.1 到 0.9 秒 |
| 筆數（數到底） | 0.12 秒以內 | 全部區域 1.7 到 5.1 秒 |
| 先照關鍵度排 | 5 毫秒以內 | 0.03 到 6.4 秒 |
| 寫入 | 一台資產換級 1.6 毫秒；一萬台 6 到 18 秒 | 沒有 |

- 存的那一份量的是發現旁邊的一張窄表，查的時候多一次回發現的表；真的把欄位加在發現的表上只會少這一步。
- 沒有量的：經過 JPA；300 萬筆從頭補到尾；`groupBy=category` 帶級別；筆數的觸發器遇到只改級別的更新花多少。票 01、02 要附數字。

### 稽核和讀取紀錄

- 沒有人做的修改，不記稽核。背景補填做完寫一行 INFO 的 log（幾筆、多久），每天對一遍有改就寫 WARN。
- 讀取紀錄不變：`listVulnerabilityFindings` 本來就照契約記那一頁的每一筆。條件裡多記這兩個參數和排序（FEAT-0003：query 的參數當成條件記下來）。
- log 不放資產的名稱和發現的內容。

### 畫面

`SPEC-GAP(FEAT-0039)`：**沒有設計稿。** 照下面的文字和 `design/patterns.md` 做，截圖給使用者看過再定。都是 FEAT-0027 已經有的畫面。

| 畫面 | 多了什麼 |
|---|---|
| 弱點（`/vulnerabilities`）的清單 | 篩選「資產的關鍵度」：關鍵、高、中、低可以複選；另一個選項「未分級」，選了它就不能同時選級別。每一筆在資產的名稱旁邊標出級別（未分級的寫「未分級」，淡色）。排序多「關鍵的資產在前」 |
| 弱點的頁面（`/vulnerabilities/weaknesses/{id}`） | 同一張清單，同樣的篩選和排序；上方的「你的範圍內有 N 筆」跟著條件變 |
| 發現的明細 | 資產那一行多它的級別 |
| 資產明細的「弱點」分頁 | 不多篩選（都是同一台）；不重複標級別 |

- 條件和排序都在網址上（`assetCriticality`、`hasAssetCriticality`、`sort`），重新整理、傳給別人都是同一張清單。
- 級別的標記用資產清冊已經在用的那一組（FEAT-0026 的畫面）；不只靠顏色。
- 409 `vulnerability-finding.asset-criticality-not-ready`：篩選、排序的這幾個選項停用，旁邊寫「資產的關鍵度還在整理，做完就能用」；清單照沒有這些條件的樣子顯示。網址上帶著這些條件進來時，拿掉它們再查一次，並說明。

### 請別的規格多做的事

1. **FEAT-0027（`vuln`）**：〈跟著資產〉那張表裡 `smc.core.asset-criticality-changed` 從「不用做事」改成上面那一列；每天對一遍多比一欄；建立發現時多寫一欄；清單的查法多這一段。在這一份的票 01、02 做。
2. **FEAT-0033（`vuln`）**：`countVulnerabilityFindings` 多兩個條件，帶了就不讀存的表。存的表和觸發器不用改。在這一份的票 02 做。
3. **FEAT-0026（`core`）**：不用改。`vuln` 的模組帳號本來就讀得到 `core.pub_asset` 的 `criticality_rank`；事件本來就有。

### 給其他模組的

沒有。

### 平台要先做的事

沒有新的。

## Testing Decisions

- **AC 的測試從 HTTP 進去**，照〈例子〉建八台資產（FEAT-0026 的）和七筆發現（走 FEAT-0027 的匯入）。
- **例子的每一列條件各一個案例**：回來的識別碼和順序。筆數等於清單的 `totalSize`（FEAT-0033 的那一條規矩）。
- **跟著資產**：例子〈接著發生的事〉每一步各一個案例，做完等訂閱者處理完再查；同一個事件送兩次、兩個事件順序顛倒，結果一樣。
- **不外溢**：資產換級之後，`core` 沒有多出 `finding-changed`；`vuln` 存的兩張筆數的表沒有被寫。
- **每天對一遍**：用擁有者的身分把一筆發現的這一欄改錯，跑那一趟之後改回來，log 有一行 WARN。
- **補填**：先建發現、把這一欄全部改回預設、標成還沒補，這時帶條件的請求是 409；跑完補填之後是 200，而且每一筆和 `core.pub_asset` 一樣。中途停掉再啟動，從記著的地方接著做。
- **範圍**：四種人（全部、只有機房、只有台北、什麼都沒有）各一組預期。
- **要附的數字，不當門檻**（票 01、02）：300 萬筆發現時，一頁、總筆數、筆數經過 JPA 各多久；一萬台資產換級，訂閱者跟上要多久。

## Out of Scope

- **依關鍵度分開數**（`groupBy` 多一個值、「發現依資產的關鍵度」的小工具）。量到從索引數全部區域要 0.6 秒；要快得把關鍵度加進 `vuln` 存的筆數（FINDING-Q23）。等有畫面要這個數字再做。
- **依資產的標籤、類型、負責單位篩發現。** 每一樣都是同一個問題（別的模組的屬性），這一份只做元件頁列的那一樣。
- **弱點的排行依資產的關鍵度篩**（「關鍵資產上有哪些弱點」）。排行是 `scoring` 的操作（FEAT-0033），要另外量。
- **任務、評估結果、違規依資產的關鍵度篩。** 各是別的元件。
- **資產的關鍵度怎麼定。** FEAT-0026。

## Further Notes

- 元件頁在 `domains/vuln/findings.md`。這個 PR 在上面加了一題（FINDING-Q31）。
- 票在 `issues/`，三張，都是 `draft`：01 發現帶著資產的關鍵度；02 篩、排和筆數；03 畫面。
- **這一份最需要人看的**：FINDING-Q31。存一份換來的是每一種查法都快、總筆數是對的、能先照關鍵度排；代價是發現的表多一欄兩個索引、多一個訂閱者，而且規則一改就要改幾萬到幾十萬筆發現。選「讀的時候接」可以不存，但清單每一頁的總筆數就要零點幾秒。
- 上線的步驟：盡量和 FEAT-0027 一起上線；不是的話，先確認補填的那段時間 WAL 放得下，補完再告訴使用者這個篩選可以用了。
