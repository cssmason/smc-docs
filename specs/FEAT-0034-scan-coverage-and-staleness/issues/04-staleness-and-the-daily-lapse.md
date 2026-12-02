# 04: 太久沒確認的發現和每天那一趟

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0027 的票 03、04（寫入的一側、一批不再回報的）、05（清單）；FEAT-0033 的票 01、02（存的筆數、`countVulnerabilityFindings`）；FEAT-0005 的票 02（解決和重新打開的入口）；FEAT-0003 的票 01（稽核）。只動 smc-backend。

**What to build:** `vuln.finding_detail.last_confirmed_at` 和寫它的地方；回應的 `lastConfirmedAt`、`isStale`；原因 `not-confirmed`；背景的工作 `vuln.finding-lapse`（找、放過來源過期的、擋、結束、拿掉太久沒報的主機）、`vuln.lapse_run` 和 `vuln.lapse_candidate`；`listFindingLapseRuns`、`releaseFindingLapseRun`；清單和筆數的條件 `resolution`、只收 `not-confirmed` 的那個索引。

## 不能動的

- 結束發現只走 `core` 解決的入口，一筆一個 `smc.core.finding-resolved`：任務、分數、筆數、排行靠的是那個事件，不要另外通知。
- 結束的原因是 `not-confirmed`，連結的原因也是；不要借用掃描說的那幾種原因。
- 「這次的掃法看不到」不算確認。
- 擋下的時候一筆都不動。擋不擋只看數字。
- 來源過不過期只問 `core.pub_data_source`（FEAT-0006 的算法），不在這裡另外定一個天數。
- 這個工作也是寫 `vuln.finding_detail` 的程式：照 FEAT-0033，遇到 SQLSTATE 40P01 把那個交易重做，最多三次。
- 每天整張看一遍，不為 `last_confirmed_at` 建索引（量過 254 萬筆 3 秒；索引會讓每一批掃描結果多寫一次）。
- 找到的識別碼先寫成那一趟的清單（`vuln.lapse_candidate`），再一批一批照清單結束；不要每一批重新整張找（量過：9.7 萬筆 11.5 秒對 19.6 秒）。沒有掃描的來源過期的那一天，不看連結。
- 那一趟的數字是全公司的：兩個操作要 `vuln:admin`，不照資料範圍。
- log 和稽核只有數字和那一趟的識別碼，沒有主機、資產或弱點的名稱。

## Backend

- [ ] AC-0034-40 `last_confirmed_at`：一個來源的一批報了一筆發現，它就是那台主機這一次的 `scannedAt`；兩個來源都報時取最晚的。新的發現一登記就有值。它不會往回走。
- [ ] AC-0034-41 migration 填現有的每一筆發現（還在的和已解決的）：來源紀錄裡最晚的那一個時間；欄位是 `NOT NULL`。`resolution` 和連結的 `gone_reason` 的 `CHECK` 收 `not-confirmed`，不認得的值擋得下。
- [ ] AC-0034-42 掃法：登入才看得到的發現，在沒有登入的那一批裡沒有被報（FEAT-0027 的「這次的掃法看不到」）：`lastConfirmedAt` 不動。規格〈例子〉的 F2：12 月 15 日之後是 12 月 8 日，1 月 11 日之後是 1 月 11 日。
- [ ] AC-0034-43 沒出現在這一批的主機：它的發現的 `lastConfirmedAt` 不動（dc-01 的 F5、F6 在 12 月 8 日那一批之後還是 12 月 1 日）。
- [ ] AC-0034-44 `isStale`：還在、而且最後確認超過 30 天是 true；剛好 30 天是 false，多一秒是 true；已解決的是 false。清單和明細一樣。〈例子〉1 月 25 日：F9、F10、F11、F5、F6、F8 是 true，F2、F4、F12 是 false。
- [ ] AC-0034-45 很久沒確認的照樣算：1 月 25 日的筆數、排行、資產的分數和任務，和不看 `isStale` 的時候一樣（九筆都在）。
- [ ] AC-0034-46 每天那一趟，沒有東西：沒有超過 90 天的發現、也沒有要拿掉的主機時，`vuln.lapse_run` 沒有多一列，沒有稽核，沒有事件。同一天啟動兩次只做一次；兩個實例不會同時做。
- [ ] AC-0034-47 結束：〈例子〉3 月 2 日那一趟之後，F8 是已解決、`resolution` 是 `not-confirmed`；它和甲的連結是不再回報、原因 `not-confirmed`；`core` 那一筆是已解決，發了一個 `smc.core.finding-resolved`。那一趟是 `completed`：找到 1、略過 0、結束 1、還在 9，`finishedAt` 有值。
- [ ] AC-0034-48 邊界：最後確認剛好 90 天前的不結束（3 月 1 日那一趟沒有東西），多一秒的結束。改了 `smc.vuln.scan.lapse-days` 之後照新的天數，那一趟的 `lapseDays` 是當時用的。
- [ ] AC-0034-49 跟著動的：F8 結束之後，`countVulnerabilityFindings` 不帶條件是 8，FEAT-0033 存的兩張表和重新數的一樣，那台資產沒有分數（`getAssetScore` 是 404）；測試先替 F8 開一張只有它的任務，那張任務照「沒有還在的發現」結束。這些都不是這張票寫的程式做的：測試看的是事件接得上。
- [ ] AC-0034-50 重新打開：3 月 10 日甲又報 CVE-2099-0003：是同一筆發現（識別碼一樣），`openedAt` 和 `lastConfirmedAt` 是 3 月 10 日，沒有 `resolution`，連結回到回報中、沒有 `gone_reason`；一個 `smc.core.finding-reopened`。
- [ ] AC-0034-51 分批：要結束的超過一萬筆時（測試把一批的大小調小），一次一批、一批一個交易，照那一趟的清單（`vuln.lapse_candidate`）。第二批丟出例外、工作停掉；再啟動之後照同一張清單接著做完：結束的發現和一次做完的一樣，`lapsedCount` 是全部，稽核只有一筆；做完之後清單是空的。
- [ ] AC-0034-52 剛好這時候被掃到：數完之後、結束之前，其中一筆被一批掃描結果確認了：它沒有被結束，`lapsedCount` 比 `candidateCount` 少一。
- [ ] AC-0034-53 擋下：〈例子〉3 月 21 日（最少筆數設成 2）：那一趟是 `held`，找到 3、結束 0、還在 9、`maxCandidateCount` 是 2；F9、F10、F11 都還在，沒有事件；log 多一行 WARN，只有數字。
- [ ] AC-0034-54 門檻：找到的筆數等於門檻時不擋，多一筆才擋；一成算出來不是整數時捨去。預設值下，還在的 2,000 筆：找到 200 筆不擋、201 筆擋；還在的 500 筆：找到 100 筆不擋、101 筆擋。
- [ ] AC-0034-55 擋著的時候：隔天再看是同一趟（`checkedAt` 往後、數字更新），沒有多一列；資料庫擋得下第二列 `held`。找到的筆數降到門檻以下時（把其中兩筆重新確認），那一趟自己做完、變成 `completed`，沒有 `releasedBy`。
- [ ] AC-0034-56 放行：`releaseFindingLapseRun` 回 202、狀態是 `running`；背景重新找一次再結束：做完之後那一趟結束 3 筆、是 `completed`，帶 `releasedBy` 和 `releasedAt`。放行之後、結束之前其中一筆被確認了：它沒有被結束。稽核兩筆：放行的那一筆（對象是那一趟，內容是當時找到幾筆、門檻幾筆，身分是那個人），和做完的那一筆（身分是工作的名稱）。
- [ ] AC-0034-57 放行的錯誤：不存在的是 404 `finding-lapse-run.not-found`；`completed` 或 `running` 的是 409 `finding-lapse-run.not-held`，連按兩次的第二次也是。沒登入 401；只有 `vuln:read` 的人 403。
- [ ] AC-0034-58 `listFindingLapseRuns`：新的在前，可以分頁；每一筆的欄位照契約，`maxCandidateCount` 只有擋著的那一趟有。只有 `vuln:read` 的人 403；範圍只有一個區域的管理者看到的數字和別人一樣；不留讀取紀錄。
- [ ] AC-0034-59 對不到資產的主機：超過 90 天沒有再被掃到的那一台和它等著的結果被拿掉，那一趟的 `removedHostCount` 是 1；剛好 90 天的不動。擋著的那一趟照樣拿。之後掃描器又報它：是新的一台，結果重新等著。對得到資產的主機不動。只拿掉主機、沒有要結束的發現時，那一趟也留一列。
- [ ] AC-0034-60 清單和筆數的 `resolution`：`listVulnerabilityFindings` 和 `countVulnerabilityFindings` 帶 `state=resolved`、`resolution=not-confirmed`，3 月 2 日之後是 F8 一筆、3 月 10 日之後是 0；帶 `resolution=not-seen` 回照那個原因解決的。帶 `not-confirmed` 的那兩句用的是只收它們的索引（測試看 `EXPLAIN`）。
- [ ] AC-0034-61 來源過期時不結束它報的：把乙登錄成每 7 天更新（最後一批是 12 月 20 日），3 月 21 日那一趟：F9、F10、F11 不算找到的，都還在，沒有多一列紀錄。同一趟另有一筆別的來源報的發現到期：它照樣結束，那一趟的 `skippedCount` 是 3、`candidateCount` 是 1。一筆發現有兩個來源在報、其中一個過期：略過。乙被停用之後的下一趟：三筆算找到的。乙恢復、掃到 web-01 而沒有報 X-7：F10、F11 照 FEAT-0027 解決（`not-seen`），不是 `not-confirmed`。沒有登錄間隔的來源不算過期。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0034 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測並排：254 萬筆還在的發現，找一遍多久（只看時間的、和帶著來源有沒有過期的各一次；量測是 3 秒和 3.8 秒）；放行之後一次結束 10 萬筆多久，其中 `core` 的入口和事件、`vuln` 這一邊各占多少（量測只有 `vuln` 這一邊：9.7 萬筆 11.5 秒）；任務和分數那幾邊多久跟上。
- 那一把 advisory lock 的編號記在哪裡。
