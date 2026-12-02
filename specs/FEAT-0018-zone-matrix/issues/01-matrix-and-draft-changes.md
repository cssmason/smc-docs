# 01: 矩陣、格子，起草一份變更

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0002 的票 01（區域樹和 `core.pub_zone`）；FEAT-0003 的票 01（稽核的寫入）；FEAT-0004 的票 01（角色和權限）。FEAT-0011〈平台要先做的事〉第 1 項（一次回好幾個錯）。只動 smc-backend。

**What to build:** `connectivity` 的第一批資料表；`getZoneMatrix`；`createZoneMatrixChange`、`getZoneMatrixChange`、`replaceZoneMatrixChange`、`deleteZoneMatrixChange`、`listZoneMatrixChanges`。這一張票做完，一個人可以起草一份改幾格的變更、存起來、改它、丟掉它；還不能送出。

## 不能動的

- 格子存的是協定和埠號，整理過的（同一種協定重疊或相鄰的併成一段，順序固定）。不存服務的名稱。
- 區域的識別碼不設外鍵；存在不存在、停用了沒有，讀 `core.pub_zone`。
- 作者由資料庫從交易填，不從請求拿。
- 矩陣不受區域管轄：這幾張表沒有 row policy，回應裡的區域名稱不照呼叫的人的資料範圍濾。
- 「比上面寬」的檢查在票 02；這一張票先留一個接點，其他的檢查都要做。
- 三個權限和角色的對應由 `core` 的 migration 放（`security/authorization.md`〈內建的角色〉）。

## Backend

- [ ] AC-0018-01 一開始：`getZoneMatrix` 回 `matrixVersion` 0、`defaultPolicy` 是 `undefined`、`cellCount` 0、`hasPendingChange` 是假的，沒有 `effectiveAt`。資料表裡矩陣只有一列；用測試的輔助類別再放一列被拒絕。
- [ ] AC-0018-02 起草：資安人員用規格〈例子〉第 1 版的六格叫 `createZoneMatrixChange`（`baseVersion` 0），回 201 和 `ETag`；狀態 `draft`、`cellCount` 6、`isStale` 是假的。`getZoneMatrixChange` 讀回來：六格的來源和目的帶著區域的代碼和名稱（外面的那一邊 `kind` 是 `outside`）、政策、服務、理由；每一格都沒有 `before`。`getZoneMatrix` 還是第 0 版、`hasPendingChange` 是假的。
- [ ] AC-0018-03 服務會整理：一格送 tcp/81、tcp/80、tcp/8050-8200、tcp/8000-8100、udp/53、icmp、協定號碼 50，讀回來是 tcp/80-81、tcp/8000-8200、udp/53、icmp、協定號碼 50，照這個順序。tcp/443 那一段帶著 `name` 是 `https`。
- [ ] AC-0018-04 內容不合規則：規格〈規則和錯誤碼〉第二張表除了 `zone-matrix.looser-than-above` 以外的每一列各送一次（`zone-matrix.endpoint-invalid`、`zone-matrix.zone-not-found`、`zone-matrix.zone-retired`、`zone-matrix.outside-to-outside`、`zone-matrix.cell-repeated`、`zone-matrix.services-required`、`zone-matrix.services-not-allowed`、`zone-matrix.note-not-allowed`、`zone-matrix.service-invalid`），回 422 `zone-matrix-change.content-invalid`，`errors` 的 `pointer` 和 `code` 和表上一樣；沒有多出變更。一次送三格各有一個錯，三個都在。
- [ ] AC-0018-05 來源或目的有錯的那一格不往下看：區域不存在的那一格同時是限制卻沒有服務，`errors` 裡它只有 `zone-matrix.zone-not-found`。
- [ ] AC-0018-06 停用的區域：對一個停用的區域設一格，是 `zone-matrix.zone-retired`；拿掉它原本的格子（`unset`）可以。內建的「未分區」可以當來源或目的。
- [ ] AC-0018-07 和現在一樣的不留：第 1 版生效之後（測試用輔助類別直接放），送三格：一格和現在一模一樣（服務換個順序、拆成兩段寫）、一格 `unset` 一對本來就沒有格子的、一格真的有改。回 201，`cellCount` 是 1。三格都和現在一樣時回 422 `zone-matrix-change.no-change`。
- [ ] AC-0018-08 `before`：第 1 版生效之後，起草把「新竹到機房」改成封鎖、把「外面到對外服務區」拿掉。讀回來，兩格的 `before` 是它們現在的政策和服務。
- [ ] AC-0018-09 照哪一版寫的：矩陣是第 1 版時，`baseVersion` 給 0，回 409 `zone-matrix-change.stale`。草稿存好之後矩陣變成第 2 版：`getZoneMatrixChange` 的 `isStale` 是真的；`replaceZoneMatrixChange` 帶 `baseVersion` 2 存一次之後是假的，內容照第 2 版重新檢查過。
- [ ] AC-0018-10 換掉和刪掉：作者帶 `If-Match` 用另一組格子換掉草稿，讀回來是新的那一組；刪掉之後是 404。沒帶 `If-Match` 是 428，版本不對是 412。
- [ ] AC-0018-11 只有作者、只有草稿：另一個有 `connectivity:write` 的人讀、換掉、刪掉別人的草稿，都是 404 `zone-matrix-change.not-found`，和不存在的識別碼一樣。`listZoneMatrixChanges` 沒有別人的草稿，`totalSize` 也不算；`isMine` 和 `state` 兩個條件有用。
- [ ] AC-0018-12 `defaultPolicy`：一份只帶 `defaultPolicy` 是 `block`、沒有格子的變更存得起來；讀回來有 `defaultPolicy` 和 `defaultPolicyBefore`，清單上 `setsDefaultPolicy` 是真的。帶的值和現在一樣、也沒有格子時回 422 `zone-matrix-change.no-change`。
- [ ] AC-0018-13 誰能做：六個操作沒登入都是 401；沒有 `connectivity:read` 讀是 403；只有 `connectivity:read` 的人起草是 403，而且 body 不合契約時也是 403。501 格、一格 101 個服務、埠號 0 和 65536，各回 400。
- [ ] AC-0018-14 不照資料範圍：資料範圍只有「台北」的資安人員起草得了「外面到對外服務區」這一格，讀回來看得到對外服務區的名稱。
- [ ] AC-0018-15 稽核和讀取：建立、換掉、刪掉各多一筆稽核紀錄，種類 `zone-matrix-change`，建立和換掉的帶著每一格的來源、目的和設成什麼。`getZoneMatrixChange` 之後多一筆讀取紀錄。被拒絕的不留。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0018 smc-backend` 的輸出。
