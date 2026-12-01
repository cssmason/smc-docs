# 01: 發現的處置和清單的兩個條件

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0027 的票 03、05（發現的登記、清單和明細）；FEAT-0022 的票 05（處置寫回發現、那個事件）；FEAT-0025 的票 03（降噪的處置）。只動 smc-backend。

**What to build:** `vuln.finding_detail` 多一欄 `disposition` 和把它填好的 migration；訂閱者 `vuln.finding-disposition`；清單和明細的 `disposition` 改成讀這一欄；`listVulnerabilityFindings` 多 `isExcepted`、`isMuted`；每天對一遍多看這一欄。

## 不能動的

- 處置只有 `exception` 透過 `core` 的入口寫。`vuln` 這一欄是抄的：照 `core.pub_finding` 現在的值，不照事件的內容。
- 三個值和 `core` 一樣：`none`、`excepted`、`muted`。同時有例外和降噪規則蓋著的發現是 `excepted`。
- 操作預設不濾；「預設收起被降噪的」是畫面的事。
- 不替這一欄加索引。

## Backend

- [ ] AC-0033-01 欄位：`vuln.finding_detail.disposition` 是 `NOT NULL`、預設 `none`；新登記的發現是 `none`。直接寫 `disposition = 'other'` 被 `CHECK` 擋下。
- [ ] AC-0033-02 已經在的發現：測試先放三筆（沒有、有例外、被降噪）再跑這一份的 migration，之後三筆的 `disposition` 和 `core.finding` 的一樣。
- [ ] AC-0033-03 訂閱者 `vuln.finding-disposition` 訂 `smc.core.finding-disposition-changed`。例外生效、結束、換成照另一張；被降噪、不再被降噪；先降噪後例外；例外結束之後回到被降噪：每一步之後佇列空了的時候，`vuln.finding_detail.disposition` 等於 `core.pub_finding` 的。
- [ ] AC-0033-04 同一個事件送兩次、兩個事件順序顛倒，結果一樣。值沒有變的時候那一列沒有寫（`version` 不變）。
- [ ] AC-0033-05 一批 500 個事件是整批改的（一句），不是一筆一個交易。
- [ ] AC-0033-06 清單和明細：`listVulnerabilityFindings` 每一筆的 `disposition`、`getVulnerabilityFinding` 的 `disposition` 來自這一欄；明細的 `dispositionRef` 照舊。FEAT-0027 的 AC-0027-53、AC-0027-57、AC-0027-74 照樣通過。
- [ ] AC-0033-07 `isExcepted`：true 只回有例外的；false 回其餘的（沒有的和被降噪的）。
- [ ] AC-0033-08 `isMuted`：true 只回被降噪、而且沒有例外的；false 回其餘的。同時有例外和降噪規則蓋著的那一筆，`isMuted=true` 不回它、`isExcepted=true` 回它。
- [ ] AC-0033-09 兩個條件可以和其他條件、兩種排序、分頁一起用，`totalSize` 跟著；都不帶時和這一份之前一樣。
- [ ] AC-0033-10 每天對一遍：用擁有者的身分把一筆發現的 `disposition` 改成和 `core` 不一樣，對一遍之後對齊，log 一行 WARN（只有數字）；沒有不一樣時不 log。
- [ ] AC-0033-11 範圍：只看得到一個區域的人帶 `isMuted=true` 只回那個區域的。這兩個條件不改權限：401、403 和這一份之前一樣，讀取紀錄照舊留。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0033 smc-backend` 的輸出。
- 清單帶 `isMuted=false`、範圍是一個區域和全部區域時各多久（照量測第 4 段的做法；不是門檻）。
