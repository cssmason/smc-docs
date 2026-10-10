# Menu

按下按鈕後出現的操作選單，例如表格列的「更多操作」或環境範圍切換。

- 結構：`<div class="smc-menu-anchor">` 包住觸發按鈕（`aria-haspopup="menu"`、`aria-expanded`）和 `<div class="smc-menu" role="menu">`。選項是 `<button class="smc-menu-option" role="menuitem">`，前面可放 16px 圖示，後面可放 `smc-menu-meta`。
- 單選型選單（例如環境範圍）的選項用 `role="menuitemradio"` 加 `aria-checked`，選中的底色是 `surface-selected`。
- 用 `smc-menu-sep` 分隔不同性質的操作，用 `smc-menu-label` 標示一組選項，例如「需要核准」。
- 會影響正式環境的操作（隔離主機、封鎖 IP、停用帳號）加 `is-danger` 並放在最後，點了之後一律先開 Dialog 確認。
- 選單出現在觸發按鈕下方、右側對齊；空間不足時往上開。按 Esc 或點選單外關閉，焦點回到觸發按鈕；上下方向鍵在選項間移動。
- 一個選單最多 8 個選項，超過時表示該拆成頁面或分組。
