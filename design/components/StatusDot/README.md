# StatusDot

用圓點加文字表示狀態，例如資料源同步、SLA 期限、驗證結果。

| 狀態 | Class | 規則 |
| --- | --- | --- |
| 正常 | `smc-status smc-status-ok` | 只有圓點上色（`status-ok`），文字保持中性，不搶注意力。 |
| 注意 | `smc-status smc-status-warn` | 圓點與文字都用 `status-warn`，例如延遲、即將到期。 |
| 異常 | `smc-status smc-status-error` | 圓點與文字都用 `status-error`，例如同步失敗、已逾期、驗證失敗。 |
| 暫停 | `smc-status smc-status-paused` | 例外核准中、規劃中的功能。 |
| 中性 | `smc-status` | 沒有特別狀態的期限或時間，例如「剩 12 天」。 |

- 文字要能單獨說明狀態（「同步失敗」而不是只有紅點）。
- 和 SeverityChip 分開：嚴重度用膠囊，狀態用圓點，兩者形狀不同，不會混淆。
- 使用端提供：狀態文字。圓點由 CSS 產生。
