# 04: 到期和續期

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03；FEAT-0023 的票 01（每小時的工作）。只動 smc-backend。

**What to build:** 規則的到期；`isExpiringSoon`；`renewMuteRule`；清掉結束很久的 `mute_match`。

## 不能動的

- 到期不等人按；到期日那一天整天還有效（UTC 的日期）。
- 要把到期日往後只有續期這一條路；續期一定有說明、算次數。
- 天數都是設定值。

## Backend

- [ ] AC-0025-31 到期：規則一到期日 2027-03-01。時鐘是 3 月 1 日時跑工作：還是 `active`。3 月 2 日跑：`state` 是 `expired`、`isEnabled` 還是 true；稽核一筆，「誰」是工作的名稱。套用跑完：L1、L2 的處置回到 `none`，`matchedCount` 是 0。
- [ ] AC-0025-32 到期了的不能改：對 `expired` 的規則 `replaceMuteRule`：409 `mute-rule.expired`，包含只想停用它。讀和列照常。
- [ ] AC-0025-33 快到期：時鐘是 2027-01-29 時規則一的 `isExpiringSoon` 是 false；1 月 30 日：true。停用的、到期的一律 false。`listMuteRules` 帶 `isExpiringSoon=true` 只回快到期的。設定值改成 7 天：2 月 22 日才算。
- [ ] AC-0025-34 續期：2 月 10 日續規則一到 2027-06-01、寫了說明：`expiresOn` 換了、`renewalCount` 是 1、`lastRenewalNote` 是那段說明、`isExpiringSoon` 變成 false。稽核一筆：新舊到期日、說明的長度。沒有說明由平台回 400。
- [ ] AC-0025-35 續期的日期：新的到期日和原本一樣或更早：422，`/expiresOn` 的 `mute-rule.expiry-not-later`。離今天超過 365 天：`mute-rule.expiry-too-far`。
- [ ] AC-0025-36 到期之後續：3 月 5 日續已經到期的規則一到 2027-06-01：`state` 回到 `active`，套用跑完重新蓋住 L1、L2（新的兩列）。停用的規則續了還是 `disabled`。
- [ ] AC-0025-37 續期的人：區域在範圍內、有 `exception:write` 的人都可以續，不限負責的人；範圍外的 404；沒帶 `If-Match` 428、版本不對 412。
- [ ] AC-0025-38 清舊的：結束超過 90 天的 `mute_match` 被每小時的工作刪掉；還沒結束的、結束不到 90 天的留著。工作跑兩次結果一樣。`renewMuteRule` 沒登入 401、沒有 `exception:write` 403。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0025 smc-backend` 的輸出。
