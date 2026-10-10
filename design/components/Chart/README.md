# Chart

用 inline SVG 畫的圖表樣式：趨勢線、類別組成與嚴重度組成，顏色全部來自 token。

- 外層 `<svg class="smc-chart" role="img" aria-label="…">`，`aria-label` 用一句話寫出結論，例如「高風險曝險數近 12 週從 188 降到 142，目標是 120」。
- 元素 class：格線 `grid`、軸標 `axis`、數值 `value`、折線 `line`、折線下的面積 `area`、目標線 `target`（虛線）、資料點 `point`；類別填色 `fill-1` 到 `fill-5` 與 `fill-other`；嚴重度填色 `fill-critical`、`fill-high`、`fill-medium`、`fill-low`。
- 圖例用 `smc-legend`，每一項有色塊、名稱與數值，等於直接標示，不讓使用者對照顏色猜。
- 圖表放在 Panel 裡，標題列寫圖表名稱與時間範圍或總數。
- 選色、標示與互動規則見「圖表」章節。
