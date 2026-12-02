# 05: 讀出整個規則庫

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0011 的票 01；FEAT-0013 的票 03。來回的兩條（AC-0017-50、AC-0017-51）另外要票 01 和票 04。FEAT-0003〈平台要先做的事〉第 3 項（依契約記讀取）。只動 smc-backend。

**What to build:** `listControlDefinitions`：一頁一頁回生效中的控制項和它們整份的內容。讀出來的原樣送給 `createControlChangeSet`，每一筆都是沒有變。

## 不能動的

- 只有生效中的控制項，照編號排。
- 回的是現在生效的內容，不是哪一份變更的。
- 讀取紀錄由平台照契約記，功能不自己寫。
- 內容不進 log。

## Backend

- [ ] AC-0017-49 清單：規格〈例子〉核准之後，`listControlDefinitions` 回四條，照編號排；每一筆有 `controlId`、`code`、`activeVersion` 和整份內容（沒寫的清單是空的陣列，`mode` 一定有）。退役的 `GR-ACL-009` 不在。`ruleType=fw` 只有 `GR-FW-001`。一頁 2 筆時翻得完，`totalSize` 是 4。
- [ ] AC-0017-50 來回：把 `listControlDefinitions` 每一筆的 `code` 和 `definition` 原樣放進 `createControlChangeSet`，回 422 `control-change-set.no-change`。規則庫裡要有這幾種：沒有檢查的；有 `absent` 的規則的；有清單型預設值的；只觀察、而且 `observeUntil` 已經過了的（和現在生效的一樣就不檢查日期）。
- [ ] AC-0017-51 搬到另一個環境：把讀出來的四筆送進一個只有同樣平台、沒有任何控制項的規則庫（只觀察的那一條日期還沒過），回 201，四筆都是 `create`；核准之後在那一邊讀 `listControlDefinitions`，每一筆的 `code` 和 `definition` 和原本的一樣。那一邊少了 `generic-braced` 這個平台時，回 422，`errors` 指到 `GR-CFG-001` 那一筆的 `control.check-platform-unknown`。
- [ ] AC-0017-52 誰能讀、留紀錄：沒登入 401；沒有 `compliance:read` 是 403。讀一頁之後多一筆讀取紀錄：種類 `control`，這一頁每一條控制項的識別碼。
- [ ] AC-0017-53 內容不進 log：一條控制項的名稱、說明、樣式和預設值各放一個找得到的字串；`listControlDefinitions`、`createControlChangeSet`（成功的和被拒絕的各一次）之後，log 裡找不到這四個字串。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0017 smc-backend` 的輸出。
