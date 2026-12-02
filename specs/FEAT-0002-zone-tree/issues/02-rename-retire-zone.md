# 02: 改名、改環境、停用和恢復區域

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；平台的前置工作第 2 項（`If-Match`）。

**What to build:** 平台管理者可以改區域的名稱和環境，把不用的區域停用，停錯了可以恢復。兩個人同時改同一個區域時，後存的人會被提醒。停用的區域留在樹上，掛在它上面的資料和資料範圍都不受影響。

## 不能動的

- 契約：只實作 `updateZone`、`retireZone`、`reactivateZone`。代碼、上層、對外或內網不能改（搬移是另一份規格）。
- 412 和 428 由平台回，功能不自己產生。
- 不做刪除。

## Backend

- [ ] AC-0002-17 `updateZone` 改名稱、改環境：回 200、改好的區域和新的 `ETag`；只改帶了的欄位。
- [ ] AC-0002-18 `updateZone` 沒帶 `If-Match` 回 428，版本不符回 412，兩種都沒有改到資料。
- [ ] AC-0002-19 環境改成不是雲端時，`cloudProvider` 一起清掉；不是雲端卻帶 `cloudProvider` 回 422 `zone.cloud-provider-not-allowed`。
- [ ] AC-0002-20 `retireZone`：區域變成停用，仍然在 `listZones` 裡，指派在它上面的人照樣看得到它；底下還有啟用中的區域時回 409 `zone.has-active-children`；已經停用的再停用一次回 200，不多一筆稽核。
- [ ] AC-0002-21 `reactivateZone`：停用的區域變回啟用；上層還停用著時回 409 `zone.parent-retired`；啟用中的再恢復一次回 200。
- [ ] AC-0002-22 停用的區域底下不能新增區域：`createZone` 回 409 `zone.parent-retired`，沒有留下資料。
- [ ] AC-0002-23 三個操作各有 401、403，以及不存在的區域 404 `zone.not-found`。
- [ ] AC-0002-24 稽核：`updateZone` 交出的那一筆帶有變動的欄位的改前和改後；`retireZone`、`reactivateZone` 各交出一筆。（MVP-1 的出場條件 ②）

## Frontend

- [ ] AC-0002-25 區域的面板可以編輯名稱和環境；存檔時帶上讀到的版本；收到 412 時提示「別人剛改過」並重新載入。
- [ ] AC-0002-26 停用和恢復要先確認（`design/patterns.md`〈高影響操作〉）；停用的區域在樹上看得出來；409 的兩個 `code` 顯示對應的訊息。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0002` 的輸出。
- AC-0002-25（含 412 的提示）、AC-0002-26 的截圖。
