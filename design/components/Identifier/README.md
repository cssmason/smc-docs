# Identifier

主機名稱、IP、CVE、工單號等識別碼，用等寬字並附上複製按鈕。

- 結構：`<span class="smc-id">` 裡放 `smc-id-text` 和 `<button class="smc-id-copy" aria-label="複製 …">`。可以點進詳情頁時，`smc-id-text` 用 `<a>`，顏色是 `accent`。
- 字型是 `identifier`（IBM Plex Mono 13/20），不翻譯、不改大小寫、不加千分位。
- 太長時以刪節號截斷（設定 `max-width`），完整內容放在 `title`，複製時複製完整值。
- 複製成功後，按鈕換成 check 圖示並加 `is-copied`，約 2 秒後恢復；同時更新 `aria-label` 為「已複製」。
- 跨領域連結：同一個識別碼在任何頁面都連到同一個詳情頁（資產、弱點、帳號、工單），讓使用者能順著脈絡追查。
