# 撰寫契約

- 機械式規則寫在 `.spectral.yaml`，由 `scripts/check.sh` 檢查。
- 契約一個部署單位一份：`contracts/openapi/console-api.yaml`（Console）和 `portal-api.yaml`（Portal）。模組用 tag 區分，tag 名稱就是模組名稱。不要建立其他檔名：code repo 只由這兩份產生程式碼，`scripts/check.sh` 會擋下其他檔名。
- operationId 以動詞開頭，例如 `approveExceptionRequest`。
- 命名、狀態碼、錯誤 `code`、分頁、排序、篩選、資料格式、並行修改和相容性照 `contracts/conventions.md`，每條規則有編號（`API-01` 起）。寫契約之前先讀；遇到它沒寫到的情況，停下來問，補進去之後再寫契約。
- 回傳多筆的操作以 `list` 開頭，用游標分頁：選填的 `pageSize`（最小 1，上限不超過 200，寫明預設值）和 `pageToken`，回應是 `{ items, nextPageToken, totalSize, isTotalSizeCapped }`。`nextPageToken` 選填，其餘必填；`totalSize` 是整數，`minimum: 0`、`maximum: 10000`（API-35）。
- 錯誤回應用 `Problem`，帶穩定的 `code`，前端依 `code` 顯示訊息。平台已經回的 `code`（沒登入、沒權限、格式不合等）列在 `contracts/conventions.md`，不要重新定義。
- 操作會回的 `code` 寫在它的 `description` 裡，並列出那個狀態碼；操作列的 404、409、422 都要寫出是哪一個 `code`（找不到時是那種資源的 `not-found`，API-24），不要只寫「和 createXxx 一樣」；`errors` 裡的 `code` 不列，寫「見 FEAT-xxxx 的規格」（API-28）。`description` 裡寫成 `a.b` 的只有 `code`：欄位的路徑、檔名不要這樣寫。全部的 `code` 在 `contracts/CODES.md`（算出來的，不手改）；改了契約、規格的表或票之後執行 `node scripts/check-codes.mjs --write`，`scripts/check.sh` 會比對契約、規格和票三邊。
- 請求的 body 和它裡面巢狀的物件都寫 `additionalProperties: false`，帶了沒列的欄位後端會回 400 `request.unknown-field`；回應的 schema 不寫。請求和回應不共用同一個 schema。
- 別人定的格式（第三方的 webhook、廠商匯出的資料、收集器轉送的原始紀錄）整包收：用 `$ref` 引用 `components.schemas.RawJson`（`type: object`、`x-smc-raw: true`，不列欄位，也不寫 `additionalProperties`），可以是 body 的一個欄位或整個 body。不列欄位的物件只有這一種寫法，SMC 自己定的格式不能用它（API-48）。
- query 的參數只有單一的值和值的陣列，後端只收契約列出的，多帶了回 400 `request.unknown-parameter`。多個值寫成陣列，不寫 `style` 和 `explode`：用戶端重複同一個參數，一個值就是一筆，逗號不拆。`sort` 寫成一個字串（API-34、API-36、API-38）。
- 請求裡的列舉寫 `enum`，參數的列舉要引用 `components.schemas` 裡的 schema，不直接寫在參數上；回應裡的列舉寫 `x-extensible-enum`，之後才能加值（API-43）。
- 不相容的變更分三步：先加新的，前端改用，再刪舊的。第三步由人以 `SMC_ALLOW_BREAKING=1` 放行。刪掉請求的欄位或 query 參數也算不相容：先標 `deprecated: true` 留著，確定沒有用戶端還在送才刪（API-61）。
