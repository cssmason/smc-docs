# 01: 掃描結果的連接器和一列怎麼讀

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0006 的票 01、02、03（資料來源、批次的那條路、上傳）；FEAT-0013 的票 01（收到時的處理）。只動 smc-backend。

**What to build:** 連接器 `vulnerability-scan`：可以對應的欄位、怎麼把一列變成欄位或說出拒絕的原因、收到時的處理；`vuln.scan_source_record` 這張表和寫入的一側把這一批的列存成來源紀錄。對到資產在票 02，登記成發現在票 03：這一張做完，來源紀錄存得進去、預覽數得出不算發現的列。

## 不能動的

- 連接器是純的轉換，不碰資料庫（FEAT-0006）。
- 掃描器的文字只當文字；測試資料用自己編的字和 2099 年的假編號，位址只用保留的範圍。
- 檔案裡沒有對應到的欄位不留。
- 只給人看的欄位超過長度是截掉，不是拒絕。

## Backend

- [ ] AC-0027-01 連接器登記：`listConnectors` 有 `vulnerability-scan`：產生的是掃描結果的來源紀錄、只收上傳、可以對應的欄位是規格〈掃描結果怎麼進來〉的二十二個，必要的是 `hostKey` 和 `scannedAt`。種類是 `vulnerability-scan` 的來源選得到它；沒有對應必要欄位的來源登錄不了（`data-source.mapping-invalid`）。
- [ ] AC-0027-02 一列讀成欄位（單元測試）：例子的第 1 列讀出主機的鍵、檢查編號、兩個公開編號、嚴重度高、位置的元件；公開編號寫成 ` cve-2099-0001 ;CVE-2099-0002;CVE-2099-0001` 讀成兩個、都是大寫。
- [ ] AC-0027-03 嚴重度和狀態（單元測試）：`Critical`、`HIGH`、`moderate`、`low` 各讀成四級之一；`info`、`informational`、`none` 是資訊性的；`5`、`urgent` 被拒絕（`invalid-format`，`detail` 寫 `severity`）。狀態 `open`、`active`、`new`、`reopened`、`vulnerable`、空的是還在；`fixed`、`resolved`、`closed`、`remediated` 是修好了；`pending` 被拒絕。
- [ ] AC-0027-04 分類和是或不是（單元測試）：`vulnerability` 是軟體的弱點；`misconfiguration`、`configuration`、`compliance` 是錯誤的設定；沒有對應是軟體的弱點；`other` 被拒絕。`isAuthenticated` 照 FEAT-0019 的那一組字，不認得的字被拒絕，沒有對應時是不是。
- [ ] AC-0027-05 位置和鍵（單元測試）：`TCP` 和 `tcp`、全形和半形的元件名稱是同一個位置；路徑 `/opt/App` 和 `/opt/app` 是兩個；四欄都沒有也是一個位置。來源自己的鍵是主機的鍵、檢查編號、位置：同一台、同一個檢查、不同的埠是兩筆。
- [ ] AC-0027-06 被拒絕的列：沒有 `hostKey`、沒有 `scannedAt`、有檢查編號而沒有 `title` 或 `severity`：`missing-field`。`scannedAt` 不是時間、`port` 是 70000 或 `abc`、`hostAddress` 是 `not-an-address`、公開編號是 `CVE-99-1`：`invalid-format`。`hostKey` 256 個字、`checkCode` 101 個字、51 個公開編號：`over-limit`。每一種的 `detail` 寫的是欄位的名稱，沒有內容。
- [ ] AC-0027-07 截掉的四欄：`title` 301 個字存成 300 個；`solution` 4,001、`description` 8,001、`fixedVersion` 101 個字各截到上限；那一列沒有被拒絕。
- [ ] AC-0027-08 只說「這台掃過了」的列：沒有檢查編號的列不產生來源紀錄，`title`、`severity` 可以沒有；它不算被拒絕，也不算資訊性的。
- [ ] AC-0027-09 資訊性的列：例子的第 4 列不產生來源紀錄；預覽的 `nonFindingCount` 是 1。它不算被拒絕，不影響「被拒絕的太多」的門檻。
- [ ] AC-0027-10 同一個檔案裡重複：同一台、同一個檢查、同一個位置出現兩次，後面那一列被拒絕（`invalid-format`，`detail` 說和第幾列重複）。
- [ ] AC-0027-11 收到時的處理：檔案多了一欄沒有對應的 `credential`，暫存和來源紀錄的原樣裡都沒有它。同一個來源、同一台主機已經有 12 月 8 日的結果，再傳 12 月 1 日的那幾列：被拒絕（`invalid-format`，`detail` 寫 `scannedAt` 比現有的舊）；同樣是 12 月 8 日的可以再傳。整份都是舊的：被拒絕的超過門檻，整批失敗、什麼都沒寫。
- [ ] AC-0027-12 存成來源紀錄：例子甲的第一批放行之後，`vuln.scan_source_record` 有五筆（第 1、2、3、5、7 列），來源欄位照 DC-113；第 1 列那一筆的 `weakness_codes` 有兩個編號。同一個檔案再傳一次：沒有多的列，內容沒變的那幾筆 `updated_at` 和 `version` 不動（DC-115）。`raw` 裡沒有 `scannedAt`、`isAuthenticated` 和主機的那五欄：下一次掃描的檔案只有 `scannedAt` 和主機的位址不一樣時，每一筆也算沒變，`source_updated_at` 是新的 `scannedAt`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0027 smc-backend` 的輸出。
