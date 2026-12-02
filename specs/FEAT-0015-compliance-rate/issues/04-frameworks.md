# 04: 依框架和條文的合規率

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 02、03；FEAT-0012 的票 01、02（框架、條文和對應）。只動 smc-backend。

**What to build:** 合規率可以依框架、依一個框架的條文分；三個合規率的操作、評估結果的清單和它的筆數都可以只看一個框架。這是 MVP-4 第三個出場條件的後一半：合規率可以依框架和區域算出來。

## 不能動的

- 契約：實作 `listComplianceRates` 的 `framework` 和 `requirement` 兩種分法、三個合規率的操作的 `frameworkId` 和 `requirementId`、`listEvaluationResults` 的 `frameworkId`；不改契約。
- 對應不存數字：每一次都拿現在的對應去接存的數字。先照控制項加總，再接對應。
- 一條控制項在一個框架、一條條文裡只算一次，不管它對到底下幾條。
- 框架和條文的名稱是公開的編號和公司自己取的標題；外部標準的條文內容不在這裡，也不在測試資料裡（FEAT-0012）。

## Backend

- [ ] AC-0015-33 依框架：`groupBy` 給 `framework`，對規格〈例子〉得到兩組：框架 A 是合格 4、不合格 2、評估不了 1；框架 B 是合格 0、不合格 1，只觀察的 2、1、1。`key` 是框架的識別碼，有 `code` 和 `name`。合規率低的在前：B、A。沒有任何控制項對到的框架、對到的控制項都沒有結果的框架不列。
- [ ] AC-0015-34 依條文：`groupBy` 給 `requirement`、`frameworkId` 給 A，得到三組：A 那一組是 4、2、1；A.1 是 4、2、1；A.2 是 3、1、0。A 那一組不是底下兩條加起來的 7、3、1：GR-CFG-001 只算一次。`key` 是條文的識別碼，有 `code`；有標題的條文有 `name`。
- [ ] AC-0015-35 依條文一定要給框架：`groupBy` 給 `requirement` 而沒有 `frameworkId`，回 422 `compliance-rate.framework-required`。
- [ ] AC-0015-36 只要這幾組：`groupBy` 給 `requirement`、`frameworkId` 給 A、`requirementId` 給 A.2，只有 A.2 一組。`requirementId` 給 A.2 和 B.1 時還是只有 A.2：B.1 不是框架 A 的。指名的條文沒有任何結果時不列。
- [ ] AC-0015-37 當成條件：`getComplianceRate` 的 `frameworkId` 給 A 得到 4、2、1；`requirementId` 給 A.2 得到 3、1；`requirementId` 給 A 那一組得到 4、2、1（含底下的）。`groupBy` 給 `control`、`requirementId` 給 A.1，是 GR-ACL-001 和 GR-CFG-001 兩組。`frameworkId` 和別的條件是「而且」：框架 A 加 `ruleType` 給 `acl` 得到 1、1、1。不存在的框架、條文什麼都對不到。
- [ ] AC-0015-38 評估結果的清單和筆數：`listEvaluationResults` 的 `frameworkId` 給 B，只有 GR-FW-001 和 GR-CFG-002 的結果，五筆；`countEvaluationResults` 帶同樣的條件，`total` 是 5。加上 `outcome` 給 `fail`、`isObserved` 給 `false` 是 1 筆，等於依框架分時 B 那一組的 `failCount`。
- [ ] AC-0015-39 對應改了：把 GR-FW-001 加到 A.2 之後，下一個請求 A.2 是 3、2，框架 A 是 4、3、1；拿掉之後回到原來的數字。中間不用重評、不用等任何工作。
- [ ] AC-0015-40 退役：退役的框架不會是依框架分的一組；拿它當 `frameworkId` 還是算得出數字。退役的控制項重評之後沒有結果，就不在任何一組裡。
- [ ] AC-0015-41 一個框架在各個區域：`listZoneComplianceRates` 的 `frameworkId` 給 A、`parentZoneId` 給辦公室，三列是辦公室自己 1、0，台北 2、1 和評估不了 1，新竹 1、1；加起來是框架 A 的 4、2、1。`listComplianceRates` 的 `groupBy` 給 `zone`、`frameworkId` 給 A，是同樣的三組。範圍只有新竹的人依框架分，A 是 1、1，B 只有只觀察的合格 1。（MVP-4 的出場條件 ③ 的後一半）

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0015 smc-backend` 的輸出。
- 一次量測，只附數字，從 HTTP 量：資料量照 `d12-setup.sql`（5 個框架、500 條條文、152 筆對應），範圍是 1 個、20 個、100 個、全部區域時，依框架分、依一個框架的 55 條條文分、`listEvaluationResults` 帶 `frameworkId` 的第一頁各多久。最後一個規格沒有量過；它帶著「這幾條控制項」的條件順著嚴重度的索引走，只對到一兩條控制項的框架會慢，慢的話停下來說明。
