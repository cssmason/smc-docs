# SeverityChip

用訊號格、文字和顏色同時標示嚴重度的膠囊，四個等級在任何資安領域都通用。

- 結構：`<span class="smc-sev smc-sev-critical">` 裡放一個四格的訊號 SVG，再放等級文字。四個等級的 SVG 完全相同，點亮幾格由 class 決定：`critical` 4 格、`high` 3 格、`medium` 2 格、`low` 1 格，沒點亮的格子用 `opacity-glyph-off`。
- 等級文字固定為「嚴重、高、中、低」，不要改成「緊急」或其他說法。
- 顏色只表示嚴重度：不要用 `severity-*` 表示狀態、期限或趨勢，那些用 StatusDot。
- 文字與 `-soft` 底色在深淺兩個主題都至少 4.5:1。
- 使用端提供：等級文字與那段 SVG（照 preview 複製即可）。SVG 加 `aria-hidden="true"`，讓螢幕閱讀器只念文字。
