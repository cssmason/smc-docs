# 06: 清單、誰看得到、紀錄

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 04、票 05（可以和它們一起做）。只動 smc-backend。

**What to build:** `listExceptionRequests` 和它的篩選；`exception.request` 的三條看得到的路；`isAwaitingMe` 和 `canDecide`；歷程、稽核紀錄、讀取紀錄的整套驗收。

## 不能動的

- 範圍外的例外和不存在的一樣（AUTHZ-13）；三條看得到的路寫在資料表的 row policy，用「只算一次」的寫法。
- 別人還沒送出過的草稿，誰都看不到。
- 理由、補償、意見、發現的標題不進 log、不進稽核紀錄的內容、不進事件（`AGENTS.md` 底線 6）。
- 歷程只增不改。

## Backend

- [ ] AC-0022-59 清單的順序和內容：在等的在前、打開的那一關等最久的在最上面；其餘照建立的時間新的在前。每一筆有類型、狀態、依據（編號和名稱）、`scopeKind`、`isConditional`、`zoneId`、`severity`、`requestedUntil`、申請人和名字、`coveredCount`、`afterApprovalCount`；在等的有 `pendingLevel`、`pendingGroupRef`、`stepOpenedAt`。分頁照 API-30 到 API-32。
- [ ] AC-0022-60 三條看得到的路：資料範圍只有新竹的資安人員看得到歸在新竹的、自己申請的（包含歸在別區的）、對整條控制項的；看不到台北的甲（清單沒有、讀是 404）。沒有資料範圍的任務處理人員只看得到自己申請的和對整條控制項的。資料範圍是辦公室的人看得到台北和新竹的。資料庫這一層：範圍和身分都沒有設時一筆都讀不到。
- [ ] AC-0022-61 別人的草稿：別人還沒送出過的草稿不在清單、讀是 404，就算區域在範圍內。送出過、被退回的看得到。自己的草稿在自己的清單裡。
- [ ] AC-0022-62 篩選：`state`、`kind`、`severity` 各可以給好幾個；`isMine` true 和 false；`isConditional`；`subjectKind` 加 `subjectId`（只給一個回 422 `exception-request.query-invalid`）。`zoneId`（不含下層）、`withinZoneId`（含下層）、環境、雲端供應商：帶了這四個的任何一個，對整條控制項的不在結果裡。`findingId` 給 F1：生效中蓋住它的（甲、戊），和在等、被退回而且指名它的；給一筆呼叫的人看不到的發現：空的清單。
- [ ] AC-0022-63 `isAwaitingMe` 和 `canDecide`：己在第一關時，`sec-managers`、資料範圍含對外服務區、不是申請人的人 `canDecide` 是 true，`isAwaitingMe` 找得到它；不在群組裡的、是申請人的、這一次送出決定過前一關的是 false。沒有 `exception:approve` 但其餘都符合的人也是 true。`getExceptionRequest` 每一關各自的 `canDecide` 只有打開的那一關可能是 true。
- [ ] AC-0022-64 例外頁的內容：`getExceptionRequest` 回範圍（一對區域的帶兩端的名稱、代碼和整理過的服務）、最後一次送出的關卡、歷程（最舊的在前，每一筆的人有名字）、`ETag`。依據的控制項退役之後照樣回它最後的編號和名稱；沒有模組答得出依據時只有種類和識別碼，其餘照樣讀得到。
- [ ] AC-0022-65 歷程：一張例外從建立、修改、送出、退回、再送出、兩關核准到生效，歷程照順序各一筆，有誰、什麼時候、第幾關、意見。歷程只增不改：`exception` 的帳號改不了、刪不了已經寫下的列（草稿刪掉時跟著刪的除外）。（MVP-6 的出場條件 ⑤）
- [ ] AC-0022-66 稽核紀錄：十個改變例外的操作各一筆（種類 `exception-request`，帶歸屬的區域），四個決定和改派帶第幾關和意見；建立和換掉的內容裡沒有理由和補償的文字，只有長度。歸在台北的例外，在台北的歷程（FEAT-0003 的 `listZoneHistory`）看得到。被拒絕的請求不記。（MVP-6 的出場條件 ⑤）
- [ ] AC-0022-67 讀取紀錄和誰能讀：`listExceptionRequests`（這一頁的每一張）、`getExceptionRequest` 各留讀取紀錄。`listExceptionRequests`、`getExceptionRequest`、`listExceptionCoverage` 沒登入 401、沒有 `exception:read` 403。跑過這一份全部的測試之後，log 裡找不到任何一筆標題、理由、意見的文字。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0022 smc-backend` 的輸出。
