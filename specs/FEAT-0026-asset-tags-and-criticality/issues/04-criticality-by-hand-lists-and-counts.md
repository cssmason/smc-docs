# 04: 人指定關鍵度、清單和筆數

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03；FEAT-0010 的票 01、06（筆數操作、`MetricSource`）。只動 smc-backend。

**What to build:** `setAssetCriticality`、`clearAssetCriticality`；`listAssets` 和 `countAssets` 的五個新條件、`sort=criticality`、`groupBy=criticality`；帶了標籤的條件時清單的兩種查法；`MetricSource` 多兩個數字。

## 不能動的

- 人指定的一直算數，直到有人還原；規則算的照樣跟著算，留在旁邊。
- 級別和理由都沒變就什麼都不做。
- 範圍外的資產是 404，而且什麼都沒改（AUTHZ-52）。
- 清單的每一個條件都是再縮小（API-37）；筆數操作收的條件和清單完全一樣（`scripts/check.sh` 會比契約）。
- 帶了 `tagIds` 的清單照規格〈清單怎麼查〉的兩種形狀，門檻是設定值。

## Backend

- [ ] AC-0026-42 指定：把 cam-09 指定成中、理由「門禁的攝影機」：回 200，`criticality` 是 `medium`、`isCriticalityManual` 是 true、`criticalityOverride` 有級別、理由、`setBy`、`setAt`；沒有 `computedCriticality`；`isCriticalityLowered` 是 false。版本加一。稽核一筆：改前（未分級）、改後（中）、理由。事件「關鍵度變了」一個。
- [ ] AC-0026-43 調低：把 fw-01 指定成中、理由「只管訪客網路」：`criticality` 是 `medium`、`computedCriticality` 是 `high`、`isCriticalityLowered` 是 true，`criticalityRules` 還是 K4。
- [ ] AC-0026-44 不算調低的三種：pc-17（規則沒有給）指定成低；fw-01 指定成高（和規則一樣）；fw-01 指定成關鍵（比規則高）：`isCriticalityLowered` 都是 false。
- [ ] AC-0026-45 指定的一直算數：fw-01 指定成中之後關掉 K4、重算：`criticality` 還是中，沒有 `computedCriticality`，`isCriticalityLowered` 變成 false，沒有發事件。再打開 K4：`isCriticalityLowered` 又是 true。
- [ ] AC-0026-46 換掉和重複：再指定一次不同的級別或理由：`criticalityOverride` 整個換成新的，稽核一筆。級別和理由都一樣：回 200，版本不變，沒有新的稽核、沒有事件。只換理由：有稽核，沒有事件。
- [ ] AC-0026-47 還原：`clearAssetCriticality` 對 fw-01：204。之後 `criticality` 是高、`isCriticalityManual` 是 false、沒有 `criticalityOverride`；稽核一筆有還原之前的級別和理由；事件一個（中到高）。cam-09 還原之後是未分級。沒有指定過的資產：404 `asset-criticality-override.not-found`。
- [ ] AC-0026-48 檢查：沒有理由、理由 501 個字、級別不是四個之一：平台回 400。沒帶 `If-Match` 428、版本不對 412。已經併入別台的：409 `asset.merged`。已經退場的可以指定，恢復之後算數。
- [ ] AC-0026-49 誰能做、範圍：兩個操作沒登入 401；沒有 `core:write`（唯讀的人）403；資料範圍只有台北的人對 dc-01：404 `asset.not-found`，dc-01 沒有被改、沒有稽核紀錄。
- [ ] AC-0026-50 清單的條件，照規格〈接著發生的事〉第一步之後（fw-01 被指定成中）：`criticalities`［`critical`］4 台；［`medium`、`low`］3 台；［`low`］只有 lab-03，沒有未分級的；`hasCriticality` 給 false 是 pc-17，給 true 是 7 台；`isCriticalityManual` 給 true 是 fw-01 和 cam-09；`isCriticalityLowered` 給 true 是 fw-01。`criticalities` 和 `hasCriticality=false` 一起給是 0 筆。
- [ ] AC-0026-51 依標籤篩：`tagIds`［身分驗證］是 dc-01、dc-02；［身分驗證、核心網路］3 台，一台貼著兩個也只算一次；不在清單裡的標籤是 0 筆，不算錯。和別的條件一起：加 `withinZoneIds`［機房］是 2 台，加［台北］是 0 台。人貼的和規則貼的都算。
- [ ] AC-0026-52 清單的欄位和排序：每一筆有 `criticality`（未分級的沒有這個欄位）、`isCriticalityManual`、`tags`（照名稱）。`sort=criticality`：關鍵的四台在前（彼此照名稱），然後中的兩台、低的一台，最後是未分級的；一頁 3 筆翻到底，不重複、不漏。
- [ ] AC-0026-53 兩種查法：把門檻設成 3（設定值）。依「身分驗證」篩（2 台）走「從那幾列開始」，依一個貼在 5 台上的標籤篩走「照排序的索引走」；兩種回的清單和總筆數，和一台一台比條件算出來的一樣。資料範圍只有機房的人依「核心網路」篩是 0 筆（sw-02 在台北）；sw-02 被指定到機房之後，他看得到。
- [ ] AC-0026-54 筆數：`countAssets` 帶 `groupBy=criticality`：關鍵 4、中 2、低 1，和一組沒有 `key` 的 1；各組加起來是 `total` 的 8。`hasCriticality=false` 的 `total` 等於清單同樣條件的總筆數；`isCriticalityLowered=true` 是 1；`tagIds`［身分驗證］是 2。資料範圍只有台北的人依關鍵度分：關鍵 1（sw-02）、沒有 `key` 的 1（pc-17）。`MetricSource` 的 `core` 那一個，「未分級的資產」和「關鍵度被調低的資產」每個區域的值，等於 `countAssets` 帶同樣的條件、只看那個區域的數字。
- [ ] AC-0026-55 要附的數字（不當門檻）：30 萬台、1,000 個區域、平均每台 0.6 個標籤（照 `d15-setup.sql` 的分布）。`listAssets` 帶一個標籤（貼在千分之一、百分之一、一成、三成資產上的各一個）第一頁；`sort=criticality` 第一頁；`countAssets` 依關鍵度分。範圍 1、20、100、全部區域各多久，和量測〈資產的標籤和關鍵度〉的表並排。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0026 smc-backend` 的輸出。
- AC-0026-55 的數字和量的方法。
