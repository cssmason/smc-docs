# Select

從固定選項中選一個值的下拉選單，使用瀏覽器原生的 `<select>`。

- 結構：`smc-field` 裡放標籤，再放 `<div class="smc-select-wrap">`，裡面是 `<select class="smc-select">` 和一個 16px 的 chevron-down 圖示。
- 選項少於 5 個且需要一眼看到全部時，改用 Checkbox 的單選（radio）或 SegmentedControl。
- 選項很多（例如全部資產）時不要用 Select，改用可以搜尋的輸入框。
- 預設值要是最常見或最安全的選項；不要用「請選擇」當第一個選項，除非這個欄位必須由使用者主動決定。
- 小型版本（例如分頁的每頁筆數）把高度設成 `size-control-sm`，並把圖示的 `top` 改成 8px。
