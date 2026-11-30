# 04: 範本、有名稱的服務、矩陣上的區域

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01。只動 smc-backend。

**What to build:** `listZoneMatrixTemplates`、`listNetworkServices` 和放內建資料的 migration；`listZoneMatrixZones`：畫矩陣的列和欄要用的區域。

## 不能動的

- 範本講的是角色，不是區域；它不會自己變成任何格子。
- 範本和服務的內容照規格〈範本〉〈有名稱的服務〉；內容是資料，由 migration 放。
- 範例和內建的資料裡沒有任何公司的區域名稱或位址。

## Backend

- [ ] AC-0018-41 範本：`listZoneMatrixTemplates` 回三個，代碼是 `block-all`、`three-tier`、`office-plant`，各有名稱和說明。每個範本的角色和格子和規格〈範本〉的表一樣；每個範本剛好有一個 `isOutside` 的角色；`block-all` 的 `zones` 到 `zones` 是封鎖。
- [ ] AC-0018-42 範本的格子本身合規則：每個範本，替每個角色各指定一個區域、展開成格子（同一個區域到自己的不產生），在一張空的矩陣上起草，都存得起來。
- [ ] AC-0018-43 有名稱的服務：`listNetworkServices` 照名稱排，有 `ssh`（tcp/22）、`https`（tcp/443）、`dns`（udp/53 和 tcp/53 兩段）、`rdp`（tcp/3389）；每一個的每一段都是合規則的服務；同一段不會屬於兩個名稱。
- [ ] AC-0018-44 名稱只是顯示：一格的服務是 tcp/53 和 udp/53，讀回來兩段的 `name` 都是 `dns`；只有 tcp/53 一段時也帶 `dns`；tcp/50-60 這一段沒有名稱。
- [ ] AC-0018-45 誰能讀：三個操作沒登入 401、沒有 `connectivity:read` 403。
- [ ] AC-0018-46 矩陣上的區域：`listZoneMatrixZones` 不帶條件回最上層的區域（對外服務區、內網、內建的「未分區」），照名稱排，每一筆有代碼、名稱、`hasChildren`、`isRetired`；帶 `parentZoneId` 是內網，回辦公室和機房。資料範圍只有「台北」的人拿到的一樣：整棵樹的名稱他都看得到，別的看不到（這個操作不回網段、資產或任何別的欄位）。`q` 給「新」找得到新竹，不管它在第幾層；`q` 和 `parentZoneId` 一起給、`parentZoneId` 不存在，回 422 `zone-matrix-zones.query-invalid`；`q` 只有一個字回 400。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0018 smc-backend` 的輸出。
