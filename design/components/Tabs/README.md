# Tabs

同一個物件（例如一台資產）在頁面內的分頁，用來取代側邊欄的第四層。

- 結構：`<div class="smc-tabs" role="tablist" aria-label="…">`，每個分頁是 `<button class="smc-tab" role="tab">`，目前分頁 `aria-selected="true"`，並用 `aria-controls` 對應 `role="tabpanel"` 的內容。
- 目前分頁的底線用 `accent`，文字加粗；其餘用 `text-secondary`。
- 分頁可以帶 CountBadge，例如「弱點 12」；有逾期或失敗時用 danger。
- 分頁名稱用名詞、兩到四個字；最多 7 個，太多時表示這頁要拆開。
- 目前分頁要反映在網址上，重新整理或分享連結時停在同一個分頁。
- 鍵盤：左右方向鍵移動、Enter 或空白鍵切換。
