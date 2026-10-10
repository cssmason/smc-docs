# Button

觸發一個動作的按鈕，分主要、次要、低調、危險、連結與圖示六種，各有一般與小型兩種高度。

| 變體 | Class | 用在 |
| --- | --- | --- |
| 主要 | `smc-btn smc-btn-primary` | 這個畫面最重要的一個動作，例如「建立任務」。一個畫面最多一個。 |
| 次要 | `smc-btn smc-btn-secondary` | 其他動作，例如「匯出清單」。邊框用 `line-control`。 |
| 低調 | `smc-btn smc-btn-ghost` | 取消、關閉等不想搶眼的動作。 |
| 危險 | `smc-btn smc-btn-danger` | 會影響正式環境或無法復原的動作，例如「隔離主機」。外框樣式，不用實心紅底。 |
| 連結 | `smc-btn smc-btn-link` | 面板標題旁的「查看全部」這類前往另一頁的動作。 |
| 圖示 | `smc-btn smc-btn-icon` | 頂部列的通知、主題切換等。可加 `<span class="smc-btn-dot">` 表示有未讀。 |

- 小型：加 `smc-btn-sm`（高度 `size-control-sm`），用在批次操作列、橫幅、篩選列與表格裡。
- 標籤用動詞開頭，說清楚會發生什麼；批次操作寫出數量，例如「為 2 項建立任務」。同一個動作在流程中用同一個詞。
- 危險按鈕點了之後一律先開 Dialog 確認，確認按鈕也用危險樣式，並寫出影響範圍，例如「隔離 3 台主機」。
- 停用時加 `disabled`（或 `aria-disabled="true"`），透明度為 `opacity-disabled`。能說明原因時，在旁邊寫出為什麼不能按。
- 圖示按鈕一定要有 `aria-label`，也建議加 `title`。
- 使用端提供：`<button type="button">`（前往其他頁的連結按鈕改用 `<a href>`）、標籤文字、圖示 SVG。
