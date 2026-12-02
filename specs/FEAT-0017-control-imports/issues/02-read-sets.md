# 02: 讀批次、成員和清單

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01。只動 smc-backend。

**What to build:** `getControlChangeSet`、`listControlChangeSetEntries`、`listControlChangeSets`；`listControlChanges` 多兩個條件，變更上多 `changeSetId`。還沒決定的批次算得出「核准之後會怎樣」。

## 不能動的

- 別人還沒送出的草稿和不存在的是同一個答案（404，同一個 `code`）；清單裡直接不出現、`totalSize` 也不算。
- 「現在」和「核准之後會怎樣」讀的時候才算，不存；兩個用同一段判斷。條件照規格〈核准之後會怎樣〉那張表。每個部分各幾筆（`changedPartCounts`）是建立時存的。
- 這三個操作的回應裡沒有參數的值、沒有檢查的內容。整份內容只從 `getControlChange` 出去。
- 分頁照 API-30 到 API-35。

## Backend

- [ ] AC-0017-16 `getControlChangeSet`：規格〈例子〉的批次，回應有名稱、說明、來源的檔名、狀態、四個數、`isNewOnly`、誰建的和他的名字、`version`，並帶 `ETag`；`effect` 是 `enforceCount` 1、`observeCount` 1、`noneCount` 1、`stopsEnforcingCount` 0；`changedPartCounts` 是 `severity` 1 和 `parameters` 1，沒有別的部分。
- [ ] AC-0017-17 核准之後會怎樣：例子的三個成員 `evaluationOnApproval` 各是 `enforce`、`observe`、`none`，`evaluationNow` 各是 `enforce`、`none`、`none`。停下來的：另一批把 `GR-CFG-001`（現在正式、有檢查、全部區域生效）改成只觀察，再一批把它的檢查全部拿掉；兩批的那一筆 `evaluationNow` 都是 `enforce`，`evaluationOnApproval` 各是 `observe`、`none`，`effect.stopsEnforcingCount` 都是 1。另外三種：新增的控制項有檢查、`isBoundEverywhere` 是假的，`none`；現有的控制項 `isBoundEverywhere` 是假的、有一個區域綁了它、內容有檢查而且正式，`enforce`；同一條沒有任何區域綁，`none`。讀的時候才算：成員建好之後那個區域的綁定經過核准拿掉了，再讀是 `none`，`effect` 的數跟著變。
- [ ] AC-0017-18 成員的清單：照位置由小到大。`action=update` 只有一筆；`changedPart=severity` 只有那一筆，`changedPart=checks` 沒有；`evaluationOnApproval=none` 只有 `GR-FW-001`；兩個條件一起給是兩個都要符合。`totalSize` 是篩過的筆數。一頁 2 筆時翻得到第二頁。
- [ ] AC-0017-19 批次的清單：新建的在前。`state` 和 `isMine` 各自有用；每一筆有名稱、狀態、三個數、誰建的、送出和決定的時間。
- [ ] AC-0017-20 別人的草稿：別人的草稿不在 `listControlChangeSets` 裡，`totalSize` 也不算；`getControlChangeSet` 和 `listControlChangeSetEntries` 是 404 `control-change-set.not-found`，和不存在的識別碼一樣。它的成員不在 `listControlChanges` 裡，`getControlChange` 是 404 `control-change.not-found`。送出之後，另一個只有 `compliance:read` 的人都讀得到。
- [ ] AC-0017-21 變更的清單：`listControlChanges` 帶 `changeSetId` 回這一批的三個成員，每一筆有 `changeSetId`；`isInChangeSet=false` 沒有任何成員，`true` 只有成員。`changeSetId` 是別人的草稿或不存在的識別碼時回空的清單，不是 404。
- [ ] AC-0017-22 誰能讀：三個操作沒登入都是 401，沒有 `compliance:read` 都是 403。
- [ ] AC-0017-23 決定之後：核准的批次沒有 `effect`，成員沒有 `evaluationNow` 和 `evaluationOnApproval`，`changedPartCounts` 還在；有 `evaluationRunId`、`decidedBy`、`decidedAt`、`decisionComment`。退回的批次沒有 `evaluationRunId`。
- [ ] AC-0017-24 控制項上：批次在等核准時，`getControl` 讀 `GR-CFG-002`，`hasPendingChange` 是真的、`pendingChangeId` 是那一筆成員；`listControls` 用「有變更在等核准」篩得到它。收回之後都回到沒有。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0017 smc-backend` 的輸出。
