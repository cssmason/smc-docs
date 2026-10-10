# Pagination

表格底部的分頁列：目前範圍與總數、每頁筆數、頁碼。

- 結構：`<nav class="smc-pagination" aria-label="分頁">`，放在面板最下方（自帶上框線），依序是範圍文字、`smc-pagination-size`（小型 Select）、`smc-pagination-pages`。
- 頁碼用 `smc-page-btn`，目前頁加 `aria-current="page"`；上一頁、下一頁只有圖示，要有 `aria-label`；第一頁時上一頁加 `aria-disabled="true"`。
- 頁數多時顯示第一頁、目前頁前後各一頁與最後一頁，中間用「…」（`smc-page-gap`）。
- 範圍文字寫「第 26–50 筆，共 1,284 筆」，數字加千分位。
- 每頁筆數預設 25，可選 25、50、100；使用者的選擇要記住。
- 換頁、換每頁筆數或改篩選時，保留排序與篩選；改篩選後回到第一頁。
