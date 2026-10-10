# Dialog

需要使用者確認才能繼續的對話框，主要用在會影響正式環境、SLA 或稽核紀錄的操作。

- 結構：遮罩 `smc-overlay`（`surface-overlay`）裡放 `<div class="smc-dialog" role="dialog" aria-modal="true" aria-labelledby="…">`，分成 `smc-dialog-header`（`smc-dialog-title` 與關閉按鈕）、`smc-dialog-body`、`smc-dialog-footer`。
- 高影響操作的內容固定三段：一句話說明會發生什麼、`smc-impact` 列出影響範圍（多少資產、哪些環境、多久、能不能復原）、必填的說明欄位（記錄到稽核日誌）。
- 確認按鈕寫出動作與數量，例如「核准例外」「隔離 3 台主機」；會中斷服務或無法復原的動作改用 `smc-btn-danger`。取消按鈕用 `smc-btn-ghost`，放在左邊。
- 開啟時焦點移到第一個欄位（沒有欄位時移到取消按鈕）；Tab 只在對話框內循環；Esc 與關閉按鈕都等於取消；關閉後焦點回到觸發按鈕。
- 不要用 Dialog 顯示一般資訊或成功訊息；可以復原的動作直接執行，再用 Toast 提供「復原」。
- 寬度上限 `size-dialog`（520px），陰影 `shadow-dialog`，層級 `z-dialog`。
