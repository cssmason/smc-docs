# 05: 評估結果的筆數、小工具的數字、每天的快照

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01、02、04；FEAT-0010 的票 03（版面和內建的預設）、票 06（每天的快照和 `core` 的那個介面）；FEAT-0006 的票 01（來源新不新鮮）。只動 smc-backend。

**What to build:** `countEvaluationResults`：評估結果清單旁邊的筆數操作，條件和清單完全一樣。總覽多三種小工具的數字，內建的預設跟著加；`compliance` 每天交出四個數字給快照。

## 不能動的

- 契約：只實作 `countEvaluationResults`；不改契約。清單的九個條件在契約裡搬到共用的參數，行為不變。
- 清單、清單的總筆數、筆數操作用同一段程式把條件變成查詢（FEAT-0010〈筆數操作〉）。
- 筆數從存起來的數字算；帶著 `assetId`、`errorReason`、`isStale`，或依原因分的時候才直接數結果。兩條路的答案要一樣。
- 小工具只照 `domains/widgets.md` 的那三列；`report` 不知道合規率怎麼算。
- 快照存筆數，不存百分比。
- 內建的預設只改沒有人動過的。

## Backend

- [ ] AC-0015-42 筆數等於清單：對規格〈例子〉，下面每一組條件的 `total` 等於 `listEvaluationResults` 帶同樣條件的 `totalSize`：不帶條件（12）；`outcome` 給 `fail`（4）；`outcome` 給 `fail`、`isObserved` 給 `false`（3）；`outcome` 給 `error`（2）；`controlId` 給 GR-CFG-001（4）；`assetId` 給 sw-02（3）；`errorReason` 給一種原因；`isStale` 給 `true`；`zoneId` 給辦公室（3）；`withinZoneId` 給辦公室（12）；`frameworkId` 給 A（7）。另外用產生的資料驗一次超過一萬筆的：清單是 10000 加 `isTotalSizeCapped`，筆數是實際的數字。
- [ ] AC-0015-43 六種分法：`groupBy` 給 `severity`、`rule-type`、`outcome`、`error-reason`、`zone`、`control`，各組加起來等於 `total`，多的在前，一樣多時照 `key`。`error-reason` 時合格和不合格的結果是沒有 `key` 的那一組；`zone` 的 `key` 是識別碼、有 `name`，數的是區域自己的；`control` 的 `key` 是識別碼，有 `code` 和 `name`。`groupLimit` 和 `groupCount` 照 FEAT-0010。
- [ ] AC-0015-44 兩條路一樣：存的數字答得出來的每一組條件和分法（測試列出來，至少二十組），另外用直接數結果的那一段算一次，`total` 和每一組都相同。直接數的三種（一台設備、原因、太舊）各有測試。
- [ ] AC-0015-45 `hasAny`、`countedAt`、`sources`：和 `getComplianceRate` 的同一個算法（AC-0015-15、AC-0015-16）。範圍裡沒有任何結果時 `total` 是 0、`hasAny` 是 `false`。
- [ ] AC-0015-46 清單沒有變：FEAT-0013 和 FEAT-0014 驗 `listEvaluationResults` 的每一條驗收條件照舊通過。`errorReason` 一次給五種原因是收的。
- [ ] AC-0015-47 權限和紀錄：401 和 403 各一個測試。沒有 `compliance:read` 的人不管 query 寫什麼都是 403。沒有寫稽核紀錄和讀取紀錄。
- [ ] AC-0015-48 小工具的三列：照 `domains/widgets.md`，`evaluation-results-failing` 的條件送給 `countEvaluationResults` 得到 3，`evaluation-results-unevaluated` 得到 1，各自等於清單帶同樣條件的總筆數；表上寫的每一種分法都分得出來。`compliance-rate` 的條件送給 `getComplianceRate` 得到 4 和 3，分子等於清單帶「合格、不是只觀察」的總筆數，分母等於再加上「不合格、不是只觀察」的；表上寫的五種分法 `listComplianceRates` 都分得出來。
- [ ] AC-0015-49 版面收得下：`saveDashboard` 收這三種小工具和它們各自可以分的分法。`compliance-rate` 配 `error-reason`、`evaluation-results-unevaluated` 配 `severity`，回 422 `dashboard.breakdown-not-allowed`（FEAT-0010 的規則）。
- [ ] AC-0015-50 內建的預設：migration 之後，`security-analyst` 和 `read-only` 的預設最前面是「合規率」和「不合格的結果（依嚴重度）」，其餘照原來的順序；`platform-admin` 的多一個「評估不了的結果（依原因）」。已經被人改過的預設（`updatedBy` 有值）一格都沒有動。每一個預設仍然不超過 12 個。
- [ ] AC-0015-51 每天的四個數字：`compliance` 交出 `compliance-rate`（分類：規則類型、嚴重度、`part` 是 `pass` 或 `fail`）、`compliance-rate-by-framework`（框架、`part`）、`evaluation-results-failing`（嚴重度、規則類型）、`evaluation-results-unevaluated`（原因），都是每個區域自己的值。對〈例子〉：`compliance-rate` 在台北是 cfg、高的 `pass` 1 和 `fail` 1，acl、重大的 `pass` 1；只觀察的和評估不了的不在這個數字裡。值是 0 的不交。框架 A 在三個區域的 `pass` 加起來是 4。
- [ ] AC-0015-52 快照和當下一樣：存完那一刻，資料範圍是全部區域的人問四個操作，得到的數字和快照裡每個區域加起來的一樣：`compliance-rate` 的 `pass`、`fail` 等於 `getComplianceRate` 的前兩個數；依框架的等於依框架分的每一組；另外兩個等於對應的筆數。其中一個數字算失敗時，另外三個照樣存（FEAT-0010 的規則）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0015 smc-backend` 的輸出。
- 兩次量測，只附數字，從 HTTP 量，範圍是 1 個、20 個、100 個、全部區域：`countEvaluationResults` 三種小工具會送的條件，不分和依每一種分法各多久；結果表加了第十個索引之後，FEAT-0013 票 04 量過的那幾張清單各多久（那一份說換了索引要重量）。
- `isStale` 給 `true` 的筆數在一成設備太舊時多久。規格寫的是 SQL 這一層 121 毫秒，而且沒有上限；比這個慢很多的話停下來說明。
