# Sidebar

主控台的主要導覽，分「領域區段 → 群組 → 頁面」三層，新增資安領域時只要多加一個區段。

## 結構（由上到下）

1. **品牌**：`smc-sidebar-brand`，標誌底塊 `smc-brand-mark` 加產品名稱。標誌尚未定案，目前的路線節點圖形是佔位。
2. **環境範圍**：`smc-scope-wrap` 裡的 `smc-scope` 按鈕，選項放在 `smc-menu`，每個選項是 `smc-menu-option`（`role="menuitemradio"` 加 `aria-checked`）。環境範圍是全域篩選，切換後每一頁都套用。
3. **導覽**：`<nav class="smc-nav">`，內容超出時只有這一段捲動。
   - 最上方放總覽與跨領域共用的群組（例如資產、任務），不屬於任何領域。總覽這類單一頁面用 `smc-nav-top`。
   - 每個領域用 `smc-nav-section` 小字標籤開頭，下面接該領域的群組。
   - 群組是 `smc-nav-group`，標題是 `smc-nav-group-header` 按鈕，頁面項目放在 `smc-nav-group-items`（見 NavItem）。目前頁面所在的群組加 `is-active`。
4. **底部**：`smc-sidebar-footer`，放資料源健康狀態（`smc-nav-top` 加 StatusDot）、使用者與角色（`smc-user`）、收合按鈕。

## 行為

- 群組展開或收合只要切換標題按鈕的 `aria-expanded`，項目的顯示與隱藏、箭頭方向都由 CSS 處理。
- 預設展開目前頁面所在的群組，其餘可以記住使用者上次的狀態。
- 群組收合且裡面有待處理數量時，標題旁顯示圓點 `smc-dot`；有緊急項目改用 `smc-dot is-danger`。
- 收合版是另一份標記：`smc-sidebar is-collapsed`，只放圖示按鈕 `smc-rail-btn`，區段改成 `smc-rail-divider` 細線。點群組圖示時展開側邊欄並打開該群組。
- 窄螢幕時側邊欄移到內容上方（外框用 `smc-shell`、`smc-main`）。

## 規則

- 群組名稱用名詞、兩到五個字；頁面名稱說清楚內容，例如「修補任務」而不是「列表」。
- 規劃中的功能保留入口並標示階段，不要整個藏起來，讓使用者知道它會出現在哪裡。
- 不要在側邊欄放第四層；更細的分類放到頁面內的分頁或篩選。
- 使用端提供：導覽資料（區段、群組、頁面、數量、階段）、目前頁面、展開狀態，以及上述互動。
