# 02: 規則和試算

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01（標籤）；FEAT-0002 的票 01（區域）。只動 smc-backend。

**What to build:** `core.asset_rule` 這張表；`listAssetRules`、`createAssetRule`、`getAssetRule`、`replaceAssetRule`、`deleteAssetRule`、`previewAssetRule`；「一個條件對一台資產成不成立」這一段，不碰資料庫、可以單獨測。migration 放四條內建的關鍵度規則。把規則套到資產上是票 03：這一張存了規則，`isApplying` 是 true 就好。

## 不能動的

- 規則不受區域管轄：一條規則對每一個區域的資產都算數。所以寫的人要有 `core:admin`。
- 規則之間沒有先後。
- 條件符不符合只有一段程式：存的時候的檢查、試算、票 03 的兩步和重算都用它。
- 試算只數、只列呼叫者範圍內的資產。
- 標籤規則不能拿標籤當條件。

## Backend

- [ ] AC-0026-13 條件符不符合（單元測試）：規格〈例子〉的七條規則對八台資產，每一格和表上一樣。
- [ ] AC-0026-14 每個部分的邊界（單元測試）：沒有類型的資產對 `assetTypes` 不成立；沒有負責單位的對 `ownerUnits` 不成立；未分區的資產對 `zoneEnvironments` 不成立、對 `withinZoneIds`［未分區］成立；資產的區域在條件的區域底下兩層成立，在旁邊不成立；`namePrefixes` 給 `DC-` 或全形的 `ｄｃ－` 都對得到 `dc-01`，對不到 `adc-01`；一個部分兩個值、符合其中一個就成立；兩個部分只成立一個不算；來源不再回報的那一筆來源紀錄，它的種類和標籤不算。
- [ ] AC-0026-15 建規則：T1（類型是伺服器、名稱開頭 `dc-`、貼「身分驗證」）回 201：`kind` 是 `tag`、有 `tagName`、`isEnabled` 是 true、`isBuiltIn` 是 false、`isApplying` 是 true。K5、K6、K7 也建得起來，`level` 和條件讀得回來。稽核各一筆（種類 `asset-rule`）。
- [ ] AC-0026-16 給什麼要對：標籤規則沒有 `tagId`：422，`/tagId` 的 `asset-rule.target-mismatch`；給了 `level`：`/level` 的同一個代碼。關鍵度規則反過來。`tagId` 不在清單裡：`/tagId` 的 `asset-rule.tag-not-found`。
- [ ] AC-0026-17 條件的檢查：一個部分都沒有：`/condition` 的 `asset-rule.condition-empty`。標籤規則的條件有 `tagIds`：`/condition/tagIds` 的 `asset-rule.tag-condition-not-allowed`。`assetTypes` 有兩個 `server`：`/condition/assetTypes/1` 的 `asset-rule.value-repeated`；`namePrefixes` 的 `dc-` 和 `DC-` 也算重複。不存在的區域：`/condition/withinZoneIds/0` 的 `asset-rule.zone-not-found`；不在清單的標籤：`/condition/tagIds/0` 的 `asset-rule.tag-not-found`。一次有三個錯時三筆都在 `errors` 裡。每一種 422 之後沒有多出規則和稽核紀錄。
- [ ] AC-0026-18 名稱和上限：同一種裡同名（忽略全形半形和大小寫）：409 `asset-rule.exists`；標籤規則和關鍵度規則可以同名。名稱全部是空白：422 `asset-rule.name-blank`。`smc.core.max-asset-rules` 設成 5：關鍵度規則已經有四條內建的，第六條回 409 `asset-rule.limit-reached`；標籤規則照樣建得了。
- [ ] AC-0026-19 修改：`replaceAssetRule` 把 T1 的 `namePrefixes` 換成［`dc-`、`adc-`］：讀得回來，`isApplying` 是 true；請求裡沒有地方可以改 `kind`。稽核一筆有改前和改後。沒帶 `If-Match` 428、版本不對 412。只換說明：`isApplying` 不變。
- [ ] AC-0026-20 開關和刪除：`isEnabled` 給 false：規則還在、`isApplying` 是 true；再給 true 一樣。`deleteAssetRule` 回 204，清單沒有它，稽核一筆。不存在的規則：404 `asset-rule.not-found`。
- [ ] AC-0026-21 內建的四條：migration 之後關鍵度規則有四條，`isBuiltIn` 是 true、都開著，條件和級別照規格〈內建的〉。把 K4 的級別改成關鍵、把它關掉：可以。改它的名稱或條件：409 `asset-rule.built-in`。刪除：409 `asset-rule.built-in`。
- [ ] AC-0026-22 清單：`listAssetRules` 標籤規則在前，同一種照名稱；`kind`、`isEnabled`、`tagId` 各濾得出來。`tagId` 給「身分驗證」回 T1（貼它的）和 K2（條件裡有它的）。
- [ ] AC-0026-23 試算：`previewAssetRule` 給 K5 的條件（在對外服務區或它底下、類型是伺服器）：`totalSize` 是 1，`items` 是 web-01，帶著它現在的關鍵度。給 T1 的條件：dc-01、dc-02，照名稱排。條件不合：和 `createAssetRule` 一樣的 422。它不留任何東西：沒有規則、沒有稽核紀錄；有一筆讀取紀錄，對象是列出的資產。
- [ ] AC-0026-24 試算只看範圍內的：條件是「類型是伺服器、交換器、防火牆其中一個」。資料範圍只有台北的人：`totalSize` 是 1（sw-02）；範圍是全部的人：6 台。已經退場和已經併入別台的資產不在裡面。
- [ ] AC-0026-25 誰能做；標籤被規則用到就刪不掉：`listAssetRules`、`getAssetRule`、`previewAssetRule` 沒登入 401、沒有 `core:read` 403；`createAssetRule`、`replaceAssetRule`、`deleteAssetRule` 沒有 `core:admin` 403。T2 貼「PCI」、K6 的條件裡有「PCI」時刪「PCI」：409 `asset-tag.in-use`；兩條規則都關著也一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0026 smc-backend` 的輸出。
