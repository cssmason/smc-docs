# 01: 指派規則的條件多標籤和發現的種類

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0009 的票 01、02（群組和規則、開任務照規則派）、票 05（改派）；FEAT-0026 的票 01、05（標籤的清單和貼標籤；`core.pub_tag`、`core.pub_asset_tag`）。只動 smc-backend。

**What to build:** `AssignmentRuleConditionInput` 的 `tagIds` 和 `findingKinds`：存的時候的檢查、「條件成不成立」那一段多兩項、人開的任務和「照規則重新派」照它比；`AssignmentRule` 的 `hasMissingTag`；`listAssignmentRules` 的 `tagId`。

## 不能動的

- 原本三項（區域、資產類型、負責單位）的意思和錯誤碼不變。
- 已經有的任務不因為規則、資產或標籤變了而換群組。
- 規則記的是標籤的識別碼；標籤改名不影響任何結果。
- `workflow` 只讀 `core.pub_asset_tag` 和 `core.pub_tag`，不碰 `core` 的表。
- log 只有識別碼。

## Backend

- [ ] AC-0041-01 `createAssignmentRule` 的 `condition` 只帶 `tagIds`（「資料庫」）：回 201，`condition.tagIds` 是那一個，`hasMissingTag` 是 false，`listAssignmentRules` 列得到。只帶 `findingKinds` 的也可以。五項都沒有給：422 `assignment-rule.condition-empty`。
- [ ] AC-0041-02 `tagIds` 裡有一個不在標籤清單的識別碼：422 `assignment-rule.tag-not-found`，沒有東西被存。`tagIds` 是空的陣列、超過 20 個、`findingKinds` 有三種以外的值：400（平台照契約回）。
- [ ] AC-0041-03 同一個標籤、同一個種類各給兩次：回 201，回應裡各出現一次，照第一次出現的順序。
- [ ] AC-0041-04 `updateAssignmentRule`：帶 `condition` 時整份換掉（原本有 `tagIds`、新的沒有，就沒有了）；不帶 `condition` 時條件不動；對預設規則帶 `condition` 還是 409 `assignment-rule.default-rule`。
- [ ] AC-0041-05 建好規格〈例子〉的四條規則。人開任務，區域台北：資產只有 db-01 是規則 1、資料庫組；資產是 db-01 和 app-01 是規則 4、網路維運組；沒有資產是規則 4。任務上記的「是哪一條規則派的」對得上。
- [ ] AC-0041-06 `findingKinds` 對人開的任務不成立：把規則 2 改成只有 `findingKinds`（弱點），人開的任務（資產 app-01）還是落到規則 4。
- [ ] AC-0041-07 規則貼的也算：把 db-01 人貼的「資料庫」拿掉、改由一條標籤規則貼上，AC-0041-05 的三個結果一樣。把標籤改名之後也一樣。
- [ ] AC-0041-08 `assignTask` 帶 `isByRules`：先開「db-01 和 app-01」那一張（規則 4）；替 app-01 貼上「資料庫」，任務的群組和 `version` 都沒有變；照規則重新派之後是規則 1、資料庫組，紀錄多一筆。
- [ ] AC-0041-09 標籤不在了：把每一台的「資料庫」拿掉、刪掉這個標籤。規則 1 的 `hasMissingTag` 是 true、`tagIds` 還是原本那一個；之後開的任務（資產 db-01）落到規則 4。另一條規則記著兩個標籤、其中一個不在：`hasMissingTag` 是 true，照剩下的那一個比。
- [ ] AC-0041-10 改一條記著不在的標籤的規則：只改名稱可以；把原本的 `condition` 原樣送回也可以；多加一個不在清單的識別碼是 422 `assignment-rule.tag-not-found`。
- [ ] AC-0041-11 稽核紀錄：建立和修改各一筆，改前和改後的 `condition` 帶著 `tagIds` 和 `findingKinds`，只有識別碼和代碼。
- [ ] AC-0041-12 `listAssignmentRules` 帶 `tagId`：帶「資料庫」只列規則 1，`totalSize` 是 1，順序還是規則的順序；帶一個沒有規則用到的標籤是空的；標籤被刪掉之後帶它的識別碼還是找得到規則 1。不是識別碼的值是 400。
- [ ] AC-0041-13 單元測試（`workflow` 模組裡，不啟動 Spring）：「條件成不成立」五項各自成立和不成立、兩項一起、資產的項目要每一台、任務沒有資產、不在的標籤選不到東西、`findingKinds` 對沒有種類的任務。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0041 smc-backend` 的輸出。
- 「條件成不成立」那個類別的單元測試清單。
