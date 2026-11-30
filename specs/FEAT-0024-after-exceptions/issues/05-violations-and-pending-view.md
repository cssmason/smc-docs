# 05: 違規上的例外；給任務讀的「申請中」

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0020 的票 03、04（違規和發現）；FEAT-0022 的票 02、04（指名的發現、送出）。只動 smc-backend。

**What to build:** `connectivity.violation` 多 `exception_request_id`、訂閱者 `connectivity.finding-dispositions`、違規的清單和明細多的欄位、`isExcepted`、每一對區域多 `exceptedViolationCount`。`exception.pub_pending_named_finding`（放在 `exception` 的資料夾）。

## 不能動的

- 例外不改違規：它還是違規，狀態、位置、超出的服務都不動；矩陣比對的結果不看例外。
- `connectivity` 不讀 `exception` 的表：只認 `core.pub_finding`。
- `exception.pub_pending_named_finding` 只有三欄，只授權給 `workflow`。

## Backend

- [ ] AC-0024-38 標記：V1 的處置變成 `excepted` 之後，`listMatrixViolations` 和 `getMatrixViolation` 的 V1 有 `exceptionRequestId`；`state`、`basis`、位置、`excessServices`、`findingId` 都沒變；那一條規則的比對結果還是 `violating`。處置回到 `none`：欄位沒有了。換成照另一張：換成那一張。
- [ ] AC-0024-39 篩選和筆數：`isExcepted=true` 只回 V1；`false` 回其餘的，包含矩陣只觀察時沒有發現的違規。`countMatrixViolations` 帶同樣的條件數字等於清單的總筆數；小工具 `matrix-violations` 的數字不因為例外而變。
- [ ] AC-0024-40 每一對區域：`summarizeZoneMatrixViolations` 問 [外面、對外服務區、內網] 對 [同樣三個]：內網 → 內網那一格 `violationCount` 1、`exceptedViolationCount` 1；外面 → 對外服務區、外面 → 內網各是 1 和 0（FEAT-0020 的另外兩筆違規沒有例外）。資料範圍只有機房的人看到內網 → 內網那一格是 1 和 1（V1 歸在機房）；資料範圍只有台北的人那一格兩個數字都是 0。
- [ ] AC-0024-41 違規不見了：V1 的規則被改掉、違規解決：那一列照 FEAT-0020 處理，欄位跟著沒有。矩陣改回只觀察（發現都解決）：所有違規的 `exceptionRequestId` 都沒有了。
- [ ] AC-0024-42 訂閱者重做不出錯：同一個事件送兩次、順序顛倒、失敗重來，結果一樣。發現是 `compliance` 的：這個訂閱者什麼都不做。
- [ ] AC-0024-43 `exception.pub_pending_named_finding`：在等和被退回、範圍是指名發現的申請，一筆發現一列（申請的識別碼、發現的識別碼、送出的時刻）。草稿、生效中、駁回、收回的不在裡面；範圍是資產、區域、一對區域、整條控制項的不在裡面。申請被核准的那一筆交易結束之後，它的列就不在了。
- [ ] AC-0024-44 誰讀得到那個 view：`workflow` 的帳號讀得到，而且不管 `app.zones` 是什麼都讀得到全部（它自己先濾發現）；`compliance`、`connectivity` 的帳號讀不到；`workflow` 的帳號讀不到 `exception.request` 和 `exception.scope_finding` 這兩張表。
- [ ] AC-0024-45 誰能讀、量：帶 `isExcepted` 的違規清單和筆數沒登入 401、沒有 `connectivity:read` 403。五千筆違規的發現同時變成有例外，訂閱者追上要多久，附在票上。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0024 smc-backend` 的輸出；AC-0024-45 的數字和機器。
