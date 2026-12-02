# 02: 對應和缺口

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；FEAT-0011 的票 02（要有生效的控制項）和票 04（退役的控制項）。只動 smc-backend。

**What to build:** 把控制項對到條文，多對多；改了就生效。從控制項看得到它對到哪些條文，從條文看得到有哪些控制項在管，包含它底下每一條的。規則庫可以用框架和條文篩。兩個缺口各有一個篩選：沒有任何控制項的條文、沒有對到任何條文的控制項。對應也可以從試算表整批貼上。這張票做完，MVP-4 的第三個出場條件的前半驗得到：一個控制項至少對到一個框架條文。

## 不能動的

- 契約：只實作 `listControlMappings`、`createControlMapping`、`deleteControlMapping`、`importFrameworkMappings`，`listControls` 多的四個條件，`listFrameworkRequirements` 的 `hasControl`，和回應裡的幾個數量；不改契約。
- 對應不是控制項內容的一部分：不產生新的版本、不動控制項的 `version`、不經過 FEAT-0011 的變更。
- 各種數量只算生效中的控制項、使用中的框架；一條控制項在一條條文底下不管對到幾條都只算一次。查的時候算，不另外存。
- 對應的稽核紀錄記在控制項上（種類 `control`），不新增種類代碼。
- 整批貼上只加不減，不是全收就是全不收。

## Backend

- [ ] AC-0012-14 `createControlMapping`：回 201 和 `ETag`，回應帶控制項的編號、名稱、狀態，框架的代碼和名稱，條文的編號和標題。之後 `listControlMappings?controlId=` 有這一筆。同一條控制項對得到兩個框架的條文、同一個框架的兩條。同一對再建一次回 409 `control-mapping.exists`。（MVP-4 的出場條件 ③ 的前一半）
- [ ] AC-0012-15 建對應被拒絕：控制項不存在回 422 `control-mapping.control-not-found`，條文不存在回 422 `control-mapping.requirement-not-found`；控制項已經退役回 409 `control.retired`；條文的框架已經退役回 409 `framework.retired`。
- [ ] AC-0012-16 不經過核准、不影響變更：建和拿掉對應之後，控制項的 `version` 和 `activeVersion` 都沒有動，`listControlVersions` 沒有多一筆；一份照那個版本寫的草稿照樣送得出去（不是 `stale`）。
- [ ] AC-0012-17 `deleteControlMapping`：回 204，之後清單裡沒有；不存在的回 404 `control-mapping.not-found`；`If-Match` 照 API-50；框架已經退役回 409 `framework.retired`。有對應的條文，`deleteFrameworkRequirement` 回 409 `framework-requirement.in-use`，對應拿掉之後才刪得掉。
- [ ] AC-0012-18 `listControlMappings`：照框架的代碼、條文的順序、控制項的編號排，可以分頁。`controlId` 回那條控制項的；`frameworkId` 回那個框架的；`withinRequirementId` 給一個分組，回對到分組自己和它底下每一條的。
- [ ] AC-0012-19 數量：條文的 `controlCount` 含底下每一條的，同一條控制項對到底下兩條只算一次。框架的 `coveredRequirementCount`、`controlCount`，控制項的 `requirementCount`（`getControl` 和 `listControls` 都有），都和用清單的條件數出來的一樣。
- [ ] AC-0012-20 `listControls` 的四個條件：`frameworkId`、`withinRequirementId`（含底下的）、`unmappedFrameworkId`、`isUnmapped`（`true` 和 `false`）；和 FEAT-0011 原本的條件可以一起用。
- [ ] AC-0012-21 `listFrameworkRequirements` 的 `hasControl`：`false` 回自己和底下都沒有控制項的；底下有一條有控制項的分組不在裡面；`true` 是其餘的。`totalSize` 就是缺口的數量。
- [ ] AC-0012-22 退役的不算：控制項退役之後，它的對應還在 `listControlMappings`（`controlStatus` 是 `retired`），但條文和框架的數量都少了它，那條條文回到 `hasControl=false`。框架退役之後，只對到它的控制項 `requirementCount` 是 0、出現在 `isUnmapped=true`。
- [ ] AC-0012-23 `importFrameworkMappings`：三列，兩列是新的一對、一列是已經有的，回 `createdCount` 2、`updatedCount` 0、`unchangedCount` 1；同一對在一批裡出現兩次只算一次。控制項的編號不存在、控制項已經退役、條文的編號不在這個框架，各回 422 `framework-import.content-invalid`，`errors` 照規格的表；被拒絕之後一筆都沒有進去。超過 1,000 列回 400。原本的對應沒有被拿掉。
- [ ] AC-0012-24 稽核和權限：建和拿掉對應各交出一筆，種類 `control`、對象是那條控制項，內容有框架的代碼和條文的編號；整批貼上交出一筆，記在框架上。這張票沒有任何操作留讀取紀錄。四個操作各有 401 和 403：資安人員建不了、拿不掉對應。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0012 smc-backend` 的輸出。
- 「含底下每一條」的數量是哪一句查詢算的。
- 一次量測，只附數字：300 條控制項、2,000 條條文、3,000 筆對應時，`listFrameworkRequirements` 第一頁（帶每一條的 `controlCount`）和 `listControls?isUnmapped=true` 各花多久（從 HTTP 量）。
