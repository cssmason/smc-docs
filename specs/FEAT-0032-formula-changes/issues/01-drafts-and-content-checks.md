# 01: 一份修改的草稿和內容的檢查

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0029 的票 01（公式和引擎）、票 04（`getScoringFormula`）；FEAT-0031 的票 03（定義有 `residualRiskScores`）；FEAT-0003 的票 01（稽核）；FEAT-0004 的票 03（角色）。只動 smc-backend。

**What to build:** `scoring.formula_change` 那張表；`scoring.formula` 多 `change_id`；兩個新的權限放進角色；引擎裡檢查一份定義合不合得起來的函數；五個操作：`createScoringFormulaChange`、`getScoringFormulaChange`、`listScoringFormulaChanges`、`replaceScoringFormulaChange`、`deleteScoringFormulaChange`。

## 不能動的

- 內容是整份的數字，每一欄都要有；不收「只改這幾個」。
- 草稿只有作者看得到：別人讀是 404，別人的清單和筆數裡沒有它。
- 檢查的函數在 `smc-scoring-engine`，不碰資料庫；每一個不合的設定都列出來，不是遇到第一個就停。
- 這一張不讓任何公式生效：`scoring.formula` 沒有新的列。
- 公式不受區域管轄：這五個操作不看資料範圍。
- 理由是人寫的字，只當資料存和回；不進 log。

## Backend

- [ ] AC-0032-01 權限：migration 之後「資安人員」有 `scoring:write`，「規則核准人」有 `scoring:approve`，「平台管理者」和「唯讀」兩個都沒有。五個操作各自的 401 和 403。
- [ ] AC-0032-02 建立：`baseNumber` 是現行的那一版、內容合得起來：201，狀態 `draft`，回應帶 `ETag`、整份 `definition`、`definitionBefore`（現行的那一版）、`isStale` false、`hasCurrentTrial` false。`baseNumber` 不是現行的：409 `scoring-formula-change.stale`。
- [ ] AC-0032-03 哪幾個數字不一樣：只把重大的門檻從 85 改成 80 的內容，`changedSettings` 是 `["thresholds.critical"]`、`changedSettingCount` 是 1。改三個不同組的數字，三條路徑照定義裡的順序。內容和現行的一樣：建得出來，`changedSettingCount` 是 0。
- [ ] AC-0032-04 schema 管的：少一欄、多一欄、數字超出自己的範圍、列舉不是那四個值、`reason` 是空的或超過 2,000 個字，都是 400（平台回的），沒有建出東西。
- [ ] AC-0032-05 內容的檢查（單元測試，規格〈內容的檢查〉的表）：每一條各一份只有那一條不合的定義，回的 `pointer` 和 `code` 和表上的一樣。第 1 版全部都過。
- [ ] AC-0032-06 一次全部列出來：一份有三個地方不合的定義回 422 `scoring-formula-change.content-invalid`，`errors` 三筆。規格〈例子〉的 P2（高的門檻改成 75）回兩筆：`/definition/definedSeverityScores/high` 和 `/definition/residualRiskScores/high`，`code` 都是 `outside-level`。
- [ ] AC-0032-07 讀：作者讀自己的草稿是 200；另一個有 `scoring:read` 的人讀是 404 `scoring-formula-change.not-found`；不存在的識別碼也是同一個 404。
- [ ] AC-0032-08 清單：新的在前，可以分頁。別人的草稿不在裡面、不算在 `totalSize` 裡。`state` 可以帶好幾個；`isMine` 是 true 只有自己寫的，false 只有別人的（別人的草稿仍然不在）。每一筆沒有 `definition`。
- [ ] AC-0032-09 換掉：作者帶 `If-Match` 換掉草稿的內容，`version` 加一，`changedSettings` 重新比。沒帶 `If-Match` 是 428，帶舊的是 412。不是作者是 403 `scoring-formula-change.not-author`。內容不合是 422，原本的內容不變。
- [ ] AC-0032-10 過時：現行的公式換版之後（測試直接放一列新的版本），還沒送出的草稿 `isStale` 是 true。作者帶 `baseNumber`（新的那一版）換掉內容：`isStale` 變回 false，`definitionBefore` 是新的那一版，`changedSettings` 對著它比。帶的 `baseNumber` 不是現行的：409 `scoring-formula-change.stale`。
- [ ] AC-0032-11 刪掉：作者帶 `If-Match` 刪掉草稿是 204，之後讀是 404。不是作者是 403。
- [ ] AC-0032-12 資料庫：`decided_by` 等於 `created_by` 的列寫不進去（`CHECK`）；第二列 `proposed` 寫不進去（唯一索引）；`approved` 沒有 `result_number` 寫不進去。`scoring` 以外的帳號讀不到這張表。
- [ ] AC-0032-13 稽核：建立、換掉、刪掉各一筆，種類 `scoring-formula-change`；建立和換掉記理由和每個改了的設定的改前改後。被擋下的請求（403、409、422）沒有留下紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0032 smc-backend` 的輸出。
