# 01: 到期，和例外結束時做的事

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0022 的票 05（生效、寫回處置）；平台的前置工作第 1、2 項（背景的工作怎麼排、測試把「今天」往後撥）。只動 smc-backend。

**What to build:** 到期的背景工作；「結束之後」那一段（`coverage` 記下結束、重新算每一筆發現照哪一張、寫回、歷程和稽核），撤銷、自己結束、問題都修好了（票 02）都用它；`exception.request` 多 `ended_at`、`close_reason`；`listExceptionCoverage` 對結束了的例外回什麼。

## 不能動的

- 到期不等人按；也不提前：核准到的那一天整天都還有效（UTC 的日期）。
- 例外結束不改發現的狀態：還在的還是還在。
- 「照哪一張」只有 FEAT-0022 的那一段，不另外寫。
- 工作用系統身分，範圍明確給（AUTHZ-17）；一張一個交易。
- 發現回到哪一張任務、期限怎麼算不在這一份。

## Backend

- [ ] AC-0023-01 到期：丙核准到 2027-01-15。時鐘是 2027-01-15 時跑工作：還是 `active`。時鐘是 2027-01-16 時跑：`expired`、`endedAt` 有值。歷程一筆 `expired`，「誰」是 `exception.expiry`；稽核一筆（結束時蓋住 1 筆、其中 1 筆還在）。（MVP-6 的出場條件 ①）
- [ ] AC-0023-02 一張一個交易、不重複：三張同時到期，其中一張寫回時失敗：另外兩張照樣到期，失敗的那一張下一次再做。再跑一次工作，已經到期的沒有多一筆歷程。工作和撤銷同時碰同一張：只結束一次，歷程只有一筆結束的。
- [ ] AC-0023-03 發現不再有例外：丙到期之後（沒有續期）V1 的 `disposition` 是 `none`，`disposition_ref` 和 `rate_effect` 是空的；V1 的 `state` 還是 `open`；發了一個 `smc.core.finding-disposition-changed`。丙的 `coverage` 那一列有結束的時刻。（MVP-6 的出場條件 ①、③）
- [ ] AC-0023-04 還有別張蓋著：甲結束之後 F1 改成照戊（`rate_effect` 從 `compliant` 變成 `none`，`disposition` 還是 `excepted`）。丙到期而丙² 生效中：V1 改成照丙²；到期的那個交易前後任何一刻讀 V1 都是 `excepted`。
- [ ] AC-0023-05 結束之後的清單：`listExceptionCoverage` 對到期的丙回 V1：`isOpen` 是 true、有 `endedAt`、`isGoverning` 是 false；`isOpen=true` 濾得出還在的。`coveredCount` 停在結束時的數字；之後 V1 解決了，`coveredCount` 不變、那一筆的 `isOpen` 變成 false。
- [ ] AC-0023-06 結束了就不能動：`expired`、`revoked`、`closed` 的例外上，換掉、送出、收回、四個決定、改派、撤銷、自己結束都是 409，代碼是各自的那一個。訂閱者不再替它多蓋發現：戊到期之後登記一筆符合它範圍的發現，不被蓋。
- [ ] AC-0023-07 第一次跑：三張生效中、核准到的日子已經過了好幾天的例外，工作第一次跑全部到期，各一筆歷程和稽核。
- [ ] AC-0023-08 工作的身分和 log：沒有給範圍時工作一張都找不到（不是「預設全部」）。log 只有例外的識別碼和編號，沒有標題和理由。兩個程式同時跑這個工作：每一張只到期一次。
- [ ] AC-0023-09 資料庫這一層：`ended_at` 在 `active` 的列上寫不進去；`close_reason` 在不是 `closed` 的列上寫不進去；`closed` 的列沒有 `close_reason` 也寫不進去。
- [ ] AC-0023-10 量：一張蓋住 5,000 筆的例外到期，那一個交易在本機量到的時間附在票上（含寫回發現和事件）；和 FEAT-0022 的 AC-0022-58 的數字放在一起比。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0023 smc-backend` 的輸出；AC-0023-10 量到的時間和機器。
