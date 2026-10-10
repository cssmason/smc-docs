# NavItem

側邊欄裡的頁面項目，用路線上的節點表示位置，不用圖示。

- 結構：`<a class="smc-nav-item" href="…">` 裡放 `smc-nav-node`（節點）與 `smc-nav-label`（名稱），右側可以接 CountBadge 或 Tag。
- 同一群組的項目放在 `smc-nav-group-items` 裡，路線由這個容器畫出；節點與群組圖示對齊在同一條垂直線上。
- 目前頁面加 `aria-current="page"`：節點填入 `accent` 並加 `accent-ring` 外圈，底色 `surface-selected`，文字加粗。
- 規劃中加 `is-planned`：空心節點、`text-muted` 文字，並放 `smc-tag smc-tag-quiet` 標示交付階段，例如 Phase 2。
- 滑過時底色換成 `surface-raised`；鍵盤焦點顯示 `focus-ring`。
- 名稱太長會以刪節號截斷，完整名稱放在 `title`；有數量時，`title` 寫出完整說法，例如「8 項已逾期」。
