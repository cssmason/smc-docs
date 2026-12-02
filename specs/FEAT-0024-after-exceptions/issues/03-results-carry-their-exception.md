# 03: 評估結果記著它的例外

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0013 的票 04（評估結果和發現）；FEAT-0022 的票 05（`core` 的處置和事件）。只動 smc-backend。

**What to build:** `compliance.evaluation_result` 多 `exception_request_id`、`rate_effect`；訂閱者 `compliance.finding-dispositions`；`listEvaluationResults`、`getEvaluationResult` 多的兩個欄位；`isExcepted` 這個條件（清單和筆數）。

## 不能動的

- 例外不改結果：`outcome` 還是 `fail`，證據、控制項的版本都不動。
- `compliance` 不讀 `exception` 的任何東西：只認 `core.pub_finding`。
- 這一張的測試不靠 `exception`：直接用 `core` 的入口改處置。

## Backend

- [ ] AC-0024-21 標記：F1 的處置變成 `excepted`、效果 `compliant` 之後，`listEvaluationResults` 和 `getEvaluationResult` 的那一筆（sw-02 對 GR-CFG-001）：`outcome` 還是 `fail`、`findingId` 還在、`exceptionRequestId` 是那一張、`exceptionRateEffect` 是 `compliant`；證據、`evaluatedAt`、`outcomeChangedAt` 都沒變。
- [ ] AC-0024-22 三種效果：效果是 `excluded`、`none` 的各一筆，`exceptionRateEffect` 是那個值。處置回到 `none`：兩個欄位沒有了。換成照另一張、效果不一樣：兩個欄位都換。
- [ ] AC-0024-23 結果變成合格：有例外的那一筆結果重新評估合格了：`findingId`、`exceptionRequestId`、`exceptionRateEffect` 在同一筆交易裡都沒有了。之後又不合格、發現又出現（還被例外蓋著）：訂閱者追上之後兩個欄位回來。
- [ ] AC-0024-24 篩選：`isExcepted=true` 只回有例外的結果；`false` 回其餘的，包含合格的。`outcome=fail`、`isObserved=false`、`isExcepted=false` 是不合格、沒有例外的。`countEvaluationResults` 帶同樣的條件數字等於清單的總筆數。
- [ ] AC-0024-25 不會有例外的：只觀察的控制項的不合格、評估不了的結果、合格的結果，兩個欄位一定沒有；資料庫這一層：`rate_effect` 在沒有 `finding_id` 的列上寫不進去。
- [ ] AC-0024-26 訂閱者重做不出錯：同一個事件送兩次、順序顛倒、處理到一半失敗重來，結果一樣。發現是 `connectivity` 的：這個訂閱者什麼都不做。沒有給範圍時什麼都讀不到。
- [ ] AC-0024-27 誰能讀、量：帶 `isExcepted` 的清單和筆數沒登入 401、沒有 `compliance:read` 403；資料範圍只有台北的人只看得到台北的結果和它們的標記。結果表多一個索引之後，FEAT-0013 那張清單四種範圍的數字重量一次附在票上；五千筆發現同時變成有例外，訂閱者追上要多久。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0024 smc-backend` 的輸出；AC-0024-27 的數字和機器。
