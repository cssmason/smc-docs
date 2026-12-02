# 05: 生效：蓋住哪些發現、寫回處置、之後才符合的

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 04；FEAT-0005 的票 02（登記和 `core.pub_finding`）。只動 smc-backend。

**What to build:** 最後一關核准時做的事：算核准到哪一天、寫 `exception.coverage`、算每一筆發現照哪一張、寫回發現。`core` 這一側：`core.finding` 多 `rate_effect` 一欄、寫處置的入口、`smc.core.finding-disposition-changed`（放在 `core` 的資料夾）。訂閱者 `exception.coverage`。`listExceptionCoverage`。

## 不能動的

- 例外不改發現的狀態，不改任何評估結果和違規：發現還在，結果還是不合格。
- `exception` 不直接寫 `core.finding`；入口只改得到處置的三欄，只授權給 `exception`。
- 訂閱者不照事件的內容做事：收到就回頭讀現在的資料。同一個事件做兩次結果一樣。
- 訂閱者用系統身分，範圍明確給（AUTHZ-17）。
- 到期、撤銷、續期、自動結束不在這一份。

## Backend

- [ ] AC-0022-47 生效：甲在 12 月 3 日核准（最後一關）：`state` 是 `active`、`approvedUntil` 是 2027-03-01、`decidedAt` 有值、`coveredCount` 1、`afterApprovalCount` 0。`core.pub_finding` 的 F1：`disposition` 是 `excepted`、`disposition_ref` 是甲、`rate_effect` 是 `compliant`；**F1 的 `state` 還是 `open`**，標題、區域、嚴重度都沒變；`compliance` 的評估結果逐筆一樣。歷程 `took-effect`、稽核一筆（核准到哪一天、幾筆）。（MVP-6 的出場條件 ①）
- [ ] AC-0022-48 核准到哪一天：乙沒有要求超過上限、12 月 5 日最後一關核准：`approvedUntil` 是 2027-02-03。要求了：2027-03-31。丁 12 月 10 日核准：2027-05-30。
- [ ] AC-0022-49 每一種類型寫到發現上的效果：補償控制 `compliant`、誤判 `excluded`、風險接受、等待維護、無修補是 `none`。五種各一張生效，`disposition` 都是 `excepted`。
- [ ] AC-0022-50 寫回的入口：`exception` 的帳號寫不到 `core.finding`；透過入口只改得到 `disposition`、`disposition_ref`、`rate_effect`，改到的那一筆 `version` 加一；值沒變的不寫、`version` 不動。入口改不到狀態和標題。`compliance`、`workflow` 的帳號呼叫不了這個入口。`rate_effect` 只有 `disposition` 是 `excepted` 時有值（`CHECK`）。
- [ ] AC-0022-51 事件：每一筆處置真的變了的發現各一個 `smc.core.finding-disposition-changed`，內容是 `kind`、`zoneId`、`disposition`、`dispositionRef`、`rateEffect`，沒有標題；核准的交易退回時事件不存在。部署單位檢查事件型別欄位的那個測試通過。
- [ ] AC-0022-52 同時被兩張蓋住：戊先生效、甲後生效：F1 照甲（`compliant`）；順序反過來也是甲。兩張效果一樣的：照先核准的；核准的時間一樣照編號小的。兩張的 `coveredCount` 都算 F1；`listExceptionCoverage` 上 F1 在甲是 `isGoverning` true、在戊是 false。
- [ ] AC-0022-53 蓋住的清單：`listExceptionCoverage` 回甲的 F1：標題、設備、嚴重度、`isOpen`、`coveredAt`、`isAfterApproval` false。在等的申請回的是現在會蓋住的：沒有 `coveredAt`、`isGoverning` 是 false。資料範圍只有台北的人讀乙（歸在辦公室）是 404；讀戊（整條控制項）看得到，清單只有台北的那幾筆，`totalSize` 比 `coveredCount` 小。沒有資料範圍的申請人讀自己指名發現的申請，看得到他指名的那幾筆。每一筆各有一筆讀取紀錄。
- [ ] AC-0022-54 之後才符合的：戊生效之後登記 F4（sw-01、GR-CFG-001、台北）：訂閱者處理完，F4 的 `disposition` 是 `excepted`、照戊；戊的 `coveredCount` 2、`afterApprovalCount` 1；`listExceptionCoverage` 帶 `isAfterApproval` 是 true 只回 F4；歷程一筆 `coverage-added`（`count` 1）、稽核一筆（「誰」是訂閱者的名稱）。甲不蓋 F4。
- [ ] AC-0022-55 每一種範圍都接得到：範圍是辦公室、GR-CFG-001 的例外蓋住 F4，範圍是新竹的不蓋。丙生效之後，多一筆位置是新竹 → 機房、超出 tcp/3389 的違規：被丙蓋住；超出 tcp/22 的：不蓋。資產的範圍（丁）：F3 解決之後又出現，仍然被丁蓋住，`isAfterApproval` 還是 false。指名發現的（甲）：F1 解決之後又出現，仍然照甲。
- [ ] AC-0022-56 發現變了：sw-01 從台北搬到機房，F4 的區域跟著換：範圍是辦公室的那一張不再蓋 F4（那一列有結束的時間、不在清單裡，`coveredCount` 少 1，歷程 `coverage-removed`），戊照樣蓋。都不蓋時 F4 的 `disposition` 回到 `none`，`disposition_ref` 和 `rate_effect` 清掉，並發一個事件。
- [ ] AC-0022-57 訂閱者重做不出錯：同一個事件送兩次、兩個事件順序顛倒、處理到一半失敗重來，`coverage`、發現的處置、兩個數字、歷程都和只做一次一樣。發現解決的事件不改任何東西；解決了的發現在清單上 `isOpen` 是 false，帶 `isOpen` 的篩選濾得出來。
- [ ] AC-0022-58 量和同時：一張蓋住 5,000 筆的申請，最後一關核准的那個請求在本機量到的時間附在票上（含寫回發現和 5,000 個事件）；超過 5 秒先回來談，不要自己改成背景做。核准的同時其中一筆發現被解決：兩邊都成功，那一筆有 `coverage`、`isOpen` 是 false。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0022 smc-backend` 的輸出；AC-0022-58 量到的時間和機器。
