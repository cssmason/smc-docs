# 04: 讀：一筆發現算幾分、資產的解釋

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 03；FEAT-0029 的票 04（讀發現的分數）；FEAT-0030 的票 03（讀資產的分數）。只動 smc-backend。

**What to build:** `getFindingScore`、`lookupFindingScores`、`getAssetScore` 多回的欄位；清單和筆數讀到的是照例外算過的數字。

## 不能動的

- `score`、`severity` 永遠是發現自己的；`countedScore`、`countedSeverity` 是它在資產的分數裡算的。三個回應同一組名稱。
- 解釋和「先修哪一筆」還是讀的時候從現在的發現算，不存。
- 看得到發現就看得到它照哪一張、算幾分；打不打得開那張例外是另一回事。
- 沒有新的操作、新的錯誤碼。

## Backend

- [ ] AC-0031-35 `getFindingScore` 的四種情況（規格〈例子〉）：F2 在 12 月 24 日是規格那段 JSON 的每一個欄位；F10 是 `excepted`、`excluded`、`isCounted` false、沒有 `countedScore` 和 `countedSeverity`；F6 在 12 月 26 日是 `none`、`countedScore` 92；F9 是 `muted`、有 `muteRuleId`、`isCounted` true。F10 的 `notCountedReason` 是 `false-positive`。沒有例外也沒有被降噪的發現：`disposition` 是 `none`、`isCounted` true、`countedScore` 等於 `score`，沒有 `exceptionRequestId`、`scoreEffect`、`residualRisk`、`muteRuleId`、`notCountedReason`。V1（fw-01 的違規，歸在機房）：`isCounted` false、`notCountedReason` 是 `other-zone`、沒有 `countedScore`；替它簽一張誤判之後原因變成 `false-positive`。
- [ ] AC-0031-36 處置不改別的欄位：同一筆發現在例外生效前後，`score`、`severity`、`scoreSeverity`、`appliedRules`、`factors`、`missingInputs`、`computedAt` 逐一相同。誤判的發現照樣回 200。
- [ ] AC-0031-37 `lookupFindingScores`：每一筆有 `isCounted`；算得進去的有 `countedScore`。F2 是 92、`critical`、true、45；F10 是 48、`medium`、false、沒有 `countedScore`。
- [ ] AC-0031-38 `getAssetScore` 的每一筆發現（`topFinding` 和 `whatIf` 裡的）：有 `countedScore`、`countedSeverity`、`disposition`；有例外的帶 `exceptionRequestId`，照剩餘風險算的再帶 `residualRisk`；被降噪的帶 `muteRuleId`。12 月 24 日 web-01 的 `topFinding` 是 F9（被降噪），`whatIf` 是規格那張表的三列、順序和六個數字都一樣；F10、F11 不在裡面。
- [ ] AC-0031-39 三個筆數：12 月 24 日 web-01 是 `openFindingCount` 3、`excludedFindingCount` 2、`adjustedFindingCount` 1、`mutedFindingCount` 2。12 月 29 日 `mutedFindingCount` 是 1。沒有任何例外和降噪的資產三個都是 0。
- [ ] AC-0031-40 沒有算得進去的發現：12 月 27 日之後「後來補進清冊的那一台」`getAssetScore` 是 404 `asset-score.not-found`，`lookupAssetScores` 不回它，`listAssetScores` 沒有它，`countAssetScores` 是 3。回應和不存在的資產一樣。
- [ ] AC-0031-41 清單和筆數：規格〈例子〉各級幾台那張表的五天，`countAssetScores` 依等級分和小工具 `assets-high-risk` 的數字逐格相同；`listAssetScores` 的順序在 1 月 5 日是 web-01、dc-01、fw-01。
- [ ] AC-0031-42 看得到發現、看不到例外的人：另外造一張範圍是「內網」（機房的上層）的例外蓋住 F6。資料範圍只有機房的人讀 `getFindingScore`（F6）照樣拿到 `exceptionRequestId`、效果和算幾分；用那個識別碼讀 `getExceptionRequest` 是 404。
- [ ] AC-0031-43 讀取紀錄和權限不變：三個操作照原本記；401、403、範圍外的 404 的測試照原本通過。
- [ ] AC-0031-44 要附的數字（不當門檻）：`getAssetScore`（一台 8 筆發現、其中有例外的）和一頁 100 筆的 `lookupFindingScores` 各多久，和 SQL 這一層量到的並排（1.2 毫秒以內；3.3 毫秒以內）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0031 smc-backend` 的輸出。
- AC-0031-44 的數字和量的方法。
