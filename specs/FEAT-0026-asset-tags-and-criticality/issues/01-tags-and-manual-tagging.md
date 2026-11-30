# 01: 標籤的清單和手動貼標籤

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0007 的票 01、02、04（資產、清單和明細）；FEAT-0008 的票 01（`core:write`）；FEAT-0003 的票 01（稽核的寫入）。只動 smc-backend。

**What to build:** `core.tag` 和 `core.asset_tag` 兩張表；`listAssetTags`、`createAssetTag`、`updateAssetTag`、`deleteAssetTag`、`changeAssetTags`；資產的清單和明細帶出它貼著的標籤。migration 放三個內建的標籤。規則貼的標籤在票 03：這一張只有人貼的。

## 不能動的

- 標籤的清單不受區域管轄；**哪一台貼著哪個標籤受區域管轄**。`core.asset_tag` 的每一列帶著資產的區域（外鍵 `(asset_id, zone_id)`、`ON UPDATE CASCADE`），自己有標準的 policy。
- 一台資產、一個標籤只有一列。
- 範圍外的資產和不存在的是同一個答案（API-24）。
- 誰貼的取自登入的身分，不取自請求。
- 一批識別碼給成一個陣列的參數（規格〈清單怎麼查〉）。

## Backend

- [ ] AC-0026-01 建標籤：`createAssetTag` 給名稱「PCI」和說明回 201：`isBuiltIn` 是 false、有 `version`。稽核一筆（種類 `asset-tag`，不帶區域）。`listAssetTags` 讀得到，照名稱排；`q` 給 `pc` 找得到它。
- [ ] AC-0026-02 名稱不重複：已經有「PCI」，再建 `pci`、全形的 `ＰＣＩ`、前後帶空白的 ` PCI ` 都是 409 `asset-tag.exists`。名稱全部是空白：422，`/name` 的 `asset-tag.name-blank`。51 個字：平台回 400。
- [ ] AC-0026-03 清單的上限：`smc.core.max-asset-tags` 設成 5（三個內建的加兩個），第六個回 409 `asset-tag.limit-reached`。
- [ ] AC-0026-04 改名和說明：`updateAssetTag` 把「PCI」改成「PCI 範圍」：識別碼不變，貼著它的資產讀到新的名稱；說明給 `null` 就沒有說明；沒有出現的欄位不變。改成別的標籤的名稱：409 `asset-tag.exists`。沒帶 `If-Match` 428、版本不對 412。稽核一筆有改前和改後。
- [ ] AC-0026-05 內建的三個：migration 之後清單有「關鍵資產」「身分驗證」「核心網路」，`isBuiltIn` 是 true。改名、刪除都是 409 `asset-tag.built-in`；只改說明可以。
- [ ] AC-0026-06 手動貼：對 sw-02 送 `addTagIds`［核心網路］：`changedCount` 是 1。`getAsset` 的 `tags` 有它：`isManual` 是 true、`addedBy` 是呼叫的人、有 `addedAt`、`rules` 是空的；清單那一筆的 `tags` 也有它。資產的版本加一。稽核一筆（種類 `asset`，帶資產的區域，內容是加了哪個標籤的識別碼）。
- [ ] AC-0026-07 一次很多台、重複送：200 台、加兩個標籤，`changedCount` 是 200。同一個請求再送一次：`changedCount` 是 0，沒有任何資產的版本變了，沒有多的稽核紀錄。201 台：平台回 400。
- [ ] AC-0026-08 拿掉：對 sw-02 送 `removeTagIds`［核心網路］：`tags` 沒有它，`core.asset_tag` 那一列不在了。對沒有貼著它的資產拿掉：那一台沒有變，不算錯。
- [ ] AC-0026-09 跳過的：一次給四台：範圍內的 sw-02、範圍外的 dc-01（呼叫者的資料範圍只有台北）、一個不存在的識別碼、一台已經併入別台的。回 200：`changedCount` 是 1；`skipped` 三筆，前兩種的原因是 `not-found`，第三種是 `not-editable`。已經退場的也是 `not-editable`。dc-01 的標籤沒有變。
- [ ] AC-0026-10 請求的檢查：`addTagIds` 的第二個不在清單裡：422，`/addTagIds/1` 的 `asset-tag-change.tag-not-found`，而且請求裡的每一台都沒有被改。同一個標籤同時在加和拿掉兩邊：`asset-tag-change.tag-in-both`。兩邊都沒有給、或都是空的：`asset-tag-change.nothing-to-change`。
- [ ] AC-0026-11 刪標籤：沒有人用的「待汰換」刪得掉（204，稽核一筆）。有一台手動貼著「PCI」：409 `asset-tag.in-use`；拿掉之後刪得掉。不存在的標籤：404 `asset-tag.not-found`。
- [ ] AC-0026-12 誰能做、範圍：`listAssetTags` 沒登入 401、沒有 `core:read` 403；`createAssetTag`、`updateAssetTag`、`deleteAssetTag` 沒有 `core:admin` 403（資安人員）；`changeAssetTags` 沒有 `core:write` 403（唯讀的人）。資料庫層：沒有設範圍時 `core.asset_tag` 讀到 0 筆；sw-02 被指定到機房之後，它在 `core.asset_tag` 的那一列的區域是機房。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0026 smc-backend` 的輸出。
