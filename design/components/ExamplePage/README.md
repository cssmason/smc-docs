# ExamplePage

一個完整的清單頁，示範元件怎麼組在一起：側邊欄、頂部列、頁首、橫幅、指標列、篩選列、資料表與分頁。

- 外框：`<div class="smc-shell">` 裡放 Sidebar 和 `smc-main`；`smc-main` 裡依序是 TopBar 和 `<main class="smc-content">`（最寬 `size-content-max`，水平內距 `space-28`）。
- 內容區由上而下：PageHeader、Banner（只在有狀況時）、MetricStrip、放在 Panel 裡的 FilterBar、DataTable 與 Pagination，區塊之間 `space-20`。
- 選取表格列後，FilterBar 換成 BulkActionBar；點表格列開啟 Drawer；列尾的「更多操作」開 Menu，危險操作再開 Dialog。
- 這一頁的資料源異常時，Banner、PageHeader 資訊列、頂部列的資料狀態按鈕與側邊欄底部都要一致地顯示異常。
- 更多組合規則見「常見模式」章節。
