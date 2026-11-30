# 03: 套用：蓋住哪些發現、處置怎麼算

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02；FEAT-0022 的票 05（寫回處置的入口、訂閱者 `exception.coverage`）。只動 smc-backend。

**What to build:** `exception.mute_match`；背景的工作 `exception.mute-apply`；`exception.coverage` 多看降噪規則、多訂資產的事件；「一筆發現的處置」多一層；`listMuteRuleMatches`；`matchedCount` 和 `isApplying`。

## 不能動的

- 降噪不改發現的狀態，不寫 `rate_effect`，不動任何評估結果和違規。
- 有例外的先於被降噪的。
- 寫回只透過 FEAT-0022 的入口。
- 背景的工作和訂閱者用系統身分，範圍明確給（AUTHZ-17）；重做結果一樣。

## Backend

- [ ] AC-0025-20 套用：建了規則一，背景的工作跑一次：L1、L2 的 `disposition` 是 `muted`、`disposition_ref` 是規則一、`rate_effect` 是空的，`state` 還是 `open`；規則的 `isApplying` 是 false、`matchedCount` 是 2。L3、M1、F1 沒有變。稽核一筆：這一輪多蓋住 2 筆，「誰」是工作的名稱。
- [ ] AC-0025-21 蓋住的清單：`listMuteRuleMatches` 回 L1、L2：標題、設備、嚴重度、`matchedAt`、`isExcepted` 是 false；最嚴重的在前。每一筆各有一筆讀取紀錄。範圍外的規則是 404。
- [ ] AC-0025-22 改了條件：規則一的嚴重度上限從低改成中：工作跑完多蓋住 M1（`matchedCount` 3）。再加「資產是防火牆」：三筆都放掉（`matchedCount` 0），它們的處置回到 `none`。每一次改完到工作跑完之前 `isApplying` 是 true。
- [ ] AC-0025-23 停用：規則一停用，工作跑完：L1、L2 的處置回到 `none`，`mute_match` 那兩列有結束的時刻。再啟用：重新蓋住，是新的兩列。
- [ ] AC-0025-24 兩條規則：規則一、二都開著：L1 的 `disposition_ref` 是先蓋住它的那一條；兩條的 `matchedCount` 都算它。規則一停用：L1 還是 `muted`，換成照規則二，發一個 `smc.core.finding-disposition-changed`。兩條都停用：回到 `none`。
- [ ] AC-0025-25 例外先：L1 被規則一蓋著，之後一張例外生效蓋住它：`disposition` 變成 `excepted`、照那一張、`rate_effect` 是那一張的；`listMuteRuleMatches` 上它還在，`isExcepted` 是 true。例外結束：變回 `muted`、照規則一、`rate_effect` 清掉。先有例外、後建規則：一直是 `excepted`，例外結束才變成 `muted`。
- [ ] AC-0025-26 新的發現：規則一開著，登記一筆台北、低的發現：訂閱者處理完它是 `muted`，規則的 `matchedCount` 多 1。登記一筆台北、重大的：不被蓋。登記在新竹的：不被蓋。
- [ ] AC-0025-27 發現變了：L2 的嚴重度變成高：規則一不再蓋它（那一列結束），處置回到 `none`；規則三開著的話還是 `muted`、照規則三。變成重大：哪一條都不蓋。發現換了區域（設備搬到新竹）：台北的規則不再蓋它。
- [ ] AC-0025-28 資產的類型變了：sw-01 的類型從交換器改成路由器（`smc.core.asset-changed`）：只開規則三時，L1 不再被蓋。
- [ ] AC-0025-29 重做不出錯：工作做到一半停掉再跑；套用的時候規則又被改（下一輪照新的做）；同一個發現的事件送兩次、順序顛倒：`mute_match`、發現的處置、`matchedCount` 都和只做一次一樣。發現解決了：那一列留著，`matchedCount` 少 1；又出現：重新蓋住。
- [ ] AC-0025-30 量：一條蓋住五萬筆的規則，從存到套用完（含 `workflow`、`compliance` 的訂閱者追上）在本機量到的時間；一筆新的發現對一千條生效中的規則看一次的時間；套用的時候「任務 › 發現」的清單第一頁慢多少。三個數字附在票上。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0025 smc-backend` 的輸出；AC-0025-30 的數字和機器。
