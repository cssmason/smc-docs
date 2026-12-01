# 03: 試算一份變更

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；FEAT-0013 的票 03、04（比對的那一段程式、結果）；FEAT-0011 的票 02、05（變更的送出、算核准之後哪些區域生效和各區域的值的那一段）。只動 smc-backend。

**What to build:** 對一份還沒核准的變更按「試算」：這條控制項會適用的每一台設備，用變更裡的檢查和核准之後那個區域會有的值評一次，和它現在的結果比，回答「會多出幾台不合格、少了幾台、是哪些」。它在背景跑，看得到進度；送出變更時自動算一次。試算不影響任何算數的東西。

## 不能動的

- 契約：只實作 `startControlChangeTrial`、`getControlChangeTrial`、`listControlChangeTrialResults`；不改契約。
- 比對用 FEAT-0013 的那一段；「核准之後哪些區域生效、各區域的值是多少」用 FEAT-0011 算 `impact` 的那一段。兩樣都不另外寫一份。
- 試算不寫評估結果、不登記也不解決發現、不動快照上的評估時間、不留稽核紀錄。
- 試算算的是每一台會適用的設備，用系統身分、帶著全部區域；讀的時候靠 `compliance.control_change_trial_result` 的 row policy，每個人只看得到、只數得到自己資料範圍內的。
- 試算的結果裡沒有設定的片段，只有個數。
- 一份變更只留最後一份試算。

## Backend

- [ ] AC-0014-19 開始和跑完：對一份草稿（作者自己）`startControlChangeTrial`，回 202 和那一份試算，`state` 是 `queued`；`getControlChangeTrial` 看得到 `deviceCount` 和 `evaluatedCount` 往上走；跑完是 `finished`、有 `finishedAt`，`evaluatedCount` 等於 `deviceCount`。對一份已經送出的變更也可以。
- [ ] AC-0014-20 六種情況：準備七台設備，各落在規格〈試算〉那張表的一列（第一列和第四列各有「沒有結果」的一台）：現在合格而會不合格、現在沒有結果而會不合格、現在不合格而會合格、兩邊都不合格、兩邊都合格、會評估不了、核准之後不再適用。試算的每一筆 `transition`、`outcomeBefore`、`outcomeAfter`、`errorReason`、`evidenceCount` 和預期的一樣；六個數字和清單對得起來。現在是評估不了的那一台照「沒有結果」算。
- [ ] AC-0014-21 用的是變更裡的東西：變更把一個參數的預設值改嚴，某個區域自己另外訂了更嚴的值；試算裡每一台用的是「核准之後那個區域會有的值」。變更替一種原本沒有檢查的平台加了一組檢查：那種平台的設備從「沒有結果」變成合格或不合格。變更把控制項新綁到一個區域：那個區域的設備出現在試算裡。變更之後沒有任何檢查：現在有結果的設備都是 `no-longer-applicable`。
- [ ] AC-0014-22 不動任何算數的東西：試算前後逐一比對，每一筆評估結果（包含資料庫裡的 `version`）、每一筆發現、每一份快照的 `evaluatedAt`、稽核紀錄的筆數都沒有變；沒有多發任何事件；`listEvaluationRuns` 沒有多一筆。
- [ ] AC-0014-23 和真的一樣：同一批資料，試算說的每一台的 `outcomeAfter`，和核准這份變更、重評之後那一台真的結果一樣；`no-longer-applicable` 的那幾台，核准之後結果沒有了。
- [ ] AC-0014-24 誰看得到：草稿的試算只有作者讀得到，別人是 404 `control-change.not-found`；送出之後有 `compliance:read` 的人都讀得到。兩個資料範圍不同的人讀同一份：`deviceCount` 一樣，六個數字各自只算他看得到的設備，看不全的那個人 `isPartial` 是真的；`listControlChangeTrialResults` 各自只有自己範圍內的設備。範圍是空的人六個數字都是 0。
- [ ] AC-0014-25 `listControlChangeTrialResults`：會多出不合格的在最前面，接著是兩邊都不合格、會評估不了、會變合格、不再適用、兩邊都合格；同一種裡照區域、再照資產。可以分頁；`transition`、`zoneId` 和 API-39 的三個條件各自有效。留讀取紀錄：記在資產上，這一頁每一台的識別碼和區域。還在跑的試算讀得到已經算完的那幾台。
- [ ] AC-0014-26 送出時自動開一份：`submitControlChange` 成功之後，那份變更有一份 `isAutomatic` 是真的試算在跑；送出被拒絕時沒有。退役的變更送出時不開。收回再送出，開新的一份、舊的結果沒有了。
- [ ] AC-0014-27 被擋下的情況：試算還在跑時再開：409 `control-change-trial.running`。變更已經核准或退回：409 `control-change-trial.change-decided`，最後那一份還讀得到。退役的變更：409 `control-change-trial.not-applicable`。從來沒有試算過：`getControlChangeTrial` 和 `listControlChangeTrialResults` 回 404 `control-change-trial.not-found`。變更不存在：404 `control-change.not-found`。
- [ ] AC-0014-28 還算不算數：試算之後變更的內容改了（`replaceControlChange`），`isOutdated` 是真的；這條控制項另一份變更先核准了，是真的；試算超過一天（換時鐘），是真的。都沒有發生時是假的。
- [ ] AC-0014-29 只留最後一份、過期就清：開新的一份時，上一份的結果一筆都不剩。變更決定之後第 8 天，每天那一次把它的試算和結果刪掉，之後 `getControlChangeTrial` 回 404。第 6 天還在。刪掉變更的草稿（FEAT-0011 的 `deleteControlChange`）時，它的試算和結果跟著沒有了。
- [ ] AC-0014-30 權限和資料庫：三個操作各有 401 和 403。唯讀的人讀得到送出的變更的試算、開不了；任務處理人員都是 403。`compliance.control_change_trial_result` 在資料庫層的測試：沒有設範圍讀到 0 筆；範圍裡沒有那個區域寫不進去。試算一批帶著獨一無二的字的設定之後，那些字不在試算的任何一張表和 log 裡。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0014 smc-backend` 的輸出。
- 一次量測，只附數字，從 HTTP 量：一條控制項對 1,000 台和 10,000 台各試算多久（每台的設定約 1,500 行）；`getControlChangeTrial` 和 `listControlChangeTrialResults` 第一頁在範圍是 1 個、20 個、100 個、全部區域時各多久。規格寫的參考數字是一台 1 毫秒、不含讀設定；差很多的話停下來說明。
