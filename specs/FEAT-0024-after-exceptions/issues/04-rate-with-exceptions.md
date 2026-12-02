# 04: 計入例外的合規率

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03；FEAT-0015 的票 01 到 05（彙總表、觸發器、三個比率操作、快照）。只動 smc-backend。

**What to build:** 彙總表多三欄、觸發器的函數和每天重數的函數跟著改；`ComplianceCounts` 多三個數字；`compliance-rate` 的快照多兩種 `part`。跨模組的那一個測試（規格〈例子〉的時間表）在這一張，等票 01、02、03、05 都做完再寫。

## 不能動的

- 原始的合規率一個數字都不變：`passCount`、`failCount` 的算法和 FEAT-0015 一樣。
- 彙總表只由觸發器寫；`compliance` 的帳號對它只有讀的權限。
- 觸發器的函數是 `SECURITY DEFINER`：改它要過 harness 的那個檢查，由使用者 commit。
- 操作只給筆數，百分比由畫面算。

## Backend

- [ ] AC-0024-28 三個數字：規格〈例子〉12 月 10 日那一天，資料範圍是全部的人 `getComplianceRate`：`passCount` 4、`failCount` 4、`exceptedCompliantCount` 1、`exceptedExcludedCount` 1、`exceptedOtherCount` 1；`errorCount` 和只觀察的三個數字和沒有例外時一樣。
- [ ] AC-0024-29 分開看：同一天 `listZoneComplianceRates`：台北 2、2、當作合格 1；新竹 1、1、仍然不合格 1；辦公室自己的 1、1、不算 1；辦公室含下層 4、4 和三個 1。`listComplianceRates` 依控制項、類型、嚴重度、框架分，每一類的三個數字加起來等於那一類有例外的不合格筆數。
- [ ] AC-0024-30 每一種類型的效果：一筆不合格的結果，分別被補償控制、誤判、風險接受、等待維護、無修補的例外蓋住（各做一次）：`exceptedCompliantCount`、`exceptedExcludedCount`、`exceptedOtherCount` 各多 1 的那一個，就是 `listExceptionKinds` 寫的 `rateEffect` 對到的那一個（`compliant`、`excluded`、`none`）；`passCount` 和 `failCount` 五次都沒變。（MVP-6 的出場條件 ④）
- [ ] AC-0024-31 跟著變：甲結束（12 月 15 日）之後 `exceptedCompliantCount` 是 0；乙被撤銷之後 `exceptedOtherCount` 是 0；F3 解決（1 月 2 日）之後 `passCount` 5、`failCount` 3、三個數字都是 0。每一步之後彙總表存的和直接數結果表的一樣。
- [ ] AC-0024-32 和清單對得起來：三個數字加起來等於 `listEvaluationResults` 帶 `outcome=fail`、`isObserved=false`、`isExcepted=true` 的總筆數，帶任何一組 FEAT-0015 的條件都一樣。
- [ ] AC-0024-33 範圍：資料範圍只有台北的人看到的是台北那一列的數字；範圍外的區域的例外不算進他的數字。
- [ ] AC-0024-34 觸發器和重數：`rate_effect` 從空的變成 `compliant`、從 `compliant` 變成 `none`、變回空的，每一次彙總表都對；換區域的設備帶著它的例外一起搬到新的區域那一列。每天重數的函數數出來的三欄和觸發器維護的一樣；故意把彙總表改錯，重數之後改正並寫一筆 ERROR 的 log。`compliance` 的帳號直接改這三欄被拒絕。
- [ ] AC-0024-35 放進去的那一刻：migration 在已經有結果、而且有幾筆結果的發現已經有例外的資料庫上跑：跑完三欄就是對的（先把現有的處置讀進結果，再加總），中間寫進來的結果沒有漏。
- [ ] AC-0024-36 快照：`compliance` 給 `MetricSource` 的 `compliance-rate` 多兩種 `part`：`excepted-compliant`、`excepted-excluded`，每個區域、每一組分類各一個值；依框架的那一份也有。沒有例外的區域不多存列。
- [ ] AC-0024-37 整張時間表：規格〈例子〉從 12 月 1 日走到 3 月 16 日，每一天做那一天的事（真的走 `exception` 的申請、核准、結束、到期），等訂閱者追上，然後看：每一張任務和每一筆發現在任務這一邊的樣子、兩個合規率、每一筆結果和違規上的標記，都是表上寫的。放在 `apps/all-in-one`。（MVP-6 的出場條件 ③、④）

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0024 smc-backend` 的輸出；觸發器多三欄之後，FEAT-0015 量的「結果變了的那一台多付多少」重量一次。
