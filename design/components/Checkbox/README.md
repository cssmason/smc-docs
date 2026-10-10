# Checkbox

多選用 checkbox、單選用 radio，兩者共用 `smc-check` 樣式。

- 結構：`<label class="smc-check"><input type="checkbox">文字</label>`；需要補充說明時，文字改成 `<span class="smc-check-text">標題<span class="smc-check-desc">說明</span></span>`。
- 一組選項用 `<fieldset class="smc-choice-group">` 包起來，`<legend>` 寫這組的名稱。
- 單選把 `type` 換成 `radio`，同一組用同一個 `name`；選項超過 5 個改用 Select。
- 部分選取（表格的全選框只選了一部分）用 JavaScript 設定 `indeterminate = true`，樣式會自動切換。
- 勾選後的底色用 `accent-fill`，打勾用 `on-accent`；未勾選的邊框用 `line-control`（3:1）。
- 會立即生效的單一開關改用 Switch；需要按「儲存」才生效的設定才用 checkbox。
