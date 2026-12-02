# 05: 類型和作業系統的分類

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 04；稽核的那一條等 FEAT-0003 的票 01。

**What to build:** 每個來源對類型和作業系統各有自己的寫法。SMC 用一套代碼：類型十五種、作業系統的家族十一種，對齊 OCSF 1.9.0。一組規則把來源的寫法轉過去，內建的規則認得常見的寫法；轉不了的列出來、有幾筆，平台管理者照著加規則。轉換是整併的時候做的，所以加了規則只要重算，不用重新匯入。

## 不能動的

- 契約：只實作 `listAssetClassificationRules`、`createAssetClassificationRule`、`deleteAssetClassificationRule`、`listUnclassifiedAssetValues`，不改契約。
- 代碼的清單以契約的 `AssetType` 和 `OsFamily` 為準；和 OCSF 的對照在 `docs/standards-map.md`，這張票不加代碼。
- 來源的寫法原樣留在來源紀錄，不在匯入的時候轉。
- 好幾條規則都符合時的先後、內建的規則有哪些，照 `spec.md`〈類型和作業系統的分類〉。內建的規則由 migration 放進去。
- 規則不屬於任何區域。轉不了的寫法只回寫法和筆數，不回是哪幾台資產。
- 比文字用 `core.norm()`（DC-40），不自己做大小寫和全形半形的處理。

## Backend

- [ ] AC-0007-66 內建的規則：migration 之後 `listAssetClassificationRules` 列得出 spec 寫的每一條，`isBuiltIn` 是 `true`；可以依屬性和來源篩選、可以分頁。
- [ ] AC-0007-67 類型：來源寫的是 SMC 的代碼（大小寫不同、全形也算）時，資產的類型就是那個代碼。來源寫的是別的字、沒有規則時，資產沒有類型，「每個來源各說了什麼」裡看得到原本的寫法。
- [ ] AC-0007-68 作業系統：內建的規則各有一個例子轉得對，包含 `Windows Server 2019 Standard`、`Ubuntu 22.04`、`Red Hat Enterprise Linux 9`、`macOS 14`。`Cisco IOS XE 17` 轉成 `other`，不是 `ios`；只寫 `iOS` 才是 `ios`。沒有規則符合時家族是空的，名稱和版本照樣顯示。
- [ ] AC-0007-69 先後：同一段文字，指定來源的規則先於不指定來源的；`equals` 先於 `contains`；文字比較長的先；都一樣時先建立的先。每一條各有一個測試。
- [ ] AC-0007-70 `createAssetClassificationRule`：回 201 和 `ETag`。屬性是 `asset-type` 卻沒給 `assetType`（或給了 `osFamily`），反過來也一樣，回 422 `asset-classification-rule.target-mismatch`；來源不存在回 422 `asset-classification-rule.data-source-not-found`；同一個屬性、來源、比法和文字已經有一條回 409 `asset-classification-rule.exists`。被拒絕的沒有留下資料。
- [ ] AC-0007-71 加了規則之後，受影響的資產在背景重算：原本沒有類型的資產有了類型，`version` 加一；不受影響的資產沒有被改。不用重新匯入。
- [ ] AC-0007-72 `deleteAssetClassificationRule`：回 204，受影響的資產在背景重算，回到刪之前會有的結果。內建的規則回 409 `asset-classification-rule.built-in`；不存在回 404 `asset-classification-rule.not-found`；沒帶 `If-Match` 是 428，版本不符是 412。
- [ ] AC-0007-73 `listUnclassifiedAssetValues`：沒有規則轉得了的寫法，一個來源的一種寫法一項，有還在回報的筆數，筆數多的在前面；可以依屬性和來源篩選。加了規則、重算完之後，那一項不在清單上。
- [ ] AC-0007-74 稽核：新增和刪除各交出一筆，內容是那一條規則。四個操作各有 401 和 403。

## Frontend

- [ ] AC-0007-75 「設定 › 資產分類」：規則的清單，內建的標出來、沒有刪除的按鈕。「轉不了的寫法」照筆數排，每一列旁邊可以直接加規則：屬性、來源和文字先帶好，只要選代碼和比法。新增和刪除只有 `core:admin` 看得到；每個錯誤碼顯示對應的訊息。來源的寫法當成文字顯示。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0007` 的輸出（兩個 repo）。
- AC-0007-75 的截圖。
- 內建規則的完整清單（migration 的那一段），審查的人要對著 spec 看。
