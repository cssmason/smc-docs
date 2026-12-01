# BulkActionBar

選取表格列之後出現的操作列，取代 FilterBar 的位置，說明選了幾項、能一起做什麼。

- 結構：`<div class="smc-bulkbar" role="region" aria-label="批次操作">`，依序放 `smc-bulkbar-count`（「已選取 2 項」，加 `aria-live="polite"`）、操作按鈕（`smc-btn-sm`），最後是靠右的「取消選取」（`smc-bulkbar-end`）。
- 主要操作的按鈕寫出數量，例如「為 2 項建立任務」，讓使用者確認影響範圍。最多一個主要按鈕，其餘用次要按鈕；更多操作收進 Menu。
- 表格：選取欄是第一欄 `<td class="is-select">`，放 Checkbox；選取的列加 `is-selected`（底色 `surface-selected`）。表頭的全選框在部分選取時設成 `indeterminate`。
- 跨頁選取時，在計數旁提供「選取全部 1,284 項」，並清楚標示目前是「本頁」還是「全部」。總數超過 1 萬時寫「選取全部符合的項目（超過 1 萬項）」。
- 高影響的批次操作（例如隔離主機、關閉任務）要先開 Dialog 確認。
