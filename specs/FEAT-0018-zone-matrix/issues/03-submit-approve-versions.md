# 03: 送出、核准、退回；矩陣的版本

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02。FEAT-0011〈平台要先做的事〉第 2 項（POST 也認 `If-Match`）。只動 smc-backend。

**What to build:** `submitZoneMatrixChange`、`withdrawZoneMatrixChange`、`approveZoneMatrixChange`、`rejectZoneMatrixChange`、`listZoneMatrixVersions`；`lookupZoneMatrix` 和 `listZoneMatrixCells` 認 `matrixVersion`。核准的那一刻矩陣多一版，每一版都查得回來。

## 不能動的

- 核准在一筆交易裡：版次、每一格、版本的紀錄、變更的狀態、稽核紀錄，一起成功或一起不動。
- 寫下的格子不改內容：換一格是把舊的那一筆標成「到這一版為止」，再寫一筆新的。模組的帳號對 `matrix_cell` 只有新增和填 `to_version`。
- 「同時只有一份在等核准」靠資料庫的唯一索引；兩個請求同時送出時，後到的由它擋下，後端轉成 409。
- 核准的人不能是作者：程式檢查一次，`CHECK` 是第二層。
- 這一份核准之後不重新比對任何設備（第二份才有）。

## Backend

- [ ] AC-0018-28 送出：作者送出規格〈例子〉的草稿，回 200，狀態 `proposed`、有 `submittedAt`。`getZoneMatrix` 的 `hasPendingChange` 是真的、`pendingChangeId` 是它；矩陣還是第 0 版，`lookupZoneMatrix` 每一對都還是沒有政策。另一個只有 `connectivity:read` 的人現在讀得到這份變更。
- [ ] AC-0018-29 核准：規則核准人帶 `If-Match` 和說明核准，回 200，狀態 `approved`、`resultVersion` 1、`decidedBy` 是他。`getZoneMatrix`：第 1 版、`cellCount` 6、有 `effectiveAt`、沒有在等的變更。`lookupZoneMatrix` 和規格的表一樣。`listZoneMatrixVersions` 有一筆：第 1 版、這份變更、誰送的、誰核准的、`setCount` 6、`unsetCount` 0。
- [ ] AC-0018-30 第二版和歷史：再核准一份變更：把新竹到機房改成封鎖、拿掉外面到對外服務區、設「機房到外面：封鎖」。矩陣是第 2 版、`cellCount` 6；版本的清單新的在前，第 2 版 `setCount` 2、`unsetCount` 1。`listZoneMatrixCells` 帶 `matrixVersion` 1 還是原本的六格，帶矩陣沒有過的版次（9）回 422 `zone-matrix.version-not-found`；`lookupZoneMatrix` 帶 `matrixVersion` 1 問新竹到機房，是限制 tcp/443。這份變更讀回來，三格的 `before` 是核准那一刻的樣子；之後矩陣再變，它也不變。
- [ ] AC-0018-31 同時只有一份在等：一份在等核准時，另一個人送出自己的草稿，回 409 `zone-matrix-change.pending-exists`，他的草稿還是草稿。兩個人同時送出，重複二十次：每一次都是一個 200、一個 409。
- [ ] AC-0018-32 過時的不能送：草稿存好之後矩陣多了一版，送出回 409 `zone-matrix-change.stale`。作者用 `replaceZoneMatrixChange` 帶新的 `baseVersion` 存過之後送得出去。
- [ ] AC-0018-33 送出和核准時再檢查一次：草稿存好之後，它帶的一個區域被停用了：送出回 422，`errors` 是那一格的 `zone-matrix.zone-retired`。送出之後才停用：核准回 422，矩陣不變。
- [ ] AC-0018-34 自己不能決定：作者同時有 `connectivity:approve`，核准或退回自己送出的變更，都回 403 `zone-matrix-change.own-proposal`。資料庫這一層：直接把 `decided_by` 寫成作者，被 `CHECK` 拒絕。
- [ ] AC-0018-35 核准的是他讀到的那一版：核准的人讀了之後，作者收回、改過、再送出；他拿原本的 `If-Match` 核准，回 412。沒帶是 428；沒有寫說明是 400。
- [ ] AC-0018-36 狀態不對：對草稿、已核准、已退回的變更核准或退回，回 409 `zone-matrix-change.not-proposed`；對等核准的、已決定的換掉或刪掉，回 409 `zone-matrix-change.not-draft`。同一份同時核准兩次：一個 200，另一個 409 或 412，矩陣只多一版。
- [ ] AC-0018-37 收回和退回：作者收回，狀態回到 `draft`，矩陣上沒有在等的變更，別人的草稿送得出去。退回要寫說明；退回之後狀態 `rejected`，矩陣不變，不能再改、再送。
- [ ] AC-0018-38 只有作者：別人收回是 403 `zone-matrix-change.not-author`。四個操作沒登入 401；沒有 `connectivity:write` 的人送出、沒有 `connectivity:approve` 的人核准，都是 403。
- [ ] AC-0018-39 資料庫這一層（用測試的輔助類別）：同一對放第二筆現在算數的格子被唯一索引拒絕，來源是外面（空值）的也一樣；模組的帳號改一筆已經寫下的格子的 `policy` 被拒絕；放第二筆 `proposed` 的變更被拒絕。
- [ ] AC-0018-40 稽核：送出、收回、退回各一筆（種類 `zone-matrix-change`）。AC-0018-30 的核准多五筆：變更一筆；矩陣一筆（種類 `zone-matrix`：第 1 版變成第 2 版、設 2 格、拿掉 1 格）；三格各一筆（種類 `zone-matrix-cell`，帶改前和改後；新竹到機房和機房到外面那兩筆帶的區域是機房，外面到對外服務區那一筆帶的是對外服務區）。`listZoneHistory` 讀機房看得到那兩筆。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0018 smc-backend` 的輸出。
- 一次量測，只附數字：一份 500 格的變更，核准那一個請求多久。
