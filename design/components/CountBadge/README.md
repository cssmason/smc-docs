# CountBadge

顯示待處理數量的小膠囊，主要放在導覽項目右側。

- 一般：`<span class="smc-count">12</span>`，用 `accent` 文字與 `accent-soft` 底色。
- 緊急：`smc-count smc-count-danger`，只用在已逾期、失敗這類需要立刻處理的數量。
- 超過 99 顯示「99+」，完整數字放在 `title` 或頁面內。
- 群組收合時，群組標題改顯示圓點 `<span class="smc-dot">`（緊急加 `is-danger`），群組展開後圓點自動隱藏。
- 數字對螢幕閱讀器不夠清楚：在導覽項目上用 `title` 或 `aria-label` 補完整說法，例如「8 項已逾期」。
