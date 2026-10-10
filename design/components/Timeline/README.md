# Timeline

依時間排列的活動紀錄，例如任務的處理過程、資產的變更、稽核事件。沿用側邊欄的路線與節點。

- 結構：`<ol class="smc-timeline">`，每一筆是 `smc-timeline-item`：節點 `smc-timeline-node`，加上 `smc-timeline-body`（`smc-timeline-title`、選擇性的 `smc-timeline-text`、`smc-timeline-meta`）。
- 節點狀態：最新且還在進行的一筆加 `is-current`（`accent`），失敗加 `is-error`，成功或完成加 `is-ok`，其餘不加。顏色之外，標題一定要寫出結果，例如「重掃驗證失敗」。
- 最新的在最上面。資訊列寫「誰，什麼時候」，系統自動執行的寫「系統」或來源名稱。
- 時間：24 小時內寫「今天 09:12」「昨天 17:40」，更早寫「10/01 10:05」，跨年加上年份。
- 超過 20 筆時，只顯示最近的並提供「載入更早的紀錄」。
- 放在面板裡時，面板底色是 `surface-panel`，節點外圈會自動用同色遮住路線。
