# 04: 排行的筆數、小工具、快照和預設

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02、03；FEAT-0010 的票 03、05、06（版面、角色的預設、每天的快照和 `MetricSource`）；FEAT-0030 的票 03（`scoring` 的 `MetricSource`）。只動 smc-backend。

**What to build:** `countWeaknessScores`；三種小工具在 `report` 那一邊認得（種類、可以分的分法）；`vuln` 實作 `MetricSource`、`scoring` 的那一個多給兩個數字；`report` 的 migration 改內建的預設。

## 不能動的

- 小工具只有 `domains/widgets.md` 那一份清單；數字就是那組條件送進筆數操作的 `total`。
- 「已知被利用、我們還有的弱點」每個區域的值不能加起來當全部的；全部的另外存。
- 快照由擁有資料的模組算，`report` 只收下來存；用的是筆數操作的同一段條件。
- 內建的預設只改還沒有人動過的。

## Backend

- [ ] AC-0033-45 `countWeaknessScores`：收的條件和 `listWeaknessScores` 一樣（`scripts/check.sh` 的比對通過）；`total` 等於同樣條件的清單的 `totalSize`，超過清單的上限時是實際的數字。
- [ ] AC-0033-46 分開看：`groupBy` 是 `severity`（沒有評分的弱點照最高的那一組）、`category`；各組加起來等於 `total`；多的在前。
- [ ] AC-0033-47 三種算法一樣：用每個弱點的總數、把發現收起來數、一個一個弱點問，在同一份資料上每一種條件的答案相同（測試用設定各逼一次）。
- [ ] AC-0033-48 `hasAny`：請求指的區域裡沒有還在的弱點發現時是 false。`sources` 和 `countVulnerabilityFindings` 的一樣。看不到任何區域的人 `total` 是 0。
- [ ] AC-0033-49 沒登入是 401；沒有 `scoring:read` 是 403。呼叫之後讀取紀錄沒有多一筆。
- [ ] AC-0033-50 小工具的數字：`domains/widgets.md` 這三種的條件送進各自的筆數操作，`total` 等於清單帶同樣條件的 `totalSize`。有例外的、被降噪的發現算在裡面。
- [ ] AC-0033-51 版面：`saveDashboard` 收這三個代碼。前兩種可以依 `severity`、`zone` 分，第三種只能依 `severity`；別的分法是 422 `dashboard.breakdown-not-allowed`。
- [ ] AC-0033-52 快照（`vuln`）：`MetricSource` 給 `vulnerability-findings`、`vulnerability-findings-known-exploited` 每個區域、每一級嚴重度的值，值是 0 的不給；每個數字各區域加起來等於範圍涵蓋全部的人讀筆數操作的 `total`。
- [ ] AC-0033-53 快照（`scoring`）：`weaknesses-known-exploited` 是每個區域各自的個數、帶嚴重度：同一個弱點在兩個區域各算一次。`weaknesses-known-exploited-total` 記在區域是空的那一列，等於範圍涵蓋全部的人讀 `countWeaknessScores`（`isKnownExploited=true`）依嚴重度分的結果。
- [ ] AC-0033-54 快照的身分：背景的工作用系統的身分，範圍明確給全部的區域、含未分區；同一天存第二次不會多出列。
- [ ] AC-0033-55 內建的預設：migration 之後 `security-analyst` 和 `read-only` 的預設最前面是「已知被利用、我們還有的弱點」。資安人員的那一份少了「只有一個來源的資產」，其餘照原來的順序，還是 12 格；唯讀的那一份其餘照舊，是 11 格。有人改過的預設（`updated_by` 不是空的）沒有被動。每一個預設都不超過 12 格。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0033 smc-backend` 的輸出。
- 要附的數字，不當門檻：`countWeaknessScores` 帶 `isKnownExploited=true` 在五種範圍各多久；不帶條件各多久（好幾百個區域、沒有涵蓋全部的那一種也量）；三個數字的快照各存多久。
