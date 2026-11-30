# 04: 發現、只觀察和算數

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03；FEAT-0018 的票 03（變更的送出和核准）；FEAT-0005 的票 02（登記發現的入口）。AC-0020-37 另外要 FEAT-0016 的票 03。只動 smc-backend。

**What to build:** 矩陣的兩個設定（`enforcement`、`violationSeverity`）：`zone_matrix` 多兩欄、變更可以帶、核准時生效；違規登記和解決發現；替 `zone-matrix` 實作 `FindingSubjectSource`。

## 不能動的

- 登記和解決發現和寫違規在同一個交易；只用 `core` 給 `connectivity` 的那一組入口。
- 只觀察的時候不登記任何發現。
- `unconfirmed` 的違規不動它的發現。
- 嚴重度只交給 `core` 當「來源給的嚴重度」；分數不在這裡算（`AGENTS.md` 底線 5）。
- 自己送出的變更不能自己核准（FEAT-0018 的規則，這一張不能弄壞）。

## Backend

- [ ] AC-0020-34 一開始：`getZoneMatrix` 的 `enforcement` 是 `observe`、`violationSeverity` 是 `high`。
- [ ] AC-0020-35 只觀察：〈例子〉比完，三筆違規都沒有 `findingId`；`core.pub_finding` 沒有種類是 `connectivity` 的發現。
- [ ] AC-0020-36 改成算數：一份只帶 `enforcement` 是 `enforce`、沒有任何格子的變更，起草、送出、另一個人核准。矩陣多一版，`enforcement` 是 `enforce`；設備重新比完之後三筆違規各有一筆發現：種類 `connectivity`，鍵照規格，區域是機房、對外服務區、台北，資產是 `fw-edge-01`，依據是 `zone-matrix` 和矩陣的識別碼，來源給的嚴重度是 `high`，資料的時間是那份規則的 `collectedAt`。
- [ ] AC-0020-37 進得了任務：把 `r-109` 的那筆發現用 FEAT-0016 的 `createFindingTaskBatch` 開成任務，成功。任務上的依據有編號 `ZONE-MATRIX`、名稱、說明和怎麼修；發現的標題裡有 `r-109`、「外面」、「台北」、`tcp/22`。只因為群組看得到這張任務、沒有 `connectivity:read` 的人讀得到這兩樣。（MVP-5 的第三個出場條件）
- [ ] AC-0020-38 變更裡的兩個設定：只帶和現在一樣的設定（現在是 `observe`，又送 `observe`）回 422 `zone-matrix-change.no-change`；有帶的變更，`getZoneMatrixChange` 回 `enforcement`、`enforcementBefore`、`violationSeverity`、`violationSeverityBefore`，清單裡那一筆的 `setsEnforcement` 是 true；送的人自己核准還是 403。
- [ ] AC-0020-39 改回只觀察：核准之後三筆發現都是 `resolved`；違規都還在，`findingId` 沒了。
- [ ] AC-0020-40 改嚴重度：算數的時候，一份把 `violationSeverity` 改成 `critical` 的變更核准之後，同樣那三筆發現的來源給的嚴重度是 `critical`。
- [ ] AC-0020-41 違規拿掉就解決：`r-105` 修好的那一批之後，它的發現是 `resolved`。之後又違規：同一個鍵、同一筆發現重新打開，違規是新的一筆。
- [ ] AC-0020-42 `unconfirmed` 不動發現：算數的時候做 AC-0020-31 和 AC-0020-32 的事，發現都還開著。
- [ ] AC-0020-43 換了歸屬的區域：下一批 `r-109` 的目的從 `198.51.100.10`（台北）改成 `198.51.100.70`（新竹）。是同一筆違規（那一格沒有變），`zoneId` 和位置的目的變成新竹；是同一筆發現，區域變成新竹。
- [ ] AC-0020-44 稽核：登記和解決發現不各寫一筆稽核紀錄；那一次比對結束的那一筆有登記幾筆、解決幾筆。核准那一筆有兩個設定的改前和改後。發現的標題不在稽核紀錄的內容和 log 裡。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0020 smc-backend` 的輸出。
