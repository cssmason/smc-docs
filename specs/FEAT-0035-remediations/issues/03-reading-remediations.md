# 03: 讀修法：一個修法、清單的欄位和條件、修法的說明

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02；FEAT-0027 的票 05（發現的清單和明細）；FEAT-0033 的票 01、02（`isExcepted`、`countVulnerabilityFindings`）；FEAT-0016 的票 03（`FindingSubjectSource`）。只動 smc-backend。

**What to build:** `getRemediation`；發現的清單、明細和筆數多修法的欄位和兩個條件；`vuln` 替種類 `remediation` 實作依據的說明；給 `scoring` 的 view。

## 不能動的

- 修法本身不受區域管轄；`getRemediation` 的三個數字和兩個清單只算「呼叫的人看得到、而且符合請求的區域條件」的區域。
- 掃描器的說明只有一段、只有一個地方算（暫名 `vuln.remediation_solution` 的函數）。它不看 `app.zones`，所以只准回文字、來源、時間三樣：不要讓它多回資產、主機或發現的任何欄位，也不要授權給別的模組。
- `fixedVersions` 不排大小。
- `hasRemediation` 不加索引；`remediationId` 用那個只收還在、有修法的索引。帶這兩個條件的筆數不讀存的筆數。
- `getRemediation` 不留讀取紀錄；兩張清單照原來的記。
- 掃描器的文字、套件名稱不進 log。

## Backend

- [ ] AC-0035-31 `getRemediation`，規格〈例子〉1 月 26 日的 RM1：管理者、第三個人、管理者帶 `zoneId` 是機房，三種讀法的三個數字、`weaknesses`、`fixedVersions` 和表上一樣；`kind`、`code`、`title` 對；沒有 `dataSourceId`。
- [ ] AC-0035-32 兩個清單的順序和上限：筆數多的在前，一樣時弱點照代碼、版本照字；超過 20 個只回 20 個，`weaknessCount` 還是全部的數目。沒有版本的發現不算進 `fixedVersions`。
- [ ] AC-0035-33 數的是還在的發現，不看處置：有例外的（F6）、被降噪的照算；解決了的不算。
- [ ] AC-0035-34 區域的條件：`zoneId` 是那個區域自己的，`withinZoneId` 連同底下的，`zoneEnvironment`、`zoneCloudProvider` 照 API-39；都和資料範圍取交集。
- [ ] AC-0035-35 範圍：只看得到一個區域的人只數那個區域；看不到任何區域的人三個數字是 0、兩個清單是空的，照回 200。
- [ ] AC-0035-36 修補：一個 `patch` 的修法有 `dataSourceId` 和 `dataSourceName`；它的發現沒有版本時 `fixedVersions` 是空的。
- [ ] AC-0035-37 `solution`：這個修法還在的發現照清單的順序看前 20 筆，第一筆有來源寫了 `solution` 的，用它最早的那個來源寫的；帶那個來源的名稱和那筆紀錄最後一次回報的時間。測試：最嚴重的那一筆沒有寫、第二筆有，回第二筆的。前 20 筆都沒有寫、或沒有還在的發現：沒有這一欄。
- [ ] AC-0035-38 `solution` 不照範圍：只看得到對外服務區的人讀到的和管理者一樣；帶 `zoneId` 不改變它；範圍內一筆都沒有、別的區域還有時照樣有。那個函數只回三樣；沒有設 `app.zones` 的連線用 `vuln` 的帳號呼叫它拿得到文字，直接讀來源紀錄一列都沒有；別的模組的帳號執行不了它。
- [ ] AC-0035-39 沒登入 401；沒有 `vuln:read` 403；不存在的識別碼 404 `remediation.not-found`。讀一次之後讀取紀錄沒有多一筆。
- [ ] AC-0035-40 清單和明細多欄位：有修法的每一筆有 `remediation`（識別碼、種類、`code`、`title`）；有版本的有 `fixedVersion`；沒有的那一欄不出現。明細每個來源多 `patchCode`（有才出現）。〈例子〉的九筆和表上一樣。
- [ ] AC-0035-41 `hasRemediation`：true 是 F2、F12、F5、F6，false 是另外五筆；和其他條件是「而且」；順序和不帶時一樣。有版本沒有修法的那一種算 false。
- [ ] AC-0035-42 `remediationId`：RM1 的四筆，照清單原來的順序；和 `zoneId`、`severity`、`isExcepted` 一起帶；分頁不漏不重。不存在的識別碼是空的清單，不是錯誤。
- [ ] AC-0035-43 `countVulnerabilityFindings` 收同樣兩個條件：4、5、4；依嚴重度、依區域分開看，加起來和總數一樣。帶了這兩個條件就不讀存的筆數：測試把存的筆數改成別的值，答案不變。
- [ ] AC-0035-44 索引：`remediationId` 的清單和 `getRemediation` 的數字，計畫裡走那個只收還在、有修法的索引；已經解決的發現不在索引裡。
- [ ] AC-0035-45 `vuln.pub_remediation`：`scoring` 的帳號讀得到識別碼、種類、`code`、`title`、來源；沒有設 `app.zones` 也讀得到；它讀不到 `vuln.remediation` 這張表。
- [ ] AC-0035-46 依據的說明（種類 `remediation`）：給一批識別碼，各回 `code`、`name`（修法的 `title`）、`remediation`（和 `getRemediation` 的 `solution` 同一段文字）；不照呼叫的人的範圍；不存在的識別碼答不出來。原本 `weakness` 的那個實作不變。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0035 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測並排（`docs/measurements/2026-11-23-postgres18/README.md`〈修法：一個修法的發現、一個範圍先做哪一個修法〉）：發現最多的那個修法，`getRemediation` 和它的清單第一頁，在五種範圍各多久。量測是一頁 0.2 到 1.6 毫秒、數一次 0.2 到 22 毫秒。
- 三句查詢的 `EXPLAIN`（全部區域）：`getRemediation` 的數字、`remediationId` 的一頁、掃描器的說明。
