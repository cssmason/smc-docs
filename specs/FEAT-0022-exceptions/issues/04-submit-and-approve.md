# 04: 送出和簽核

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03。只動 smc-backend。

**What to build:** `submitExceptionRequest`、`withdrawExceptionRequest`、`approveExceptionRequest`、`returnExceptionRequest`、`rejectExceptionRequest`、`escalateExceptionRequest`、`reassignExceptionApprovalStep`；`exception.approval_step` 這張表；編號。最後一關核准之後「生效」做的事在票 05：這一張做到狀態變成 `active`，票 05 接著做蓋住和寫回（可以一起做）。

## 不能動的

- 申請人不能決定自己的申請，在後端擋，回 403 帶代碼（AUTHZ-20、AUTHZ-21）；資料庫的 `CHECK` 是第二層。
- 狀態的轉換只有規格〈流程〉那張表列的；不合的回 409（AUTHZ-22）。
- 「誰可以做」排在「東西現在是什麼狀態」前面：不能動它的人，不會從回應知道它的狀態。
- 關卡在送出時定下來；政策之後改了不影響已經送出的。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。

## Backend

- [ ] AC-0022-32 送出：申請人送出甲：`state` 是 `pending`、`round` 是 1、`severity` 高、`limitDays` 180、`isBeyondLimit` false、`policyId` 是預設高的那一列、`submittedAt` 有值；`steps` 一關，`state` 是 `pending`、有 `openedAt`。歷程 `submitted`、稽核一筆。
- [ ] AC-0022-33 編號：第一次送出才有，樣子是 `EX-2026-` 加至少四位數字，年份是送出那一刻的（UTC）；退回再送出編號不變；兩張同時送出編號不一樣；草稿沒有編號。
- [ ] AC-0022-34 送出才擋的：規格〈規則和錯誤碼〉「只有送出才檢查的」每一列各一個：回 422 `exception-request.content-invalid`，`errors` 的 `pointer` 和 `code` 是表上寫的；之後它還是草稿、沒有編號、沒有關卡。存草稿之後 F1 被解決，送出回 `exception-request.nothing-covered`。
- [ ] AC-0022-35 核准（一關的）：有 `exception:approve`、資料範圍含台北、不是申請人的人核准甲：200，`state` 是 `active`，那一關 `approved`、有 `decidedBy` 和名字、`decidedAt`。帶的意見在歷程和那一關上；不帶也可以。（MVP-6 的出場條件 ①）
- [ ] AC-0022-36 一關一關：乙送出後三關：第一關 `pending`、後兩關 `waiting`。`sec-managers` 的人核准第一關：`state` 還是 `pending`、第二關打開、`pendingGroupRef` 是 `ciso-office`。照順序三個不同的人核准完才是 `active`。還在第一關時 `ciso-office` 的人要核准：403 `exception-request.not-in-step-group`。
- [ ] AC-0022-37 一個人只簽一關：丙（兩關都沒有群組）：核准了第一關的人再核准第二關：403 `exception-request.decided-earlier-step`；另一個人核准第二關：`active`。乙：同時在 `sec-managers` 和 `ciso-office` 的人核准了第一關，第二關他不能簽；往上送過的人也不能簽後面的。資料庫這一層：同一次送出同一個人第二列被唯一鍵拒絕。
- [ ] AC-0022-38 範圍和群組：資料範圍只有新竹的例外核准人看不到甲（台北）：四個決定都是 404。資料範圍是內網的例外核准人決定己（對外服務區）：404。資料範圍是全部、不在 `sec-managers` 的：403 `not-in-step-group`。戊（整條控制項）：資料範圍是內網的例外核准人決定：403 `exception-request.zone-scope-required`。
- [ ] AC-0022-39 不能決定自己的：申請人同時有「例外核准人」。他對自己的申請核准、退回、駁回、往上送，四個都是 403 `exception-request.approver-is-requester`；之後申請、關卡、歷程、稽核紀錄都沒有變。申請已經是 `active` 時他再核准，回的仍然是這個 403，不是 409。資料庫這一層：`decided_by` 寫成申請人被 `CHECK` 拒絕。（MVP-6 的出場條件 ①）
- [ ] AC-0022-40 退回和重送：第一關的人退回乙（意見沒寫由平台回 400）：`state` 是 `returned`，那一關 `returned`，其餘兩關還是 `waiting`。申請人把申請到的那一天改成 2027-01-20 再送出：`round` 是 2，`steps` 是重排的三關、都還沒決定，編號不變；第一次送出時決定過的人這一次可以再簽。別人換不了（403 `exception-request.not-requester`）。
- [ ] AC-0022-41 駁回和收回：駁回（意見必填）之後 `state` 是 `rejected`；再決定、換掉、送出、收回、刪掉分別是 409 `exception-request.not-pending`、`exception-request.not-editable`、`exception-request.not-editable`、`exception-request.not-withdrawable`、`exception-request.not-draft`，申請還在。申請人收回在等的、被退回的：`withdrawn`；收回草稿、生效的：409 `exception-request.not-withdrawable`；別人收回：403 `not-requester`。
- [ ] AC-0022-42 往上送：己的第一關（`sec-managers`）往上送：那一關 `escalated`，第二關（`ciso-office`）打開。甲只有一關、預設的政策沒有往上送的群組：409 `exception-request.no-escalation-group`，什麼都沒變。對外服務區的一張指名發現的申請（一關 `sec-managers`）往上送：多一關給 `ciso-office`，原因是 [`escalated`]；那一關再往上送：409 `exception-request.already-escalated`。意見必填。
- [ ] AC-0022-43 改派：有 `exception:admin`、看得到乙的人把第二關改成 `sec-directors`，一定要寫為什麼：那一關的 `groupRef` 換了，歷程一筆 `reassigned`（第幾關、意見）、稽核一筆（改前和改後）。不帶 `groupRef`：那一關變成不指定群組。已經決定的關、不存在的關、不是在等的申請：409 `exception-request.step-not-open`。看不到那張例外：404。改派的人沒有 `exception:approve` 時仍然不能簽那一關。
- [ ] AC-0022-44 放太久、政策改了：申請到的那一天是 2026-12-10 的申請，12 月 10 日（含）之後核准：409 `exception-request.until-passed`；退回可以。送出之後預設高的政策改成 30 天、多一個群組：已經在等的甲關卡和 `limitDays` 不變；被退回再送出的照新的。
- [ ] AC-0022-45 檢查的順序和版本：決定時沒帶 `If-Match` 428、不是現在的版本 412。同一關同時核准兩次：一個 200，另一個 412 或 409，那一關只有一個 `decidedBy`。對不存在的例外：404。是申請人、而且申請已經被駁回：403（先看是誰，再看狀態）。不在群組裡、而且版本不對：403（先看是誰，再看版本）。
- [ ] AC-0022-46 誰能做：`submitExceptionRequest`、`withdrawExceptionRequest` 沒有 `exception:write` 403；四個決定沒有 `exception:approve` 403（資安人員預設就是）；`reassignExceptionApprovalStep` 沒有 `exception:admin` 403（例外核准人也是）。都沒登入 401。每一個 403、409 之後申請、關卡、歷程、稽核紀錄都沒有變。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0022 smc-backend` 的輸出。
