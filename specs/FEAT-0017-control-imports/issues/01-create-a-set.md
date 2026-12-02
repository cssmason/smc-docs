# 01: 從一份清單建立一批草稿

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0011 的票 01、02（變更的起草和內容的檢查）和 04（修改現有的控制項）；FEAT-0013 的票 03（檢查的內容）。FEAT-0011〈平台要先做的事〉第 1 項（一次回好幾個錯）。只動 smc-backend。

**What to build:** `createControlChangeSet`：把一份清單（每一筆是編號和整份內容）建成一批草稿。編號有控制項的是修改、沒有的是新增、和現在生效的一樣的不留。有任何一筆不合規則就什麼都不建，每一個不合的地方一次列出來。

## 不能動的

- 內容的檢查用 FEAT-0011 和 FEAT-0013 那一段程式，不另外寫一份；這一張票只在它的 `pointer` 前面接上 `/entries/N`。
- 「什麼算一樣」是不碰資料庫的計算，只有一個地方實作（規格〈什麼算一樣〉那張表）；`changedParts` 和 FEAT-0011 的 `control-change.no-change` 都用它。
- 成員就是 `compliance.control_change` 的列（`revision`、只帶內容），不是另一張表。
- 位置是那一筆在 `entries` 裡是第幾個；沒有留下來的那幾筆，位置空著，不重排。
- 作者由資料庫從交易填，不從請求拿。
- 控制項的名稱、說明、樣式、預設值不進 log，也不進稽核紀錄的內容。

## Backend

- [ ] AC-0017-01 規格〈例子〉的檔案 A：`createControlChangeSet` 回 201 和 `ETag`，狀態是 `draft`；`entryCount` 3、`newControlCount` 2、`changedControlCount` 1、`unchangedCount` 1。`listControlChangeSetEntries` 回三筆，位置是 1、2、3；每一筆的 `action`、編號、名稱、類型、嚴重度、模式、有沒有檢查和例子的表一樣。每個成員用 `getControlChange` 讀得到整份內容，`kind` 是 `revision`、狀態 `draft`、`changeSetId` 是這一批；`GR-CFG-002` 那一筆的 `baseVersion` 是它現在的 `version`。規則庫的三條控制項和它們的版本都沒有變。
- [ ] AC-0017-02 改了哪些部分：例子位置 1 的 `changedParts` 是 `severity` 和 `parameters`，兩筆新增的是空的。另外三批各只改 `GR-CFG-002` 的一個地方：只改說明，是 `description`；只改一條規則的 `label`，是 `checks`；改成只觀察並給日期，是 `mode`。
- [ ] AC-0017-03 什麼算一樣：`GR-CFG-001` 的內容換這幾種寫法各送一次（和一筆有改的一起送），它都不留、算進 `unchangedCount`：沒寫的清單寫成空的陣列；`mode` 寫出 `enforce`；`platforms` 的順序對調；`absent` 的規則帶空的 `where`。`GR-CFG-002` 把兩條規則或兩個參數的順序對調（測試先讓它各有兩個），算有變：`checks`、`parameters`。
- [ ] AC-0017-04 都沒有變：清單只有 `GR-CFG-001`（和現在生效的一樣），回 422 `control-change-set.no-change`；沒有多出任何批次或變更。
- [ ] AC-0017-05 規格〈例子〉的檔案 B：回 422 `control-change-set.content-invalid`，`errors` 正好四筆，`pointer` 和 `code` 和例子的表一樣（第三筆是 `/entries/2/code` 的 `control-change-set.code-repeated`）；沒有多出任何批次或變更。
- [ ] AC-0017-06 內容的檢查和單獨一份一樣：FEAT-0011〈規則和錯誤碼〉第二張表裡 `/definition` 底下的每一種、FEAT-0013〈檢查怎麼寫〉那張表的每一種，各放在清單的第三筆送一次：`pointer` 是 `/entries/2` 接上原本的，`code` 一樣。
- [ ] AC-0017-07 編號有錯的那一筆不看內容：退役的編號那一筆同時帶著不合規則的參數，`errors` 裡它只有 `control.retired` 一個。同一批裡另外兩筆各有一個內容的錯，三個錯都在。
- [ ] AC-0017-08 `isNewOnly`：檔案 A 加 `isNewOnly`，回 422，`/entries/0/code` 和 `/entries/1/code` 都是 `control.code-taken`（和現在生效的一樣的那一筆也算）。只送後兩筆、帶 `isNewOnly`，回 201，批次的 `isNewOnly` 是真的。
- [ ] AC-0017-09 新的編號有人在等：有一份單獨的、在等核准的變更要新增 `GR-CFG-003`；檔案 A 回 422，`/entries/2/code` 是 `control.code-taken`。`GR-CFG-002` 有一份單獨的變更在等核准時，檔案 A 照樣建得起來（草稿不限）。
- [ ] AC-0017-10 先只觀察：檔案 A 帶 `observeNewUntil` 12 月 10 日。`GR-CFG-003` 的成員是 `observe`、`observeUntil` 是 12 月 10 日；`GR-FW-001`（沒有檢查）和 `GR-CFG-002`（現有的）照檔案；批次上有 `observeNewUntil`。把檔案裡 `GR-CFG-003` 改成 `enforce`、不給日期再送，結果一樣。
- [ ] AC-0017-11 先只觀察的日期：`observeNewUntil` 是今天、91 天後、去年的同一天，各回 422，`errors` 有 `/observeNewUntil` 的 `control.observe-until-invalid`。明天和 90 天後可以。
- [ ] AC-0017-12 上限：`entries` 是 0 筆、201 筆，編號是小寫，沒有 `title`，各回 400。作者已經有 20 批草稿時回 409 `control-change-set.too-many-drafts`；刪掉一批之後建得起來。別人有幾批草稿不影響他。
- [ ] AC-0017-13 誰能做：沒登入 401；沒有 `compliance:write` 是 403，而且 body 不合契約時也是 403。不看資料範圍：一個區域都沒有、有 `compliance:write` 的人建得起來。
- [ ] AC-0017-14 錯很多的時候：200 筆、每一筆六個內容的錯，回 422，`errors` 是 1,000 個，是前面的筆的。
- [ ] AC-0017-15 稽核：AC-0017-01 之後多一筆，種類 `control-change-set`、對象是這一批，帶名稱、來源的檔名、四個數，和三個成員的編號、動作、變更的識別碼；找不到任何一筆的名稱或樣式。AC-0017-04、AC-0017-05 被拒絕的沒有紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0017 smc-backend` 的輸出。
- 一次量測，只附數字：200 筆、每一筆兩組檢查各十條規則的清單，建立要多久、請求的 body 多大；每一筆十組各二十條的內容，平台 2 MB 的上限放得下幾筆。規格寫的是 SQL 這一層、每筆兩組三條。
