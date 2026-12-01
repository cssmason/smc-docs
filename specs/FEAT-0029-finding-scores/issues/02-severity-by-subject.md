# 02: 依據的嚴重度：`core` 的那一段，和跟著它的兩個模組

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0005 的票 01、02（發現共同的那一段、登記的入口、outbox）；FEAT-0016 的票 01（`workflow.finding-tasks`）；FEAT-0027 的票 03、05（`vuln.finding_detail` 和清單）。只動 smc-backend。和這一份的票 01 可以同時做。

**What to build:** `core.subject_severity`；登記發現的入口照它填 `severity`、回應多回 `severity`；三個只給 `scoring` 的入口（存依據的嚴重度、照依據對齊、照識別碼整張走）；事件 `smc.core.finding-severity-changed`；`core.finding` 的 `fillfactor`；`vuln` 和 `workflow` 跟著嚴重度變。

## 不能動的

- `severity` 只有 `scoring` 寫得到：三個入口只授權給 `scoring` 的帳號。
- `core` 不知道分數怎麼算：它只存「這個依據的發現是哪一級」，照著填。
- 有變才寫、才發事件。剛登記的發現一建就帶著嚴重度，不另外發。
- 入口只收整批。照依據對齊和整張走，一次呼叫最多動 10,000 筆發現。
- 已解決的發現不動。
- 事件的內容沒有標題、資產和依據（MODEL-Q10）。

## Backend

- [ ] AC-0029-13 存依據的嚴重度：`scoring` 的帳號給一批（種類、依據、四個值），`core.subject_severity` 各有一列。再給一次一樣的：沒有列被改（`updated_at` 不變），回「變了 0 個」。改其中一個依據的一個值：只有那一列變，回的是那個依據。依據是空的那一列是整個種類的預設，一個種類只有一列。四個值裡有不認得的字：整批被拒絕，一列都沒有寫。別的模組的帳號呼叫：`permission denied`。
- [ ] AC-0029-14 登記的時候就有：依據有列時，新登記的發現 `severity` 是那一列照 `reported_severity` 取的值；只有 `smc.core.finding-opened`，沒有 `finding-severity-changed`；登記的回應裡每一筆有 `severity`。依據沒有列、種類有預設：用預設。兩個都沒有：`severity` 是空的，回應裡也沒有（FEAT-0005 的 AC-0005-21 改成這個說法）。一批 10,000 筆是整批查的，不是一筆查一次。
- [ ] AC-0029-15 又出現、依據或來源給的嚴重度變了：已解決的發現又被登記，`severity` 照現在的列重新取；依據換成另一個的發現也是。還在的發現 `reported_severity` 從中變成高，依據的四個值不一樣：`severity` 跟著換，`finding-changed` 之外多一個 `finding-severity-changed`；四個值一樣：不變、不多發。再登記一次、什麼都沒變：`severity` 不動。
- [ ] AC-0029-16 照依據對齊：改一個依據的列之後呼叫，它還在的發現 `severity` 都換了、`version` 加一，各一個 `finding-severity-changed`；已解決的不動；別的依據的不動。回應有改了幾筆、其中幾筆顯示的等級變了。再呼叫一次：0 筆、沒有事件。
- [ ] AC-0029-17 事件的內容：`kind`、`zoneId`、`severity`、`previousSeverity`。原本有 `severity`：`previousSeverity` 是它。原本沒有：是 `reported_severity`；這時算出來的和來源給的一樣，事件照發，兩個值相同，「顯示的等級變了」不算這一筆。
- [ ] AC-0029-18 一次最多 10,000 筆：一個依據有 25,000 筆還在的發現，呼叫三次才做完，前兩次回「還有」。中途停下來之後再呼叫：接著做，每一筆發現只有一個事件。
- [ ] AC-0029-19 整張走一遍：「照識別碼走」的入口從頭呼叫到尾（一次 10,000 筆，回走到哪一個識別碼，到底了回空的），每一筆還在的發現都和它的列比過。直接把一筆發現的 `severity` 改掉（繞過入口）：走過之後改回來、有一個事件。沒有列也沒有預設的發現不動。三種發現（合規、連線、弱點）混在一起照樣走。
- [ ] AC-0029-20 `core.finding` 的 `fillfactor` 是 85（`pg_class.reloptions` 查得到）。`severity` 不在任何索引裡：照嚴重度排序的索引在各模組自己的表上。
- [ ] AC-0029-21 別的模組的帳號：讀得到 `core.pub_finding` 的 `severity`（照範圍）；讀不到 `core.subject_severity`；呼叫不了三個入口。`scoring` 的帳號也不能直接寫那張表和 `core.finding`。
- [ ] AC-0029-22 `vuln` 跟著：登記的回應帶著 `severity` 時，`vuln.finding_detail` 的 `severity_rank` 是它、`severity_source` 是 `scored`；沒有帶時照 FEAT-0027（來源給的、`reported`）。訂閱者 `vuln.finding-severity` 收到 `finding-severity-changed`，回頭讀 `core.pub_finding`，把自己那一列對齊；`listVulnerabilityFindings` 的排序、`severity` 和 `severitySource` 跟著對。一批 500 個事件是整批改的，不是一筆一個交易。
- [ ] AC-0029-23 `workflow` 跟著：`workflow.finding-tasks` 多訂 `smc.core.finding-severity-changed`，收到之後照 FEAT-0016（AC-0016-08、AC-0016-38）重算期限，任務的紀錄多一筆。一登記就有嚴重度的發現，任務那一邊第一次建的那一列 `severitySource` 就是 `scored`。
- [ ] AC-0029-24 同一批裡的兩個事件（FEAT-0005）：同一筆發現有 `finding-changed` 和 `finding-severity-changed`，訂閱者只收到 `version` 大的那一個，對齊之後的結果和兩個都收到一樣。
- [ ] AC-0029-25 三個入口不寫稽核紀錄（重算一次記一筆，在票 03）；log 只有筆數，沒有識別碼以外的內容。
- [ ] AC-0029-26 要附的數字（不當門檻）：照量測〈發現的分數和嚴重度〉的做法在 smc-backend 量：一個有 94,000 筆發現的依據換級，一次 10,000 筆做完多久；100,000 筆新的發現帶著查表登記，和關掉查表比；300 萬筆整張走一遍多久；`vuln` 和 `workflow` 各自追上 94,000 個「嚴重度變了」的事件多久。和 SQL 這一層量到的 7.3 秒、5.8 到 7.2 秒對 4.9 到 5.7 秒、8.5 秒並排。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0029 smc-backend` 的輸出。
- AC-0029-26 的數字和量的方法。
