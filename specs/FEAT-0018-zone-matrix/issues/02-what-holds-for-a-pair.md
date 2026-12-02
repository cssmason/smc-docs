# 02: 一對區域算數的是什麼；只能更嚴

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01。只動 smc-backend。

**What to build:** 把管得到一對區域的每一格合起來的計算，和「下層的格子不能比上面寬」的檢查；`lookupZoneMatrix`、`listZoneMatrixCells`。這一張票做完，MVP-5 那條底線（下層只能更嚴）在矩陣上成立。

## 不能動的

- 計算只有一個地方實作，不碰資料庫，在模組裡有單元測試；`lookupZoneMatrix`、存變更時的檢查、`impact`、`isEffective` 都用它。
- 上面每一格都算數、取最嚴的；不是只看最近的一格（MATRIX-Q15）。
- 檢查用的是「這份變更核准之後」的矩陣：同一份變更裡上層的新值算數。
- 變更沒有提到的格子不檢查、不改寫。
- 整張現在的格子可以一次讀進來算，不要一對一對查資料庫。

## Backend

- [ ] AC-0018-16 規格〈例子〉「一對區域算數的是什麼」那張表（單元測試）：十一列每一列的政策、服務、`origin`、`fromCells`、`cellsBelowCount` 和表上一樣。
- [ ] AC-0018-17 規格〈例子〉「再訂一格，後端收不收」那張表（單元測試）：十一列每一列收不收和表上一樣。
- [ ] AC-0018-18 上面兩格說的不一樣（單元測試）：加上「台北到內網」那一格之後，台北到機房算數的是限制 tcp/443，`origin` 是 `combined`，`fromCells` 是那兩格。兩格一個服務都不重疊時，算數的是封鎖。
- [ ] AC-0018-19 `lookupZoneMatrix`：第 1 版生效之後，問來源「外面、台北、新竹」和目的「機房、外面」，回六筆，順序是來源照給的、每個來源底下目的照給的；每一筆和規格的表一樣。外面到外面那一筆是 `none`。`abovePolicy`：新竹到機房是限制 tcp/22、tcp/443、tcp/3389、tcp/8000-8100；外面到對外服務區是 `none`。
- [ ] AC-0018-20 問一個服務：台北到機房問 tcp/22，`isServiceAllowed` 是真的；問 tcp/9000 是假的；問 tcp/8050 是真的。外面到台北問 tcp/443 是假的。台北到新竹（沒有政策）沒有這一欄。
- [ ] AC-0018-21 比上面寬被擋下：經過 HTTP 起草「台北到機房：允許」，回 422，`errors` 是 `/cells/0/policy` 的 `zone-matrix.looser-than-above`；起草「台北到機房：限制 tcp/22」是 201。
- [ ] AC-0018-22 同一份變更裡的上層算數：一份變更同時把「辦公室到機房」改成限制 tcp/22、tcp/443，並設「台北到機房：限制 tcp/3389」：台北那一格被擋下（3389 不在新的上層裡）。把台北那一格改成 tcp/22 就存得起來。
- [ ] AC-0018-23 上層後來改嚴：起草把「辦公室到機房」改成封鎖。存得起來；`impact.overshadowedCount` 是 1，`overshadowed` 是新竹到機房。用 `lookupZoneMatrix` 帶這份草稿的 `changeId` 問新竹到機房：封鎖、`inherited`、`hasOwnCell` 是真的、`isOwnCellEffective` 是假的。不帶 `changeId` 問，還是限制 tcp/443。
- [ ] AC-0018-24 `defaultPolicy` 是 `block` 時（測試直接放）：機房到對外服務區是封鎖、`origin` 是 `default`；台北到台北是允許、`same-zone`。
- [ ] AC-0018-25 `listZoneMatrixCells`：第 1 版的六格，照來源和目的的名稱排；`sourceZoneId`、`destinationZoneId`、`policy`、`hasOutside` 各自有用；`involvesZoneId` 給「辦公室」回辦公室到機房、新竹到機房，以及來源或目的是內網的那三格。每一格有 `sinceVersion`、`changeId`、`isEffective`。AC-0018-23 那份變更核准之後，`isEffective=false` 只回新竹到機房。
- [ ] AC-0018-26 問的請求不合規則：不存在的區域、`kind` 是 `zone` 沒有 `zoneId`、`tcp` 的服務沒有埠、`matrixVersion` 和 `changeId` 一起給（`zone-matrix-lookup.version-and-change`）、別人的草稿當 `changeId`（`zone-matrix-change.not-found`）、不存在的版次（`zone-matrix.version-not-found`），各回 422 `zone-matrix-lookup.content-invalid`，`errors` 和規格寫的一樣。41 個來源回 400。
- [ ] AC-0018-27 誰能問、留紀錄：兩個操作沒登入 401、沒有 `connectivity:read` 403。資料範圍只有「台北」的人問得到對外服務區到機房，也列得出整張的六格。`lookupZoneMatrix` 之後多一筆讀取紀錄（種類 `zone-matrix`）；`listZoneMatrixCells` 之後多一筆，帶這一頁每一格的識別碼。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0018 smc-backend` 的輸出。
- 一次量測，只附數字：400 個區域（四層）、2,000 格的矩陣，一次問 40 乘 40 對要多久。
