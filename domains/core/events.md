# core 的事件

格式照 `README.md`〈領域事件〉和資料設計慣例 DC-51。每個事件除了下表的內容，都帶事件的名稱、實體的種類和識別碼、變更之後的 `version`、發生的時間。

內容只放識別碼和不敏感的值（MODEL-Q10 的建議，還沒核定）：標題、證據、設定內容不放，訂閱者要用就回頭讀公開的 view。實體的種類用 `../entity-kinds.md` 的代碼。

| 事件 | 實體 | 什麼時候發 | 內容 | 從哪份規格開始 |
|---|---|---|---|---|
| `smc.core.finding-opened` | `finding` | 一筆發現第一次登記 | `kind`、`zoneId`、`assetId`、`subjectKind`、`subjectId`、`reportedSeverity` | FEAT-0005（草稿） |
| `smc.core.finding-reopened` | `finding` | 已解決的發現又被登記 | 和 `finding-opened` 一樣 | FEAT-0005（草稿） |
| `smc.core.finding-changed` | `finding` | 標題、區域、資產、依據、來源給的嚴重度或修法變了 | 和 `finding-opened` 一樣。標題和修法不在裡面，要用就讀 `core.pub_finding` | FEAT-0005（草稿）；修法從 FEAT-0035（草稿） |
| `smc.core.finding-resolved` | `finding` | 標成已解決 | `kind`、`zoneId` | FEAT-0005（草稿） |
| `smc.core.finding-disposition-changed` | `finding` | 處置變了：開始有生效中的例外蓋著、換成照另一張例外算、或不再被蓋著 | `kind`、`zoneId`、`disposition`、`dispositionRef`、`rateEffect`、`scoreEffect`（沒有被蓋著時後三個是空的；被降噪時後兩個是空的）。對分數的效果變了、照的還是同一張時也發 | FEAT-0022（草稿）；`scoreEffect` 從 FEAT-0031（草稿） |
| `smc.core.finding-severity-changed` | `finding` | 一筆已經登記的發現，`severity` 變了：它的依據換了嚴重度，或它原本沒有、現在有了。剛登記的發現一建就帶著嚴重度，不另外發這一個 | `kind`、`zoneId`、`severity`、`previousSeverity`（之前顯示的那一級：原本的 `severity`，沒有的話是來源給的） | FEAT-0029（草稿） |
| `smc.core.zone-moved` | `zone` | 一個區域換到另一個上層：搬移被確認的那一刻。底下的區域跟著走，不另外各發一個 | `parentId`、`previousParentId`（在最上層的那一邊沒有這個欄位）、`zoneMoveId` | FEAT-0037（草稿） |
| `smc.core.asset-created` | `asset` | 多了一台資產：來源第一次說到它，或有人手動新增 | `zoneId`、`assetType`、`lifecycle` | FEAT-0007（草稿） |
| `smc.core.asset-changed` | `asset` | 名稱、類型、作業系統、廠牌型號或負責單位變了 | `zoneId`、`assetType`、`osFamily`。名稱不在裡面，要用就讀 `core.pub_asset` | FEAT-0007（草稿） |
| `smc.core.asset-zone-changed` | `asset` | 換了區域：位址變了、網段變了，或有人指定 | `zoneId`、`previousZoneId` | FEAT-0007（草稿） |
| `smc.core.asset-lifecycle-changed` | `asset` | 變成可能已不存在、退場，或又回來了 | `zoneId`、`lifecycle`、`previousLifecycle` | FEAT-0008（草稿） |
| `smc.core.asset-merged` | `asset` | 這一台併進了另一台。存著它的識別碼的模組要換成 `mergedIntoId` | `zoneId`、`mergedIntoId` | FEAT-0007（草稿） |
| `smc.core.asset-criticality-changed` | `asset` | 關鍵度變了：規則算出來的不一樣了、人指定了，或人指定的被還原。只有最後算數的那個值變了才發 | `zoneId`、`criticality`、`previousCriticality`（未分級時是空的） | FEAT-0026（草稿） |
| `smc.core.asset-tags-changed` | `asset` | 這台資產貼著的標籤多了或少了，不管是人改的還是規則改的。只是多一個來源（同一個標籤原本就貼著）不發 | `zoneId`、`addedTagIds`、`removedTagIds` | FEAT-0026（草稿） |

還沒有的事件：區域的其他變更（建立、改名、停用、網段）和資料範圍的變更、使用者和角色的對應的變更。等第一個要訂閱的元件再加（MODEL-Q09）：沒有人訂閱的事件只是多一份要維護的東西。區域的搬移有人訂閱（`compliance` 要重評、`exception` 要把那裡的發現重看一遍），所以 FEAT-0037 的草稿加了它。

資產的事件是這條原則的例外（FEAT-0026 的兩個也是，它們的第一個訂閱者是 MVP-7 的分數和之後的降噪規則），理由寫在 FEAT-0007 的〈先假設的答案〉：發出事件的地方在整併裡面，之後才由別的規格回頭加比現在一起做容易錯。MODEL-Q09 決定不同時，這幾列和對應的 AC 一起拿掉。
