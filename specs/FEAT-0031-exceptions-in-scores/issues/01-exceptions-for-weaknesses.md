# 01: 對弱點的例外

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0022 的票 01 到 06（例外的申請、簽核、生效）；FEAT-0027 的票 03、05（弱點的發現、`FindingSubjectSource` 的 `weakness` 實作）。只動 smc-backend。

**What to build:** 例外的依據多一種 `weakness`，範圍多一種 `weakness`（整個弱點）：申請、試算、送出、核准、涵蓋和之後才符合的發現，對弱點的發現都走得通。流程、政策、關卡和期限不改。

## 不能動的

- `exception` 只認 `core` 的發現：弱點的發現是哪個弱點，讀 `core.pub_finding` 的依據，不讀 `vuln` 的表。弱點存不存在、它的編號和名稱，問 `FindingSubjectSource`。
- 一張例外只對一個弱點（EXCEPT-Q14）。
- 整個弱點的申請照整條控制項的規則（EXCEPT-Q18）：沒有區域、申請和核准都要全部區域、多一關。
- 送出時最多蓋 5,000 筆不變。
- 例外不改發現的狀態、嚴重度和任何評估結果。

## Backend

- [ ] AC-0031-01 依據：`createExceptionRequest`、`replaceExceptionRequest`、`previewExceptionRequest` 收 `subject.kind` 是 `weakness`、`id` 是一個弱點。不存在的弱點是 422 `exception-request.content-invalid`，`errors` 有 `/subject` 的 `exception-request.subject-not-found`，而且不往下檢查範圍。回應的 `subject` 帶弱點的編號和名稱（例：`CVE-2099-0002`、`scan-b:X-7`）。
- [ ] AC-0031-02 範圍配依據：弱點配 `finding`、`asset`、`zone`、`weakness` 存得起來。弱點配 `zone-pair`、`control`，控制項配 `weakness`，矩陣配 `weakness`，都是 `/scope/kind` 的 `exception-request.scope-not-for-subject`。範圍是 `weakness` 卻帶了 `findingIds`、`assetIds`、`zoneId`、`source`、`destination`、`services` 任何一個，是 `/scope` 的 `exception-request.scope-fields-invalid`。
- [ ] AC-0031-03 蓋住什麼（不碰資料庫的單元測試）：規格〈例子〉的 E1、E2、E3、E4、E6 各蓋住表上寫的那幾筆，不多不少。E2（資產 web-01）不蓋 dc-01 上同一個弱點的 F6；E3（區域機房）不蓋對外服務區的 F2。範圍是整個 CVE-2099-0002 時蓋 F2 和 F6。
- [ ] AC-0031-04 指名資產：web-01 上同一個弱點有兩筆發現（`tcp/443` 和 `tcp/8443`）時，範圍是資產 web-01 的申請兩筆都蓋。`isConditional` 是 false，關卡沒有 `conditional-scope` 那一關。列的資產上沒有這個弱點的發現：存得起來；送出時整張一筆都蓋不到才擋（`nothing-covered`）。
- [ ] AC-0031-05 列的發現：依據不是這個弱點的那一筆是 `/scope/findingIds/N` 的 `exception-request.finding-subject-mismatch`（一筆合規的發現、另一個弱點的發現各一個測試）。
- [ ] AC-0031-06 區域和整個弱點是條件：`isConditional` 是 true，關卡多一關、原因是 `conditional-scope`（E3 的關卡照 FEAT-0022 的政策排出來是兩關）。
- [ ] AC-0031-07 整個弱點：申請上沒有 `zoneId`。申請人的資料範圍不包含每一個最上層的區域：`/scope` 的 `exception-request.zone-scope-required`。核准、退回、駁回、往上送、撤銷的人資料範圍不是全部：403 `exception-request.zone-scope-required`。有 `exception:read` 的人不管資料範圍都讀得到這張申請，`coveredCount` 是全部的筆數；`listExceptionCoverage` 只列他範圍內的發現。
- [ ] AC-0031-08 沒有資料範圍的人：處理任務的人對派給自己群組、還沒結束的任務裡的弱點發現申請 `finding` 範圍，存得起來、送得出去。同一個人用 `asset`、`zone`、`weakness` 的範圍：分別是 `asset-not-found`、`zone-not-found`、`zone-scope-required`。別的群組的任務裡的發現是 `finding-not-found`。
- [ ] AC-0031-09 送出：歸屬的區域、嚴重度、政策、關卡、上限的天數照 FEAT-0022 算；嚴重度是蓋住的、還在的發現裡最嚴重的 `severity`（E2 蓋住 F2：重大，用重大的那一列政策）。一筆還在的都蓋不到：`blockers` 有 `nothing-covered`。整個弱點而它有超過 5,000 筆還在的發現：`too-many-findings`，申請沒有變。
- [ ] AC-0031-10 生效：最後一關核准之後，蓋住的每一筆弱點發現 `disposition` 是 `excepted`、連到這一張；`listExceptionCoverage` 列得到它們。發現的狀態、`severity` 和 `vuln` 那一邊的明細都沒有變。
- [ ] AC-0031-11 核准之後才符合的：E3 生效之後，機房多一筆 CVE-2099-0002 的發現（另一台主機）：`exception.coverage` 處理完，它有例外、`coverage` 多一列、`isAfterApproval` 是 true，申請的 `afterApprovalCount` 加一。E2 生效之後 web-01 的另一個埠多一筆：一樣。E6（指名 F6）不會多蓋任何一筆。同一個事件送兩次，`coverage` 沒有多一列。
- [ ] AC-0031-12 清單：`listExceptionRequests` 帶 `subjectKind=weakness` 和 `subjectId` 只回那個弱點的申請；只帶一個是 422 `exception-request.query-invalid`（FEAT-0022 的規則）。`countExceptionRequests` 依區域分時，整個弱點的申請和整條控制項的一樣自成一組。
- [ ] AC-0031-13 要附的數字（不當門檻）：照量測〈例外和降噪進分數〉的做法在 smc-backend 量：試算一張申請（中位數的弱點、最常見的弱點在一個區域、在一個區域加底下十個）各多久；10 萬筆新登記的發現讓 `exception.coverage` 追上要多久。和 SQL 這一層量到的並排（2.8、17.8、343 毫秒；1.5 秒）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0031 smc-backend` 的輸出。
- AC-0031-13 的數字和量的方法。
