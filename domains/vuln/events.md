# vuln 的事件

格式照 `README.md`〈領域事件〉和資料設計慣例 DC-51。每個事件除了下表的內容，都帶事件的名稱、實體的種類和識別碼、變更之後的 `version`、發生的時間。

內容只放識別碼和不敏感的值（MODEL-Q10 的建議，還沒核定）：評分、機率、弱點的名稱都不放，訂閱者要用就回頭讀 `vuln.pub_weakness`。實體的種類用 `../entity-kinds.md` 的代碼。

| 事件 | 實體 | 什麼時候發 | 內容 | 從哪份規格開始 |
|---|---|---|---|---|
| `smc.vuln.weakness-intel-changed` | `weakness` | 一個弱點算數的情資有三種變了其中一種：嚴重程度的評分（分數、版本或向量）、是不是已知被利用、有沒有公開的攻擊程式。只有被利用的機率變了不發：它每天都在動 | `changed`：變了的是哪幾種（`severity-score`、`known-exploited`、`exploit-available`）、`isKnownExploited` | FEAT-0028（草稿） |
| `smc.vuln.intel-applied` | `ingest-run` | 一批情資寫完、弱點上算數的值也換好之後，一批一次。帶著情資欄位的掃描結果也算 | `dataSourceId`、`changedWeaknessCount`：算數的值有任何一項變了的弱點有幾個，被利用的機率也算 | FEAT-0028（草稿） |

- 第二個事件的實體是 `core` 的匯入批次：它說的是 `vuln` 把那一批用完了。分數（MVP-7）靠它每天整批重算一次（SCORE-Q08）；哪些弱點變了，讀 `vuln.pub_weakness` 的 `intel_updated_at`。
- 第一個事件的量很小（一個星期幾個到幾十個弱點）。訂它的是「已知被利用的不能降噪」那一條（MUTE-Q04 的後一半；FEAT-0031 的草稿，訂閱者 `exception.known-exploited`）和之後的通知。分數不訂它：FEAT-0029 的草稿只訂第二個，一批裡動過的弱點它一次都算。

還沒有的事件：弱點新增、發現對到的資產變了。發現的事件由 `core` 發（`smc.core.finding-*`）；弱點新增等第一個要訂閱的元件再加（MODEL-Q09）。
