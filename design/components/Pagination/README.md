# Pagination

表格底部的分頁列：目前範圍與總數、每頁筆數、上一頁與下一頁。

- 結構：`<nav class="smc-pagination" aria-label="分頁">`，放在面板最下方（自帶上框線），依序是範圍文字、`smc-pagination-size`（小型 Select）、`smc-pagination-pages`。
- `smc-pagination-pages` 裡只有上一頁和下一頁兩個 `<button class="smc-page-btn">`，只有圖示，要有 `aria-label`。沒有頁碼，也不能跳到第 N 頁：清單是游標分頁，只能一頁一頁翻（契約慣例 API-31）。
- 第一頁時上一頁加 `aria-disabled="true"`。回應沒有 `nextPageToken` 就是最後一頁，下一頁加 `aria-disabled="true"`。
- 範圍文字寫「第 26–50 筆，共 1,284 筆」，數字加千分位。總數是回應的 `totalSize`；`isTotalSizeCapped` 是 `true` 時寫「第 26–50 筆，超過 1 萬筆」（API-35）。範圍由畫面自己算：這次是從第一頁翻過來的，前面每一頁實際拿到幾筆都知道。
- 每頁筆數預設 25，可選 25、50、100；使用者的選擇要記住。
- 上一頁回到剛才看過的那一頁：畫面記住這次走過的每一頁（那一頁的 `pageToken` 和筆數），把當時的請求再送一次（API-33）。
- 換每頁筆數、改篩選或改排序，都回到第一頁，其餘條件保留。
- 網址記篩選、排序和每頁筆數，不記翻到第幾頁：`pageToken` 會過期，放進連結，別人打開時可能已經失效。打開連結或重新整理都從第一頁開始；從明細頁按瀏覽器的上一頁回到清單時，回到離開時的那一頁。
