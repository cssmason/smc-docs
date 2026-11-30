# 05: 被降噪的發現在任務、評估結果、違規那一邊

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03；FEAT-0024 的票 01 到 05（三個模組怎麼跟著處置）。只動 smc-backend。

**What to build:** `workflow`、`compliance`、`connectivity` 的訂閱者把 `muted` 當成「被蓋著」；各多一欄 `mute_rule_id`；三張清單和筆數操作的 `isMuted`；任務的 `mutedFindingCount`；自動開之前等一分鐘；`workflow` 替快照多給「被降噪的發現」。跨模組的那一個測試在這一張。

## 不能動的

- **降噪不改任何數字。** 合規率的每一個數字、計入例外的三個數字、「不合格的結果」「區域矩陣的違規」的筆數，套用前後一樣。
- 操作預設不濾被降噪的：只有帶了 `isMuted` 才濾。
- 被降噪的發現在任務這一邊走 FEAT-0024 的同一段，不另外寫。
- 三個模組都只認 `core.pub_finding`，不讀 `exception` 的表。

## Backend

- [ ] AC-0025-39 數字不變：規則四套用前後（它蓋住七筆），`getComplianceRate`、`listZoneComplianceRates` 的六個數字和計入例外的三個數字逐一相同；`countEvaluationResults` 帶 `outcome=fail`、`isObserved=false` 的筆數相同；`countMatrixViolations` 相同。蓋住的那幾筆結果 `outcome` 還是 `fail`。
- [ ] AC-0025-40 評估結果：被降噪的那一筆有 `muteRuleId`，沒有 `exceptionRequestId` 和 `exceptionRateEffect`。`isMuted=true` 只回被降噪的；`false` 回其餘的；不帶：全部。有例外又被規則蓋著的：`isMuted` 是 false 那一邊（它照例外算），有 `exceptionRequestId`。
- [ ] AC-0025-41 違規：另外有一筆歸在台北、高的違規（它的發現是連線的）。規則四套用之後蓋住它：`listMatrixViolations` 的那一筆有 `muteRuleId`；`isMuted` 濾得出來；那一條規則的比對結果還是 `violating`。
- [ ] AC-0025-42 任務：L1、L2 在任務 T5 裡，規則一套用之後：兩筆離開 T5（`releaseReason` 是 `muted`、有 `muteRuleId`）；T5 沒有還在的發現，自己結束，`mutedFindingCount` 2；紀錄的原因是 `findings-muted`。一張有一筆被降噪、一筆還在的任務：不結束，到期日照剩下的重算。
- [ ] AC-0025-43 不逾期、不算還沒有任務：被降噪的發現 `isOverdue` 是 false、`disposition` 是 `muted`、有 `muteRuleId` 和 `pausedAt`。`listTrackedFindings` 帶 `hasTask=false`、`isExcepted=false`、`isMuted=false` 沒有它；`isMuted=true` 有它。`countTrackedFindings` 帶 `isMuted=true`、`groupBy=severity`：低 2。
- [ ] AC-0025-44 規則失效之後回來：規則一到期（3 月 2 日）：L1、L2 的 `disposition` 回到 `none`、有 `resumedAt`，到期的時刻是那一刻加上被蓋住時剩下的天數、不到 7 天的補到 7 天；T5 已經結束，它們回到「還沒有任務」。原本的任務還沒結束時回到那一張，是原本那一筆。
- [ ] AC-0025-45 例外和降噪交接：L1 被規則蓋著（期限停在還剩 20 天），之後有例外、例外結束、規則還蓋著、最後規則到期：中間每一步期限都停著，`pausedAt` 是第一次被蓋住的時刻，最後回來時還剩 20 天。
- [ ] AC-0025-46 不會被放進任務、自動開等一分鐘：被降噪的發現不被加進現有的任務；`createFindingTaskBatch` 挑到它：在 `skipped` 裡，原因 `muted`。自動開是開著的：一筆新的、符合規則一的發現登記之後，一分鐘內不開任務；一分鐘後它已經是 `muted`，不開。同樣的發現不符合任何規則：一分鐘後開。`smc.workflow.auto-open-delay` 是 0 時不等。加進現有的任務不等。
- [ ] AC-0025-47 小工具和快照：`findings-muted` 照 `domains/widgets.md` 的條件送，數字等於清單的總筆數；`findings-without-task` 的數字不含被降噪的。`workflow` 給 `MetricSource` 多一個「被降噪的發現」，每個區域、帶嚴重度。
- [ ] AC-0025-48 整條路（`apps/all-in-one`）：建規則一 → 等套用和三個訂閱者追上 → L1、L2 不在「還沒有任務」、離開任務、評估結果標著、合規率和筆數沒有變 → 時鐘撥到 2027-03-02、跑每小時的工作和套用 → 它們回來，期限接著算。帶 `isMuted` 的六個操作沒登入 401、沒有各自的讀取權限 403。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0025 smc-backend` 的輸出。
