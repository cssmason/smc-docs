# FilterBar

表格上方的搜尋與篩選列，讓使用者縮小範圍、看見目前套用了哪些條件。

- 結構：`<div class="smc-filterbar" role="search">`，依序放小型搜尋框（`smc-search is-compact`）、篩選條件、「清除全部」，最右邊是 `smc-filterbar-meta`（結果數與「儲存檢視」）。
- 篩選條件用膠囊 `smc-chip`：
  - 尚未套用：`<button class="smc-chip">負責單位 ▾</button>`，點了開啟選單。
  - 已套用：`<span class="smc-chip is-applied">` 裡放兩個按鈕，`smc-chip-main`（「嚴重度：嚴重、高」，點了修改）和 `smc-chip-remove`（移除，要有 `aria-label`）。
  - 加入其他條件：`smc-chip is-add`。
- 常用的 3 到 4 個條件直接顯示，其餘收在「新增篩選」。多個值用頓號分隔，超過兩個顯示「嚴重度：3 項」。
- 結果數永遠顯示，並跟著篩選即時更新：數字是清單回應的 `totalSize`，超過 1 萬項時寫「超過 1 萬項符合」（契約慣例 API-35）。篩選條件要反映在網址上，讓使用者可以分享與回到同一個檢視。
- 「環境範圍」是側邊欄的全域篩選，不要在這裡重複出現。
- 選取表格列之後，FilterBar 的位置改顯示 BulkActionBar。
