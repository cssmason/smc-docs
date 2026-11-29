# compliance 的事件

格式照 `README.md`〈領域事件〉和資料設計慣例 DC-51。每個事件除了下表的內容，都帶事件的名稱、實體的種類和識別碼、變更之後的 `version`、發生的時間。

內容只放識別碼和不敏感的值（MODEL-Q10 的建議，還沒核定）：規則的位址、設備的區域、名稱和註解都不放，訂閱者要用就回頭讀公開的 view。實體的種類用 `../entity-kinds.md` 的代碼。

| 事件 | 實體 | 什麼時候發 | 內容 | 從哪份規格開始 |
|---|---|---|---|---|
| `smc.compliance.device-rule-set-changed` | `device-rule-set` | 一份規則集比對會用到的內容變了（一批一次）、對到的資產變了、換了哪一份是目前的、區域變了、來源不再回報它或又回報了 | `assetId`、`zoneId`、`isCurrent`、`contentRevision`。訂閱者不照內容做事，回頭讀 `compliance.pub_device_rule_set` 和 `compliance.pub_device_rule` | FEAT-0019（草稿） |

還沒有的事件：控制項核准、評估結果改變。等第一個要訂閱的元件再加（MODEL-Q09）。
