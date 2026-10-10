# MetricStrip

把三到四個關鍵指標放在同一條面板裡，每個指標有數字、目標或組成，以及一句說明。

- 外層 `smc-metrics`，每個指標是 `smc-metric`：`smc-metric-label`（名稱）、`smc-metric-figure`（`smc-metric-value` 數字加 `smc-metric-note` 補充）、`smc-meter`（進度或組成）、`smc-metric-caption`（這個數字怎麼算）。
- 進度條：`smc-meter-seg` 用 `style="width: …%"` 設定長度；有目標時加 `smc-meter-target`，用 `style="left: …%"` 放在目標位置。
- 組成：多個 `smc-meter-seg` 依序排列，用 `is-critical`、`is-high` 對應嚴重度。
- 每個數字都要能點進對應的清單；說明文字寫清楚分母，例如「有 EDR 或弱點掃描覆蓋的資產比例」。
- 進度條加 `aria-hidden="true"`，數字與補充文字就是給螢幕閱讀器的內容。
- 一條最多四個指標；更多指標放到報表頁。
