# KeyValueList

詳情頁與側邊面板裡的屬性清單，每個值都能看出從哪裡來。

- 結構：`<dl class="smc-kv">`，每一組是 `<dt>`（`text-muted`）加 `<dd>`（`text-primary`）。兩欄對齊，左欄寬度依最長的標籤。
- 值的旁邊可以放：Identifier、Tag、StatusDot、連結按鈕，以及 `smc-kv-source`（資料來源）。
- 來源與推導：多個來源拼起來的值要寫出來源；由規則推導、還沒人確認的值加 `<span class="smc-tag smc-tag-quiet">推導</span>`，並提供確認的動作。確認後改顯示確認者與時間。
- 沒有值時寫「無資料」並說明原因（例如「CrowdStrike 未安裝」），不要留白或寫「-」。
- 資料過期時，值旁加 StatusDot 注意狀態，例如「延遲 2 小時」。
- 標籤用名詞，最多約 6 個字；一份清單超過 12 項時，分成幾個有標題的區塊。
