# 04: 不符合的是哪幾條

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 03。AC-0040-59 另外要 FEAT-0022 的票 05、FEAT-0024 的票 03 和 FEAT-0025 的票 05（例外生效、結果記著例外、被降噪的結果）。只動 smc-backend。

**What to build:** 一筆結果底下，確定不符合和判斷不了的規則，照設備上的順序一頁一頁列出來：每一筆有整條規則、不符合哪幾條檢查、它的發現、有沒有例外。處理的人拿得到完整的清單，挑得出還沒有例外的那幾條。規格〈不符合的是哪幾條〉〈怎麼讀規則、存不符合的〉。

## 不能動的

- 契約：只實作 `listEvaluationResultDeviceRules`；不改契約。
- 從票 03 存的那張表讀，不在讀的時候重新比對。
- 一頁先取那五十列，再照識別碼取它們的規則；不把整份規則集讀出來。
- 規則的內容不進 log、稽核紀錄和讀取紀錄的內容。

## Backend

- [ ] AC-0040-56 列得出來：`fw-edge-01` 的 `GR-FW-104` 那一筆結果：三列，照位置是 `r-105`、`r-108`、`r-109`。每一列的 `rule` 和 `getDeviceRule` 回的那一條一樣，`ruleId` 和 `zoneId` 是它的。`r-105`、`r-109`：`ruleIndexes` 是 `[0]`、`undeterminedRuleIndexes` 是空的、`isUndetermined` 是 false、有 `findingId`。`r-108`：`ruleIndexes` 是空的、`undeterminedRuleIndexes` 是 `[0]`、`isUndetermined` 是 true、沒有 `findingId`。`GR-FW-108` 的那一筆：`r-104`、`r-105` 是 `[0]`，`r-107` 是 `[1]`；`ruleIndex=1` 只有 `r-107`。
- [ ] AC-0040-57 條件：`isUndetermined=false` 只有確定不符合的、`true` 只有只是判斷不了的；`ruleIndex` 只要那一條檢查不符合或判斷不了的；兩個可以一起用。一條規則對第 0 條檢查不符合、對第 1 條判斷不了：`isUndetermined` 是 false，`ruleIndex=1` 列得到它。
- [ ] AC-0040-58 分頁和總筆數：一台 600 條規則都沒有註解的設備、`GR-FW-103` 的那一筆結果，`pageSize=200` 翻三頁：不重複、不漏，照位置排，沒有位置的排最後、照鍵。`totalSize` 是 600，和結果上那一筆證據的 `deviceRuleCount` 一樣。超過一萬列時 `totalSize` 是 10,000、`isTotalSizeCapped` 是 true。帶 `sort` 是 400。
- [ ] AC-0040-59 發現、例外和時間：每一列的 `findingId` 是那條規則在這條控制項的發現。`r-105` 的那一筆有生效的例外時，它那一列有 `exceptionRequestId` 和 `exceptionRateEffect`；`isExcepted=true` 只列它，`isExcepted=false` 列其他的（判斷不了、沒有發現的算沒有例外）。被降噪的有 `muteRuleId`。`firstFoundAt` 是那條規則開始算在這台頭上的時間：重評沒變時不動；改好之後又不符合，是新的時間。只觀察的控制項：列得出來，沒有 `findingId`。
- [ ] AC-0040-60 和結果一致：規則的新一批已經寫進來、還沒重評時，每一列的 `rule` 是新的內容，列的是上一次評出來的那幾條；重評完之後一致。區域改了參數的值、控制項有了新的一版，在這台重評之前，清單和結果上的條數仍然一致。
- [ ] AC-0040-61 空的清單和錯誤：行的檢查的結果、合格的結果、第一次評就是 `parameter-missing` 的結果：200、`items` 是空的、`totalSize` 是 0。原本不合格、後來變成 `rule-set-stale` 的結果：列的還是原本那幾列，每一列的發現還開著。`ruleIndex` 給 20、給 -1：400。結果不存在、不在資料範圍內：404 `evaluation-result.not-found`，兩種的回應一樣。沒登入 401；任務處理人員（沒有 `compliance:read`）403；唯讀的人讀得到。
- [ ] AC-0040-62 範圍和讀取紀錄：呼叫者的範圍裡有那台設備的區域才讀得到；設備換了區域之後，原本區域的人是 404。每讀一頁留一筆讀取紀錄：種類 `device-rule`，帶這一頁每一條的識別碼和區域；空的一頁照 FEAT-0003 的規矩。
- [ ] AC-0040-63 多快：一筆底下有 18,000 列的結果，範圍是全部區域的人讀第一頁、最後一頁、只要判斷不了的第一頁，各不超過 100 毫秒，包含數 `totalSize`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0040 smc-backend` 的輸出。
- 一次量測，只附數字：AC-0040-63 的三頁各多久（量測在 SQL 這一層：一頁 1.1 毫秒以內，範圍是全部區域時 3.7 毫秒以內；帶條件數到一萬零一是 44 毫秒）。
