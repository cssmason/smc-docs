# 04: 改版和退役

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 02；畫面的部分另外要 03。動 smc-backend 和 smc-frontend。

**What to build:** 生效的控制項可以改內容：每核准一次就多一版，舊的版本都留著、比得出差在哪裡；核准之前一切照舊。草稿是照某一版寫的：放著的期間控制項被別人改了，送出時擋下，作者看過新的內容再繼續。同一條控制項同時只有一份變更在等核准。不再需要的控制項可以退役，一樣要別人核准，退役之後歷史都還在。

## 不能動的

- 契約不改。這張票不新增操作：用的是票 01、02 的那些。
- `baseVersion` 是用戶端說的「我是照哪一版寫的」，後端只比對、不替它填。控制項的 `version` 在它的每一次變更核准時加一。
- 一個參數的名稱在同一條控制項裡只有一種型別，拿掉的名稱不再用（`spec.md`〈控制項的內容〉）。
- 「同一條控制項同時只有一份在等核准」由只管 `proposed` 的唯一索引擋最後一道。
- 退役不刪任何東西；退役的控制項的編號不再給別人用。
- 版本的比較在前端做，不加比較用的操作。

## Backend

- [ ] AC-0011-36 改內容：對一條生效的控制項 `createControlChange`（`controlId`、`baseVersion`、`definition`）回 201，`baseVersion` 是帶來的那個。核准之後 `getControl` 的 `activeVersion` 是 2、內容是新的、`effectiveAt` 是新的、`version` 多一；`listControlVersions` 新的在前面，第 1 版的內容和原本一樣。
- [ ] AC-0011-37 核准之前照舊：變更等核准的時候，`getControl` 回的還是舊的內容，`hasPendingChange` 是 `true`、`pendingChangeId` 是那份變更；`listControls?hasPendingChange=true` 有它。決定之後 `hasPendingChange` 是 `false`。被退回的：內容沒有變、沒有多一版。
- [ ] AC-0011-38 結構：有 `controlId` 沒有 `baseVersion` 回 422（`/baseVersion`、`control-change.part-required`）；`controlId` 不存在回 422（`/controlId`、`control-change.control-not-found`）；帶了 `code` 回 422（`/code`、`control-change.part-not-allowed`）。
- [ ] AC-0011-39 同時只有一份在等核准：同一條控制項兩份草稿，第一份送出成功，第二份送出回 409 `control-change.pending-exists`，它還是草稿。第一份被收回之後，第二份送得出去。
- [ ] AC-0011-40 過時：兩份草稿照同一個版本寫，第一份核准之後，第二份送出回 409 `control-change.stale`。`replaceControlChange` 不帶 `baseVersion`，存得進去但送出還是 409；帶現在的版本存一次之後送得出去。`replaceControlChange` 帶的 `baseVersion` 不是現在的版本回 409。`createControlChange` 帶的 `baseVersion` 不是現在的版本回 409，什麼都沒存。
- [ ] AC-0011-41 參數的名稱和型別：現在有的名稱換了型別，回 422（`…/valueType`、`control.parameter-type-changed`）。第 2 版拿掉的名稱，第 3 版再用，回 422（`…/name`、`control.parameter-name-retired`）。加新的參數、拿掉參數、改 `label`、改預設值、改方向都收。
- [ ] AC-0011-42 沒有改到東西：`definition` 和現在生效的一樣（清單的順序不同也算一樣）、沒有帶區域規則，建立收、送出回 422 `control-change.no-change`。
- [ ] AC-0011-43 退役：`kind` 是 `retirement`，沒有 `controlId` 或沒有 `reason` 回 422（`control-change.part-required`），帶了 `definition` 或 `zoneRules` 回 422（`control-change.part-not-allowed`）。核准之後控制項的 `status` 是 `retired`、有 `retiredAt`；`listControls` 沒給 `status` 時沒有它，`status=retired` 有；`getControl` 還是回最後的內容，每一版都還在。
- [ ] AC-0011-44 退役之後：對它起草回 409 `control.retired`；退役之前寫的草稿送出也是 409 `control.retired`（不是 `stale`）。拿它的編號新增一條回 409 `control.code-taken`。
- [ ] AC-0011-45 檢查的順序：別人對一份已核准的變更做 `replaceControlChange`，回 403 `control-change.not-author`（不是 409）；作者核准自己那份已經收回成草稿的變更，回 403 `control-change.own-proposal`；核准的人帶舊的 `ETag` 核准一份已經核准過的，回 412。
- [ ] AC-0011-46 稽核：改內容的核准交出一筆種類 `control` 的，帶有變的那幾欄的改前和改後；退役的帶狀態的改前改後和原因。

## Frontend

- [ ] AC-0011-47 控制項頁的「修改」打開同一個編輯畫面，帶著現在的內容；存的時候帶打開時的 `version` 當 `baseVersion`。編號那一欄不能改。這條控制項有變更在等核准時，「修改」「退役」停用，旁邊連到那份變更。
- [ ] AC-0011-48 過時：存或送出得到 409 `control-change.stale` 時，重新讀控制項，把現在生效的內容和草稿並排、標出不一樣的欄位；作者按「照現在的版本繼續」之後帶新的 `baseVersion` 存。409 `control-change.pending-exists` 顯示連到那份變更的連結。
- [ ] AC-0011-49 「版本」分頁：每一版一列（第幾版、什麼時候生效、誰送的、誰核准的）；挑兩版比，不一樣的欄位標出來，參數用名稱對（多的、少的、改的分開標）。變更頁對現有控制項的變更用同一個比較，比的是現在生效的和變更裡寫的。
- [ ] AC-0011-50 退役：Dialog 寫明會發生什麼，原因必填；送出的是一份 `retirement` 的變更。被退回的變更有「用這份內容開一份新的」。截圖：版本的比較、過時的並排、退役的 Dialog、退役的控制項頁。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0011` 的輸出（兩個 repo）。
- AC-0011-50 的截圖。
- 「名稱以前用過」是怎麼查的（讀哪張表）。
