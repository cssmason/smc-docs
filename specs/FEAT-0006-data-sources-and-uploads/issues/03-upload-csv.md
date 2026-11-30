# 03: 上傳 CSV：先預覽，確認了才寫

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 02；平台的前置工作第 3 項（202 的回應）。讀取紀錄的那一條等 FEAT-0003 的票 04；畫面另外等 FEAT-0004 的票 02 和這份規格的票 01（來源的面板）。

**What to build:** 沒有自動來源的資料，平台管理者整理成 CSV 上傳。選一個來源、上傳檔案，系統先讀完、對應完，停在那裡給人看：會新增幾筆、改幾筆、幾筆被拒絕、對應之後長什麼樣子。按了「寫入」才真的寫，按「取消」就什麼都不留。檔案有問題時說得出是哪裡不對。

## 不能動的

- 契約：只實作 `createIngestUpload`、`getIngestRunPreview`、`listIngestRejects`、`releaseIngestRun`、`cancelIngestRun`。
- 只收 CSV，規則照 `spec.md`〈上傳檔案〉。不收試算表檔和壓縮檔，也不要猜編碼。
- 檔案的內容一律是文字：不解讀、不清洗、不轉義後再存；顯示時當成文字。
- 上傳的批次一定先擋下（原因 `preview`），沒有「直接寫入」的捷徑。
- 預覽和被拒絕的資料不寫進瀏覽器的儲存，也不進 log。

## Backend

- [ ] AC-0006-26 `createIngestUpload` 回 202 和一個 `receiving` 的批次，`startedBy` 是呼叫的人。之後批次變成 `held`，原因有 `preview`；這時來源紀錄還沒有變。
- [ ] AC-0006-27 來源不是用上傳的回 422 `ingest-upload.delivery-not-upload`；內建的來源回 409 `data-source.built-in`；來源不存在回 404 `data-source.not-found`。三種都沒有開出批次。
- [ ] AC-0006-28 CSV 讀得對：開頭有 BOM、引號裡有逗號和換行、欄位的順序和對應寫的不同、多出沒有對應的欄位，筆數和內容都正確；多出來的欄位留在原樣裡。
- [ ] AC-0006-29 檔案的問題記在批次上：讀不成 CSV（不是 UTF-8、引號不成對、沒有第一列）是 `failed`、`not-csv`；檔案裡沒有對應寫的那一欄是 `header-mismatch`；只有第一列是 `empty`。三種都什麼都沒寫。
- [ ] AC-0006-30 同一個檔案裡同一個鍵出現兩次：後面那一列被拒絕，原因 `invalid-format`，`detail` 說和第幾列重複。
- [ ] AC-0006-31 內容一律是文字：以 `=`、`+`、`-`、`@` 開頭的值，原樣和對應後的值都和檔案裡一模一樣。
- [ ] AC-0006-32 `getIngestRunPreview` 回會新增、修改、沒變、不再回報、被拒絕的筆數，和前 50 筆對應的結果。批次不是擋下的狀態回 409 `ingest-run.not-held`；不存在回 404。
- [ ] AC-0006-33 `releaseIngestRun` 回 202，批次往下寫，最後的筆數和預覽說的一樣。`cancelIngestRun` 之後批次是 `cancelled`，什麼都沒寫。已經在寫或已經結束的批次：放行回 409 `ingest-run.not-held`，取消回 409 `ingest-run.not-cancellable`。
- [ ] AC-0006-34 `listIngestRejects` 照送來的順序，可以分頁；每一筆有第幾筆、原因、哪個欄位、原樣。
- [ ] AC-0006-35 稽核：上傳、放行、取消各交出一筆（誰、哪個來源、哪一批）。五個操作各有沒登入的 401 和沒有權限的 403。

## Frontend

- [ ] AC-0006-36 從來源的面板上傳：選檔案、可以勾「這是完整清單」；送出後到那一批的明細，每隔幾秒重新取一次，到它被擋下或結束為止。
- [ ] AC-0006-37 擋下的批次顯示預覽：五個數字和前 50 筆對應的結果。「寫入」和「取消」各要先確認；寫完顯示最後的筆數。
- [ ] AC-0006-38 每一種失敗的原因顯示成一句看得懂的話（`not-csv`、`header-mismatch`、`empty`、`over-limit`、`too-many-rejects`、`timed-out`），不認得的原因顯示通用的訊息。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0006` 的輸出（兩個 repo）。
- AC-0006-37、AC-0006-38 的截圖：預覽、寫完、失敗各一張。
