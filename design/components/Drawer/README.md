# Drawer

從右側滑出的面板，用來快速檢視或編輯一筆資料，不離開目前的清單。

- 結構：`<aside class="smc-drawer" aria-labelledby="…">`，分成 `smc-drawer-header`（標題、副資訊、關閉按鈕）、`smc-drawer-body`（數個 `smc-drawer-section`）、`smc-drawer-footer`（「開啟完整頁面」與主要操作）。
- 用在：點表格列看詳情、在清單旁編輯少量欄位。需要多個分頁、長表單或比較時，改開完整頁面。
- 標題是物件名稱，識別碼加 `smc-mono`；副資訊寫類型、所在位置與資料更新時間。
- 內容順序：基本資料（KeyValueList）、待處理項目、最近活動（Timeline），每段最多約 5 筆，其餘到完整頁面看。
- 開啟時清單保持可見、可捲動，被選的那一列加 `is-selected`；按 Esc 或關閉按鈕關閉，焦點回到那一列。
- 寬度 `size-drawer`（480px），窄螢幕時佔滿寬度；陰影 `shadow-dialog`，層級 `z-drawer`。
