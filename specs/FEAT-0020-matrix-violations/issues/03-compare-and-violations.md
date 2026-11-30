# 03: 比矩陣、每一條規則的結果、違規

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 02；FEAT-0018 的票 02（一對區域算數的是什麼）。只動 smc-backend。

**What to build:** 比對的那一段（純的計算，另外有單元測試）；`device_comparison`、`rule_comparison`、`violation`、`uncovered_flow` 四張表和它們的 migration；一台設備比一次寫進去的那一個交易。什麼時候比在票 05：這一張的測試直接叫「比這一台」。

## 不能動的

- 「管得到這一對的是哪幾格」用 FEAT-0018 的那一段，不另外寫一份。
- 有一部分判斷不了、其他部分沒問題的規則不算合乎矩陣。
- 判斷不了的規則不會讓它原本的違規消失。
- 同一條規則、同一格只有一筆違規。
- 一台設備一個交易。

## Backend

- [ ] AC-0020-20 例子的結果：〈例子〉的十二條規則，`outcome` 和 `reasons` 和那張表一樣；`getDeviceComparison` 是合乎矩陣 4、違規 3、判斷不了 2、沒有政策管 1、不比 2，`violationCount` 是 3。
- [ ] AC-0020-21 三筆違規的內容：`r-105`、`r-108`、`r-109` 各一筆，違反哪一格、那一格說什麼、多放行的服務、位置、歸在哪個區域，和〈例子〉的第二張表一樣；`r-108` 的 `isPartlyUndetermined` 是 true，另外兩筆是 false。
- [ ] AC-0020-22 上面兩格只超出一格：`r-105` 只有新竹 → 機房那一筆，沒有辦公室 → 機房的。
- [ ] AC-0020-23 任意服務：`w-1` 的兩筆違規 `isAnyService` 是 true、`excessServices` 是空的。規則的服務剛好等於那一格放行的：沒有違規。允許的格子：什麼服務都不超出。
- [ ] AC-0020-24 寬的規則：`w-1` 剛好兩筆違規（辦公室 → 機房，位置辦公室 → 機房；新竹 → 機房，位置新竹 → 機房），`uncoveredCount` 是 1。`w-2` 一筆：外面 → 內網，位置外面 → 內網，歸在內網。
- [ ] AC-0020-25 目的是外面：`w-3` 違反內網 → 外面、多放行 tcp/8443，`destinationLocation` 是外面，歸在機房。
- [ ] AC-0020-26 沒有政策管和預設封鎖：`r-110` 是 `uncovered`、`uncoveredCount` 是 1、沒有違規。矩陣的 `defaultPolicy` 核准改成 `block` 之後重新比：`r-110` 是 `violating`，那一筆的依據是 `default`、那一格是內網 → 對外服務區、政策是 `block`、位置是機房 → 對外服務區、歸在對外服務區。
- [ ] AC-0020-27 同一個區域裡面：`w-7` 是 `within`，沒有違規，`uncoveredCount` 是 0。
- [ ] AC-0020-28 整條判斷不了：來源是「除了以外」的（`negated`）、有位址轉換的（`address-translation`）、`w-8`（`application-only`）、服務只有名稱的（`service-unreadable`），`outcome` 都是 `undetermined`，沒有違規。它們的內容如果照寫的比會超出某一格，也不產生違規。
- [ ] AC-0020-29 一部分判斷不了：來源有一個讀不出來、一個讀得出來，比得到的部分合乎矩陣：`outcome` 是 `undetermined`、原因是 `source-address-unreadable`。服務一個讀得出來（合乎矩陣）、一個讀不出來：`undetermined`、`service-unreadable`。
- [ ] AC-0020-30 不比的：`r-107` 的原因是 `disabled`；`r-111` 和動作是 `other` 的是 `not-allow`。它們沒有落點、沒有違規。
- [ ] AC-0020-31 判斷不了不會讓違規消失：`r-105` 有違規之後，下一批它的來源變成讀不出來的名稱。`outcome` 是 `undetermined`；那筆違規還在，`state` 是 `unconfirmed`，`lastConfirmedAt` 沒有變。再下一批改回來：`confirmed`，是同一筆。
- [ ] AC-0020-32 規則太舊：把「多舊就不能用」的設定值調到這一份規則已經超過，重新比。會比的十條都是 `undetermined`（`rules-too-old`）；三筆違規都還在、都是 `unconfirmed`；設備的 `isRulesTooOld` 是 true。來源不再回報這一台（完整清單裡沒有它）也是一樣。
- [ ] AC-0020-33 違規怎麼拿掉：下一批 `r-105` 的服務改成 tcp/443：那筆違規沒了。`r-109` 關掉：沒了。`r-108` 從檔案裡消失：沒了。之後 `r-105` 又改回 tcp/3389：是新的一筆，`firstDetectedAt` 是那一次的時間。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0020 smc-backend` 的輸出。
