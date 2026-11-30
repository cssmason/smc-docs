# 04: 快到期，和清單多的條件

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01（票 03 的 `latestRenewalState` 做了之後補 AC-0023-36）。只動 smc-backend。

**What to build:** `isExpiringSoon`（欄位和條件）；`sort=approvedUntil`；清單和明細上的 `endedAt`、`closeReason`；清單的條件改成引用共用的參數。

## 不能動的

- 快到期是讀的時候算的，不存、不是狀態。
- 30 天是設定值。
- 清單原本的條件和預設的順序不變。

## Backend

- [ ] AC-0023-35 快到期：時鐘是 2026-12-15 時丙（核准到 2027-01-15）的 `isExpiringSoon` 是 false；12-16：true。乙（到 2027-02-03）從 2027-01-04、甲（到 2027-03-01）從 2027-01-30。不是生效中的一律是 false。
- [ ] AC-0023-36 有續期的：丙² 在等：丙還是 true、`latestRenewalState` 是 `pending`。丙² 生效：false。丙² 被駁回：true。
- [ ] AC-0023-37 篩選和順序：`isExpiringSoon=true` 只回快到期的；`false` 回其餘的。`sort=approvedUntil`：生效中的在前、最快到期的在最上面，其餘照預設的順序接在後面。`isMine=true` 加 `isExpiringSoon=true` 是自己快到期的。
- [ ] AC-0023-38 設定值：`smc.exception.expiring-soon-days` 是 7 時，丙從 2027-01-08 才算快到期。
- [ ] AC-0023-39 清單的欄位：每一筆有 `renewalCount`；續期的有 `renewalOf`；結束了的有 `endedAt`，`closed` 的有 `closeReason`。`state` 給 `expired`、`revoked`、`closed` 各濾得出來。
- [ ] AC-0023-40 原本的條件照樣：`state`、`kind`、`severity`、`isMine`、`isAwaitingMe`、`isConditional`、`subjectKind` 加 `subjectId`、`findingId`、`zoneId`、`withinZoneId` 每一個各有一個測試在這一份的契約下通過；不帶 `sort` 時順序和 FEAT-0022 寫的一樣。
- [ ] AC-0023-41 誰能讀：帶新條件的清單沒登入 401、沒有 `exception:read` 403；資料範圍只有新竹的人帶 `isExpiringSoon=true` 看不到台北快到期的。`sort` 給不認得的值由平台回 400。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0023 smc-backend` 的輸出。
