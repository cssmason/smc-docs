# Icon

主控台用的線條圖示，24×24 網格、筆畫 1.6、圓角端點，顏色跟著文字。

- 用法：`<svg class="smc-icon" viewBox="0 0 24 24" aria-hidden="true"><path d="…"/></svg>`。path 從 `assets/Icons/icons.json` 取用；填色圖示（`more`）的 path 加 `class="is-fill"`。
- 尺寸：導覽與工具列 18px（`size-icon`，預設）；行內與小型控制項 16px（`smc-icon-16`）；空狀態 28px。
- 顏色：預設 `text-secondary`，目前位置 `accent`，輔助用 `text-muted`；狀態圖示（info、warning、error、success）跟著所在元件的狀態色。
- 只在群組、工具列動作、按鈕、狀態與空狀態使用；導覽頁面項目不用圖示，改用節點。
- 純裝飾的圖示加 `aria-hidden="true"`；只有圖示的按鈕要在按鈕上加 `aria-label`。
- 新增圖示時沿用同樣的網格與筆畫，並加進 `icons.json` 的對應群組。不使用 emoji。
