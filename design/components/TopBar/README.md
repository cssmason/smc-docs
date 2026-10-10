# TopBar

內容區頂端的工具列，顯示目前位置、全域搜尋、資料狀態、通知與主題切換。

- 外層 `<header class="smc-topbar">`，三個區塊依序是：
  1. 目前位置：`<nav class="smc-topbar-location">` 裡的 `<ol class="smc-crumbs">`，依「領域 / 群組 / 頁面」排列，最後一項加 `aria-current="page"`。
  2. 搜尋：`smc-search`，裡面放隱藏的 `<label>`、圖示與 `<input type="search">`。範圍是目前的環境範圍。
  3. 動作：`smc-topbar-actions`，放資料狀態按鈕（次要按鈕加 StatusDot，點了前往資料源頁）、通知與主題切換的圖示按鈕。
- 資料狀態按鈕永遠顯示：全部正常時寫「資料已同步」並用 `smc-status-ok`；有異常時寫出數量，例如「1 個資料源異常」，並用 `smc-status-error`。
- 寬度不夠時三個區塊會換行，搜尋框佔滿一整行。
- 使用端提供：位置資料、搜尋行為、通知數量與主題切換。主題切換是在 `<html>` 改 `data-theme`。
