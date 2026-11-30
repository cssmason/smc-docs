# 02: 合規率和依一種分類的合規率

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01。只動 smc-backend。

**What to build:** 兩個操作。`getComplianceRate` 回呼叫者看得到的結果裡，合格、不合格各幾筆，和不算進去的那四個數。`listComplianceRates` 把同一批結果依區域、控制項、類型或嚴重度分開，每一組各回六個數字，合規率低的排前面。依框架和條文分在票 04。

## 不能動的

- 契約：只實作 `getComplianceRate` 和 `listComplianceRates`；不改契約。
- 數字從 `compliance.evaluation_result_facet` 算，不數結果表。
- 回的是筆數，不回百分比。排序比的是分數，不是算出來的小數。
- 讀存的數字時不關 bitmap scan（`spec.md`〈資料〉）。
- 不留稽核紀錄和讀取紀錄。

## Backend

- [ ] AC-0015-10 整體：資料範圍是全部區域的人對規格〈例子〉`getComplianceRate`，`counts` 是合格 4、不合格 3、評估不了 1，只觀察的合格 2、會不合格 1、評估不了 1。
- [ ] AC-0015-11 不算進去的不影響前兩個數：多一筆評估不了的結果、多一筆只觀察的不合格，`passCount` 和 `failCount` 都不變，變的是對應的那一個數。一個什麼結果都沒有的範圍，六個數字都是 0，不是錯誤。
- [ ] AC-0015-12 資料範圍：範圍只有新竹的人得到合格 1、不合格 1、只觀察的合格 1；沒有任何區域的人六個都是 0、`hasAny` 是 `false`。兩個人同一個請求，數字不同。範圍被收回之後的下一個請求就照新的範圍算。
- [ ] AC-0015-13 九個條件各自有效，彼此是「而且」：`controlId` 給 GR-CFG-001 得到 3、1；`ruleType` 給 `acl` 得到 1、1 和評估不了 1；`severity` 給 `high` 得到 3、2；`severity` 給 `high` 加 `ruleType` 給 `fw` 得到 0、1。同一個條件給兩個值是「或」：`ruleType` 給 `acl` 和 `fw` 得到 1、2。不存在的控制項、區域：六個都是 0，狀態碼 200。
- [ ] AC-0015-14 區域的兩種條件：`zoneId` 給辦公室只算它自己的設備，得到 1、1；`withinZoneId` 給辦公室含底下的，得到 4、3。`zoneEnvironment` 和 `zoneCloudProvider` 照 API-39。資料範圍外的區域什麼都對不到。
- [ ] AC-0015-15 `hasAny`：請求指的區域裡看得到任何一筆結果就是 `true`，就算其他條件讓六個數字都是 0（例如 `severity` 給 `low`）。指的區域裡一筆都沒有時是 `false`。
- [ ] AC-0015-16 `sources` 和 `countedAt`：`sources` 數的是在用、連接器產生的是設定快照的來源：幾個、幾個過期、最久沒更新的那一個最後一次成功的時間；產生資產的來源不算。沒有任何一個成功過時不帶那個時間。`countedAt` 是資料庫的時間。
- [ ] AC-0015-17 依一種分類：`listComplianceRates` 的 `groupBy` 給 `zone`、`control`、`rule-type`、`severity`，每一組的六個數字和〈例子〉那張表一樣。`zone` 的 `key` 是區域的識別碼、有 `name`；`control` 的 `key` 是控制項的識別碼，有 `code`、`name`、`ruleType`、`severity`；另外兩種的 `key` 是代碼。同樣的九個條件在這裡一樣有效：`groupBy` 給 `control` 加 `zoneId` 給新竹，只有三組。
- [ ] AC-0015-18 哪些組會列：至少有一筆看得到的結果的組才列。只有只觀察的結果的組（GR-CFG-002、嚴重度「中」）有列，六個數字裡前三個是 0。範圍只有新竹的人依區域分只有新竹一組。沒有任何結果時 `items` 是空的、`totalSize` 是 0。
- [ ] AC-0015-19 排序：不給 `sort` 時合規率低的在前，沒有合規率的排最後：依控制項是 GR-FW-001、GR-ACL-001、GR-CFG-001、GR-CFG-002。合規率一樣時不合格多的在前，再一樣照 `key`。`sort` 給 `-failCount` 時不合格多的在前，一樣多時合規率低的在前。
- [ ] AC-0015-20 比的是分數：兩組分別是 1/3 和 333/1000 時，333/1000 排在前面；兩組是 1/2 和 500/1000 時當成一樣，照下一個條件排。
- [ ] AC-0015-21 分頁：`pageSize` 是 2 時依控制項分兩頁，`totalSize` 是 4；第二頁接著第一頁，不重複也不漏。`countedAt` 每一頁都有。
- [ ] AC-0015-22 和清單對得起來：〈例子〉裡每一種分法的每一組，`passCount`、`failCount`、`errorCount` 各自等於 `listEvaluationResults` 帶那一組的條件、對應的 `outcome`、`isObserved` 是 `false` 時的 `totalSize`；只觀察的那三個數等於 `isObserved` 是 `true` 的。整體的六個數字也一樣。
- [ ] AC-0015-23 跟著結果走：一台設備重評、結果變了，下一個請求的數字就不同，中間不用等任何工作。把 GR-CFG-002 改成正式、重評完之後，它的三個數從「只觀察」移到前三個，整體變成合格 6、不合格 4、評估不了 2。
- [ ] AC-0015-24 權限和紀錄：兩個操作各有 401 和 403。沒有 `compliance:read` 的人不管 query 寫什麼都是 403。少了 `groupBy`、不認得的 `groupBy` 或 `sort`、`controlId` 超過 50 個，是平台的 400。兩個操作都沒有寫稽核紀錄和讀取紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0015 smc-backend` 的輸出。
- 一次量測，只附數字，從 HTTP 量：資料量照 `d12-setup.sql`（21,600 列），範圍是 1 個、20 個、100 個、全部區域時，`getComplianceRate` 和 `listComplianceRates` 四種分法各多久。規格寫的是 SQL 這一層 9 毫秒以內。
