# TextField

單行與多行文字輸入，包含標籤、說明文字與錯誤訊息。

- 結構：`smc-field` 裡依序放 `<label class="smc-label">`、`<input class="smc-input">`（多行用 `<textarea class="smc-textarea">`）、`<p class="smc-help">`。標籤的 `for` 對應輸入框的 `id`，說明文字用 `aria-describedby` 連起來。
- 必填：在標籤後加 `<span class="smc-label-hint">必填</span>`，不用紅色星號；大部分欄位都必填時，改標「選填」。
- 錯誤：在 `smc-field` 加 `is-invalid`，輸入框加 `aria-invalid="true"`，把說明文字換成錯誤原因與修正方式，例如「到期日不能早於今天。」。離開欄位或送出時才檢查，不要邊打字邊報錯。
- 唯讀（`readonly`）用在可以複製但不能改的值，底色換成 `surface-raised`；停用（`disabled`）用在目前不能填的欄位，旁邊說明原因。
- 識別碼欄位加 `smc-mono`。
- 邊框用 `line-control`，對背景至少 3:1；焦點時顯示 `focus-ring`。
