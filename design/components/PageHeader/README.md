# PageHeader

每頁內容區的頁首：標題、一句說明、資料資訊列，以及這一頁的主要操作。

- 結構：`<header class="smc-page-header">`，左邊 `smc-page-heading`（`smc-page-title`、`smc-page-desc`、`smc-page-meta`），右邊 `smc-page-actions`。
- 標題就是側邊欄的頁面名稱；詳情頁的標題是物件名稱，識別碼加 `smc-mono`。
- 說明一句話，講這頁幫使用者做什麼，不重複標題。
- 資訊列（`smc-page-meta`）一定要有資料更新時間，並寫出目前的環境範圍與資料來源；資料延遲或來源異常時，用 StatusDot 的注意或異常狀態寫在這裡。
- 操作：最多一個主要按鈕，放在最右邊；其餘用次要按鈕，再多就收進「更多操作」Menu。
- 頁首下方接 Banner（如果有）、MetricStrip、FilterBar 與 DataTable，順序見「常見模式」。
