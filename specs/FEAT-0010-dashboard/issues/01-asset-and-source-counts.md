# 01: 資產和來源的筆數

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0007 的票 03 和票 04（未分區、資產的清單）；FEAT-0006 的票 01（來源的清單和新不新鮮）；已退場的資產另外等 FEAT-0008 的票 03。只動 smc-backend。

**What to build:** 總覽上資產和資料健康的數字從這裡來。資產的清單和來源的清單旁邊各多一個筆數操作：收和清單完全一樣的條件，回實際的筆數；資產的可以依類型或依區域分開數。回應另外說這個數字有多新：送資產的來源有幾個、幾個過期、最久沒更新的那一個更新到什麼時候。資產的清單多兩個條件，總覽的小工具才寫得出固定的條件。

## 不能動的

- 契約：只實作 `countAssets`、`countDataSources`，和 `listAssets` 的 `hasAssetType`、`isUnzoned`；不改契約。
- 條件變成查詢只有一個地方：清單、清單的總筆數、筆數操作用同一段程式。不為筆數操作另外寫一份條件。
- 數到底只用在筆數操作。清單的 `totalSize` 照舊數到一萬就停（DC-47）。
- 範圍靠資料表的 row policy（FEAT-0002、FEAT-0007）；不寫任何不經過 policy 的查詢。
- 筆數操作不產生讀取紀錄。回應、log 和錯誤訊息裡沒有任何一台資產的內容；`countAssets` 的 body 不進 log。
- `core.asset` 加 `(zone_id, asset_type)` 的索引（`spec.md`〈筆數操作〉的量測）。資料表只由 migration 改。

## Backend

- [ ] AC-0010-01 `listAssets` 的兩個新條件：`hasAssetType` 是 `false` 時只回沒有類型的資產，`true` 時只回有的；`isUnzoned` 是 `true` 時只回內建的「未分區」裡的資產，`false` 時回其他區域的。和其他條件一起帶時都要符合，`totalSize` 跟著變。
- [ ] AC-0010-02 `countAssets` 帶空的 body：`total` 是呼叫者範圍內在用和可能已不存在的資產數；已經退場的、已經併入別台的不算。`countedAt` 是數的時間。
- [ ] AC-0010-03 數字等於清單：同一個人、同一個 body，`countAssets` 的 `total` 等於 `listAssets` 的 `totalSize`。`domains/widgets.md` 裡用 `countAssets` 的三種小工具的條件各驗一次（不帶條件、`isUnzoned=true`、`isSingleSource=true`）；另外 `withinZoneIds`、`zoneEnvironments`、`zoneCloudProviders`、`zoneIds`、`assetTypes`、`lifecycles`、`hasAssetType`、`q`、`address` 各驗一次。
- [ ] AC-0010-04 數到底：符合的資產超過一萬台時，`listAssets` 的 `totalSize` 是 10000、`isTotalSizeCapped` 是 `true`，`countAssets` 的 `total` 是實際的台數。
- [ ] AC-0010-05 `groupBy=asset-type`：每個有資產的類型一組，`key` 是類型的代碼；沒有類型的資產是沒有 `key` 的那一組。筆數多的在前，一樣多時照 `key`，沒有 `key` 的排在一樣多的最後。每一組的筆數加起來等於 `total`。每一組的筆數等於清單多帶那個類型時的 `totalSize`（沒有 `key` 的那一組是多帶 `hasAssetType=false`）。
- [ ] AC-0010-06 `groupBy=zone`：每個有資產的區域一組，`key` 是區域的識別碼，`name` 是它的名稱。算的是區域自己的資產，不含下層：上層區域那一組的筆數，等於清單多帶 `zoneIds` 是那一個區域時的 `totalSize`。每一組加起來等於 `total`。
- [ ] AC-0010-07 `groupLimit`：不帶時最多給 10 組，可以給 1 到 100；`groupCount` 是有資產的組數，不受它影響。沒有帶 `groupBy` 時回應沒有 `groups` 和 `groupCount`，帶了 `groupLimit` 也不算錯。`groupBy` 不是契約寫的值、`groupLimit` 超出範圍回 400。
- [ ] AC-0010-08 範圍：範圍外的資產不算進 `total`，它的區域不在 `groups` 裡。沒有任何資料範圍的人 `total` 是 0。
- [ ] AC-0010-09 `hasAny`：在請求指的區域裡（`zoneIds`、`withinZoneIds`、`zoneEnvironments`、`zoneCloudProviders`；都沒帶就是整個資料範圍）有任何一台呼叫者看得到的資產就是 `true`，不管狀態和其他條件。其他條件對不到任何一台時 `total` 是 0 而 `hasAny` 是 `true`；帶 `zoneEnvironments` 指到一個一台資產都沒有的環境時是 `false`。`isUnzoned` 算其他條件：一台未分區的都沒有時 `hasAny` 仍然是 `true`。
- [ ] AC-0010-10 `sources`：`sourceCount` 是在用、而且連接器產生的是資產的來源數，內建的 `manual` 和停用的來源不算；`staleCount` 是其中過期的；`oldestSucceededAt` 是這些來源各自最後一次成功的時間裡最早的那一個。沒有任何一個成功過時不帶 `oldestSucceededAt`。一個來源過期之後 `staleCount` 多一，它再成功一次之後回來。
- [ ] AC-0010-11 條件不合規則時和清單回一樣的錯誤：`address` 讀不成位址或網段回 422 `asset-search.address-invalid`；位址空間不存在回 422 `asset-search.address-space-not-found`。條件出現在 query 回 400 `request.unknown-parameter`。
- [ ] AC-0010-12 `countDataSources`：`total` 等於帶同樣參數的 `listDataSources` 的 `totalSize`，不帶參數、`isStale=true`、`isEnabled=false`、`isStale=true` 加 `isEnabled=true` 各驗一次。回應沒有 `sources`、沒有 `groups`。一個來源都沒有時 `hasAny` 是 `false`。
- [ ] AC-0010-13 不留紀錄、不帶內容：兩個操作都不產生讀取紀錄和稽核紀錄。回應裡除了筆數、類型的代碼、區域的識別碼和名稱、時間以外沒有別的。
- [ ] AC-0010-14 兩個操作各有 401 和 403（沒有 `core:read`）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0010 smc-backend` 的輸出。
- 「條件變成查詢」的那一段在哪個檔案；清單、總筆數、筆數操作各從哪裡呼叫它。
- 索引加在哪一支 migration。
- 一次量測，只附數字：30 萬台資產、400 個區域、範圍是全部時，`countAssets` 不分、依類型分、依區域分各多久（從 HTTP 量，經過 JPA）。超過 100 毫秒的那一個標出來。
