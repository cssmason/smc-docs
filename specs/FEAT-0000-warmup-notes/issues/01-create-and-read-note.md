# 01：建立與讀取個人便條

Status: ready-for-agent
Blocked by: 無，可以直接開始

## 要達成什麼

登入 Console 的使用者可以用 API 建立一則便條，再用 ID 讀回來；便條只有建立的人讀得到。規格在上一層的 `spec.md`，契約是 `contracts/openapi/console-api.yaml` 的 `createNote` 和 `getNote`。

這張票只有 Backend 段，沒有畫面。

## 哪些不能動

- 只動 `workflow` 模組，以及 Console 這個部署單位的 HTTP 介面。Portal 不提供這個功能。
- 不新增契約以外的操作、欄位或錯誤 `code`。
- 資料表照 spec 的「資料存在哪裡」和 `docs/data-design.md`，不新增其他資料表。
- 建立者一律取自交易的 `app.actor`，不接受呼叫者在內容裡指定。
- 不寫稽核紀錄，不發事件；spec 已經標了 `SPEC-GAP(FEAT-0000)`。
- 不改 harness 檔案。需要改的時候停下來說明。

## Backend

怎樣算完成：下面每一條都有自動化測試，測試名稱帶 AC 編號；`scripts/verify.sh` 通過。

- [ ] AC-0000-01 有 `workflow:write` 權限的登入使用者，用 1 到 200 個字元的內容建立便條，得到 201；回應的 `body` 和送出的相同，`createdBy` 是登入的使用者，`id` 和 `createdAt` 由系統產生。
- [ ] AC-0000-02 建立之後，`workflow` schema 的 `note` 資料表多一筆，`created_by` 是登入的使用者。
- [ ] AC-0000-03 內容是空字串、只有空白，或超過 200 個字元時，得到 422，`code` 是 `note.body-invalid`，資料表沒有多出資料。
- [ ] AC-0000-04 有 `workflow:read` 權限的建立者用 ID 讀取，得到 200，內容和建立時的回應相同。
- [ ] AC-0000-05 另一位有 `workflow:read` 權限的使用者讀同一個 ID，得到 404，`code` 是 `note.not-found`；讀一個不存在的 ID 得到相同的回應。
- [ ] AC-0000-06 沒登入時，兩個操作都得到 401，`code` 是 `auth.unauthenticated`。
- [ ] AC-0000-07 登入但沒有對應的權限時，兩個操作都得到 403，`code` 是 `auth.forbidden`；便條沒有被建立。

要附的證據：`scripts/verify.sh` 的完整輸出；在 smc-docs 執行 `scripts/trace.sh FEAT-0000 <這個 repo 的名稱>` 的輸出，七條 AC 都要找得到測試。
