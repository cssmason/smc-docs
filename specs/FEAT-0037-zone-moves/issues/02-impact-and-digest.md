# 02: 影響：`core` 自己算的那一半、問各模組的介面、摘要

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01；FEAT-0002 的票 03、04（網段、指派）；FEAT-0004 的票 06（群組的指派）；FEAT-0007 的票 04（資產）；FEAT-0026 的票 02（貼標籤和定關鍵度的規則）。只動 smc-backend。

**What to build:** `getZoneMoveImpact`；`getZoneMove` 對等確認的搬移多回 `impact`；`core` 公開的介面（暫名 `ZoneMoveImpactSource`）和 `core` 自己的那一行；兩條線的計算；摘要。

## 不能動的

- 兩條線（搬之前、搬之後往上的每一層）只在一個地方算，是不碰資料庫的計算。
- `core` 不讀別的模組的表；別的模組的數字只從介面來。
- 一個實作答不出來，整個回應失敗；不回少一塊的影響。
- 數量那一類的筆數不進摘要。
- 影響的內容和人的名字不進 log。

## Backend

- [ ] AC-0037-16 `getZoneMoveImpact`，規格〈例子〉：`zoneCount` 2、`segmentCount` 3、`assetCount` 4。退場的、併入別台的資產不算；停用的區域算在 `zoneCount` 裡。
- [ ] AC-0037-17 誰看得到：〈例子〉的六個人和一個群組，`losingSightCount` 1（小陳），`gainingSightCount` 2（小林、群組 `dc-ops`）；小王、小張、小李不在兩邊。人有 `subjectName`，群組排在人的後面。
- [ ] AC-0037-18 六十個人指派在辦公室：`losingSightCount` 是 60，`subjectsLosingSight` 是 50 個。
- [ ] AC-0037-19 `asset-rules-affected`：〈例子〉是 2。關掉的規則不算；條件提到內網的不算；條件沒有區域的不算。
- [ ] AC-0037-20 介面：測試放兩個假的實作，各回一行有指紋的、一行沒有的。回應的 `lines` 是 `core` 的一行加這四行，模組、代碼、筆數、`isCountCapped` 原樣（其中一行是 10000 和 true）；`calculatedAt` 是這一次的時間。
- [ ] AC-0037-21 其中一個實作丟例外：500 `server.error`，沒有只帶另一個實作的回應。
- [ ] AC-0037-22 摘要：同樣的東西算兩次一樣；兩個實作的順序對調一樣；有指紋的那一行指紋變了不一樣；沒有指紋的那一行筆數變了一樣；多一個會新看得到的對象不一樣；多一台資產、多一個網段一樣；換一個要去的上層不一樣。是 64 個十六進位的字。
- [ ] AC-0037-23 `getZoneMoveImpact` 的規則和提出的是同一組（挑三條，各回同樣的碼）；路徑上的區域不存在 404 `zone.not-found`；兩個參數都給或都沒給 422 `zone-move.target-invalid`。有別的搬移在等的時候照樣回 200。呼叫之後沒有多一筆搬移、沒有稽核。沒登入 401、只有 `core:read` 403。
- [ ] AC-0037-24 `getZoneMove`：等確認的帶 `impact`，和同一刻的 `getZoneMoveImpact` 每一欄一樣、`digest` 一樣；退回和撤回的沒有 `impact`。
- [ ] AC-0037-25 讀取紀錄：`getZoneMove` 一筆（種類 `zone-move`、帶區域），`getZoneMoveImpact` 一筆（種類 `zone`）；`listZoneMoves` 沒有。
- [ ] AC-0037-26 兩條線的計算（模組裡的單元測試）：同一個上層底下換、換到另一棵樹、搬到最上層、最上層搬到別人底下、搬的區域底下有三層，各算出「那裡」「不再在上面的」「開始在上面的」「搬完最深到第幾層」。
- [ ] AC-0037-27 不照呼叫的人的資料範圍：有 `core:admin`、資料範圍是空的的人拿到的每一個數字和名單，和範圍是全部區域的人一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0037 smc-backend` 的輸出。
- 要附的數字，不當門檻：`getZoneMoveImpact` 在 1,000 個區域、30 萬台資產、兩千筆指派的資料上，搬一個區域、十一個、一百一十一個各多久（量測在 SQL 這一層是資產 0.5 到 12 毫秒、誰看得到 1 毫秒以內）。
