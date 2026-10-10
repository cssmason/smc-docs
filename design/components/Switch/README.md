# Switch

切換後立即生效的開關，例如通知、自動化規則。

- 結構：`<label class="smc-switch"><input type="checkbox" role="switch">文字</label>`，需要說明時用 `smc-check-text` 與 `smc-check-desc`。
- 文字寫「開啟時會發生什麼」，例如「驗證失敗時自動重新開啟任務」，不要寫「啟用」「狀態」這種看不出內容的詞。
- 切換後立即儲存；如果失敗，切回原狀並用 Toast 說明原因。需要按「儲存」才生效的表單改用 Checkbox。
- 開啟時底色 `accent-fill`、圓鈕 `on-accent`；關閉時底色 `surface-raised`、邊框 `line-control`。
- 停用時說明原因，例如「需要先連接 ITSM」。
