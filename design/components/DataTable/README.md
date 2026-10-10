# DataTable

放在面板裡的資料表，用來列出資產、弱點、任務等項目，搭配嚴重度、期限與標籤。

- 面板：`<section class="smc-panel">`，標題列 `smc-panel-header` 放 `smc-panel-title` 與一個連結按鈕（例如「查看全部」）。面板不用陰影，只用 `line` 邊框。
- 表格：外層 `smc-table-scroll` 讓寬表格在框內水平捲動，裡面是真正的 `<table class="smc-table">`，表頭用 `<th scope="col">`。
- 欄位：第一欄是項目名稱，用 `smc-cell-title` 包住名稱（`is-primary`）與最多一個 Tag；數字欄加 `is-num`（靠右、等寬數字）；嚴重度用 SeverityChip；期限用 StatusDot（逾期 `smc-status-error`、快到期 `smc-status-warn`、例外中 `smc-status-paused`、其餘中性）。
- 列高由 `space-10` 的垂直內距決定；滑過整列時底色換成 `surface-raised`，整列可以點進詳情。
- 排序：預設依處理優先順序（嚴重度、期限），不是依建立時間。
- 空的時候不要只顯示空白表格，改用 EmptyState 說明原因與下一步。
- 使用端提供：資料、排序與分頁、點擊後的去向。
