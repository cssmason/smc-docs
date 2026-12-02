# 01: 登錄資料來源，看它新不新鮮

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 平台的前置工作第 2 項（PATCH 裡的 `null`），見 `spec.md`〈平台要先做的事〉；稽核的那一條等 FEAT-0003 的票 01（做出來之前對著介面寫）；畫面另外等 FEAT-0004 的票 02（Console 的外殼）。

**What to build:** 平台管理者在「設定 › 資料來源」登錄每一個送資料給 SMC 的系統：它是什麼種類、誰負責、用哪個連接器、預期多久更新一次。之後每一筆收進來的資料都說得出是哪個來源給的；沒有登錄或停用的來源，資料不收。清單上看得到每個來源最後一次成功是什麼時候、是不是過期了。

## 不能動的

- 契約：只實作 `listConnectors`、`listDataSources`、`createDataSource`、`getDataSource`、`updateDataSource`，不改契約。
- 代碼、種類、連接器、送資料的方式登錄之後不能改。內建的來源 `manual` 不能改。
- 過期是讀的時候算的，不存成欄位，也不靠排程去翻。
- 連接器的清單來自程式裡實作了連接器介面的那些，不存在資料表。這張票做完時清單可以是空的：介面在票 02。

## Backend

- [ ] AC-0006-01 `createDataSource` 回 201 和 `ETag`。代碼重複回 409 `data-source.code-taken`；連接器不存在回 422 `data-source.connector-not-found`；連接器不收這種送法回 422 `data-source.delivery-not-supported`。三種都沒有留下資料。
- [ ] AC-0006-02 設定的檢查：送法是上傳時，連接器必要的欄位沒有對到、或對到連接器沒有的欄位，回 422 `data-source.mapping-invalid`；預期的間隔不是合法的時間長度回 422 `data-source.settings-invalid`。
- [ ] AC-0006-03 `listDataSources` 照名稱排，可以依過期、停用篩選，可以分頁；`getDataSource` 回一個並帶 `ETag`；不存在回 404 `data-source.not-found`。
- [ ] AC-0006-04 `updateDataSource` 帶 `If-Match`：改得了名稱、廠商、產品、負責單位、間隔、對應、保護門檻、停用和啟用；版本不符 412，沒帶 428。帶 `null` 清得掉負責單位和間隔。代碼、種類、連接器、送法不在契約的欄位裡，帶了回 400。
- [ ] AC-0006-05 內建的來源 `manual` 在清單裡，`isBuiltIn` 是 `true`；改它回 409 `data-source.built-in`。
- [ ] AC-0006-06 新不新鮮：有間隔的來源，最後一次算成功的批次結束超過間隔就是過期，還沒超過不是；從來沒有成功過的從登錄的時間起算；沒有間隔的永遠不是；停用的不是。`partial` 算成功，`failed` 和 `cancelled` 不算。（MVP-2 的出場條件 ③）
- [ ] AC-0006-07 `listConnectors` 回這一版有的連接器：代碼、名稱、版本、產生哪一種實體的紀錄、收哪些送法、可以對應的欄位和哪些是必要的。
- [ ] AC-0006-08 `core.pub_data_source`：別的模組的帳號讀得到來源的識別碼、代碼、名稱、種類、是不是過期；讀不到 `core.data_source` 這張表。
- [ ] AC-0006-09 稽核：`createDataSource` 交出一筆；`updateDataSource` 交出有變動的欄位的改前和改後；被拒絕的不交出。
- [ ] AC-0006-10 五個操作各有沒登入的 401 和沒有權限的 403。

## Frontend

- [ ] AC-0006-11 「設定 › 資料來源」：清單（名稱、種類、負責單位、最後一次成功的時間），過期和停用各有標示；沒有 `core:admin` 的人看不到登錄和修改的按鈕。點一個來源從右邊開面板。
- [ ] AC-0006-12 登錄和修改：選了連接器才出現它的欄位讓人對應，必要的標出來；每個錯誤碼顯示對應的訊息；版本不符時提示重新載入，填的內容還在。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0006` 的輸出（兩個 repo）。
- AC-0006-11、AC-0006-12 的截圖：清單裡要有過期和停用的來源各一個。
