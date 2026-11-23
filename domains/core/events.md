# core 的事件

格式照 `README.md`〈領域事件〉和資料設計慣例 DC-51。每個事件除了下表的內容，都帶事件的名稱、實體的種類和識別碼、變更之後的 `version`、發生的時間。

內容只放識別碼和不敏感的值（MODEL-Q10 的建議，還沒核定）：標題、證據、設定內容不放，訂閱者要用就回頭讀公開的 view。實體的種類用 `../entity-kinds.md` 的代碼。

| 事件 | 實體 | 什麼時候發 | 內容 | 從哪份規格開始 |
|---|---|---|---|---|
| `smc.core.finding-opened` | `finding` | 一筆發現第一次登記 | `kind`、`zoneId`、`assetId`、`subjectKind`、`subjectId`、`reportedSeverity` | FEAT-0005（草稿） |
| `smc.core.finding-reopened` | `finding` | 已解決的發現又被登記 | 和 `finding-opened` 一樣 | FEAT-0005（草稿） |
| `smc.core.finding-changed` | `finding` | 標題、區域、資產、依據或來源給的嚴重度變了 | 和 `finding-opened` 一樣。標題不在裡面，要用就讀 `core.pub_finding` | FEAT-0005（草稿） |
| `smc.core.finding-resolved` | `finding` | 標成已解決 | `kind`、`zoneId` | FEAT-0005（草稿） |

還沒有的事件：區域和資料範圍的變更、使用者和角色的對應的變更。等第一個要訂閱的元件再加（MODEL-Q09）：沒有人訂閱的事件只是多一份要維護的東西。
