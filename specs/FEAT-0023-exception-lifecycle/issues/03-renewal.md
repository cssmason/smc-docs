# 03: 續期

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01；FEAT-0022 的票 02 到 05。只動 smc-backend。

**What to build:** `createExceptionRequest`、`replaceExceptionRequest`、`previewExceptionRequest` 的 `renewalOf`；續期的規則；第幾次；超過次數多一關和要補償控制；`latestRenewalId` 和 `latestRenewalState`；清單的 `isRenewal`、`minRenewalCount`、`renewalOf` 三個條件。

## 不能動的

- 續期是一張新的申請，重新走完簽核。沒有任何一關因為原本那一張核准過而跳過。
- 沒有「改日期」的操作。
- 原本那一張不因為續期而改變：它照自己的日期到期。
- 申請人不能決定自己的續期（AUTHZ-20），和任何申請一樣。
- 別人的草稿不會從 `latestRenewalId` 露出來。

## Backend

- [ ] AC-0023-22 申請續期：1 月 5 日替丙建立丙²（`renewalOf` 是丙、申請到 2027-03-15）：201，`renewalOf` 是丙、`renewalCount` 是 1，有自己的識別碼，還沒有編號。丙² 的申請人讀丙：`latestRenewalId` 是丙²、`latestRenewalState` 是 `draft`；別人讀丙：沒有這兩欄。
- [ ] AC-0023-23 續期的規則（規格〈續期〉那張表每一列一個）：`renewalOf` 不存在、看不到：`/renewalOf` 的 `exception-request.renewal-not-found`，而且不往下檢查。那一張是 `pending`、`rejected`、`revoked`、`closed`：`exception-request.renewal-not-allowed`。依據不一樣：`/subject` 的 `exception-request.renewal-subject-differs`。範圍的種類不一樣、區域不一樣、多列了一筆發現、服務不一樣：`/scope` 的 `exception-request.renewal-scope-differs`；少列一筆發現可以。
- [ ] AC-0023-24 重新簽核：丙² 送出：有自己的編號、`round` 是 1、關卡照政策重排（一關沒有群組，再一關條件式）。丙² 的申請人不能決定丙²（403 `exception-request.approver-is-requester`）；核准過丙的人可以決定丙²。（MVP-6 的出場條件 ③）
- [ ] AC-0023-25 續期的期限：丙² 在 1 月 10 日最後一關核准：`approvedUntil` 是 2027-03-15。另一張申請到 2027-12-31 的續期（沒有要求超過上限）同一天核准：到 2027-07-09（核准那天起 180 天），不是從丙的到期日起算。
- [ ] AC-0023-26 到期之後還能續：丙在 1 月 16 日到期、沒有續期。時鐘是 2 月 14 日時建立續期：可以。2 月 15 日：`exception-request.renewal-not-allowed`。`smc.exception.renewal-window-days` 是 0 時，到期之後就不能續。
- [ ] AC-0023-27 第幾次：丙² 是 1、續丙² 的丙³ 是 2、續丙³ 的丙⁴ 是 3。清單帶 `minRenewalCount=2` 回丙³、丙⁴；`isRenewal=false` 沒有它們三張；`renewalOf` 給丙回丙²。每一張的 `getExceptionRequest` 都有 `renewalCount`。（MVP-6 的出場條件 ③）
- [ ] AC-0023-28 超過次數多一關：預設的政策最多 2 次。丙³ 的關卡和丙一樣；丙⁴ 最後一關的原因是 [`conditional-scope`、`renewals-exceeded`]。指名發現的例外（本來只有一關）第 3 次續期：多一關，原因是 [`renewals-exceeded`]。對外服務區高的政策最多 1 次：己³（第 2 次）就多這個原因，那一關給 `ciso-office`。
- [ ] AC-0023-29 超過次數要補償控制：丙⁴ 是等待維護、沒有列補償控制：試算的 `blockers` 有 `/compensatingControls` 的 `exception-request.field-required`；送出回 422。列了一條：可以送出。誤判的續期超過次數：不用列。
- [ ] AC-0023-30 同時只有一張：丙² 在等的時候，另一個人替丙建立第二張續期的草稿：可以；送出：409 `exception-request.renewal-exists`。兩張同時送出：一個成功、一個 409。丙² 被駁回之後：另一張可以送出。資料庫這一層：第二筆在等的續期被唯一索引拒絕。
- [ ] AC-0023-31 原本那一張不動：丙² 生效之後丙還是 `active`、`approvedUntil` 還是 2027-01-15；V1 兩張都蓋（兩張的 `coveredCount` 都是 1），照丙；丙到期之後照丙²。丙² 被駁回：丙和 V1 都沒有變。
- [ ] AC-0023-32 `latestRenewalId`：丙² 送出之後，看得到丙的人讀丙：`latestRenewalId` 是丙²、`latestRenewalState` 是 `pending`；核准之後是 `active`。丙² 被收回或駁回：兩欄沒有了；之後又有一張新的續期送出：指到新的那一張。
- [ ] AC-0023-33 誰可以續：不是丙的申請人、資料範圍有機房的資安人員替丙續期：可以，丙² 的申請人是他。沒有資料範圍的任務處理人員續自己那張指名發現的例外，那幾筆發現已經不在他的任務裡：可以。他續別人的例外：`exception-request.renewal-not-found`。
- [ ] AC-0023-34 試算和稽核：`previewExceptionRequest` 帶 `renewalOf` 回 `renewalCount` 和重排的關卡；續期的規則不合時回 422，和建立同一批檢查。建立續期的稽核紀錄有 `renewalOf` 和第幾次。換掉草稿時 `renewalOf` 可以拿掉（變成一般的申請，`renewalCount` 回到 0）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0023 smc-backend` 的輸出。
