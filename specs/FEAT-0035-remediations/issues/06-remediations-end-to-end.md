# 06: 修法和照修法分的任務從頭走到尾

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01 到 04；FEAT-0034 的票 07 以前的每一張（例子接在 FEAT-0033 的後面，3 月 10 日那一步是 FEAT-0034 的）；FEAT-0032 的例子的任務 T1。只動 smc-backend。

**What to build:** 規格〈例子〉寫成測試，放在 `apps/all-in-one`：用契約的操作從 HTTP 打進去，時鐘和背景的工作由測試推。資料是 FEAT-0033 的例子在 1 月 21 日之後的樣子，掃描器的列照這份規格〈例子〉定的版本和檢查。

## 不能動的

- 每一步用契約的操作做，不直接寫資料庫（建資料的那一段除外）；存的表用擁有者的身分讀來比。
- 期望的數字照規格〈例子〉寫死。
- 它不取代各模組自己的測試。
- 測試資料只用保留位址、2099 年的編號和自己編的文字。
- 主要的那個測試不多送掃描的批次：FEAT-0034 的例子用同一條時間線。多送批次的兩條（AC-0035-84、AC-0035-85）是另外的測試。

## Backend

- [ ] AC-0035-80 1 月 26 日，補算之後：修法只有 RM1（`upgrade`、`libexample`、「升級 libexample」）；F2、F12、F5、F6 的修法是它，版本是 2.4.1、2.5.0、2.5.0、2.5.0；另外五筆沒有修法；`core` 多了四個 `finding-changed`，沒有第五個；已經解決的四筆沒有被動到。
- [ ] AC-0035-81 清單和筆數：`hasRemediation` 是 true 四筆、false 五筆，`remediationId` 是 RM1 四筆；`countVulnerabilityFindings` 同樣的條件是 4、5、4。
- [ ] AC-0035-82 `getRemediation` 讀 RM1 的三種讀法（管理者、第三個人、管理者帶機房）和規格的表一樣；三個人的 `solution` 是同一段。
- [ ] AC-0035-83 任務：`listTrackedFindings` 帶 `fixId` 四筆，再帶 `hasTask=false`、`isExcepted=false` 是 F2、F12。試算 F2、F12、F5、F9：T3（修法 RM1，兩筆，標題「升級 libexample」）、T4（弱點 CVE-2099-0009，一筆），跳過 F5（`already-in-task`）。按下去之後 `getTask` 讀 T3 和規格寫的一樣；處理的人讀 T3 一樣、讀 `getRemediation` 是 403；`listTasks` 帶 `subjectId` 是 RM1 只有 T3；T1 沒有變。
- [ ] AC-0035-84 之後同一個修法的發現自己加進去（另外的測試）：甲的下一批裡 C-100 在 web-01 又列出 CVE-2099-0001，12 月 8 日解決的 F1 重新打開；它的修法這時候才有（RM1、2.4.1），它自己加進 T3，T3 是三筆。
- [ ] AC-0035-85 修好了（另外的測試，接上一條）：甲再下一批登入掃了 web-01，C-100 和 C-110 都沒有了（那一批被擋下，放行之後）：F1、F2、F12 解決，T3 自己結束（`no-open-findings`）。第三個人讀 RM1 是 0 筆、0 台、兩個清單是空的，`solution` 還在；管理者讀是 2 筆、1 台（機房的還在）。
- [ ] AC-0035-86 3 月 10 日（主要的測試照 FEAT-0034 的時間線走到這一天）：甲那一批的對應多了 `patchCode`，那一列寫 `PATCH-2099-07`：多一個修法 RM2（`patch`、來源是甲、「安裝 PATCH-2099-07」），F8 重新打開、修法是 RM2、沒有版本。`getRemediation` 讀 RM2 和規格寫的一樣。挑 F8 開任務：T5，標題「安裝 PATCH-2099-07」。FEAT-0034 那一份在這一天的數字（涵蓋、筆數）沒有因為這一份而不同。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0035 smc-backend` 的輸出。
