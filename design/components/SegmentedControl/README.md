# SegmentedControl

在 2 到 5 個互斥選項間切換同一份資料的呈現方式，例如時間範圍或檢視方式。

- 結構：`<div class="smc-segmented" role="group" aria-label="…">` 裡放按鈕，目前選項加 `aria-pressed="true"`。
- 只用來改變「怎麼看」，不用來導覽到別的頁面（那是 Tabs），也不用來送出設定。
- 選項文字要短，而且長度相近；超過 5 個選項改用 Select。
- 切換後畫面上的數字、圖表與表格要一起更新，並在 PageHeader 的資訊列反映目前的時間範圍。
