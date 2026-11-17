# FEAT-0000 暖身：個人便條

> 這是並排實驗開跑前的暖身功能，不是產品功能。它只留在 `feat/FEAT-0000-warmup-notes` 分支，不合併進 main；兩套後端各做一次，做出來的程式也不合併。目的是在正式量測之前，讓「契約、migration、模組的交易、登入與權限、AC 測試」這條路在兩邊各走一遍，把 harness 的問題先找出來。編號用 0000，不占正式功能的編號。

## Problem Statement

資安人員處理事情時想隨手記一段文字，之後再回來看。現在沒有地方可以記。

## Solution

登入 Console 的使用者可以建立一則便條，之後用便條的 ID 讀回來。便條只有建立的人讀得到。

## User Stories

1. 身為資安人員，我想建立一則便條，之後才找得到當時記下的事。
2. 身為資安人員，我想用 ID 讀回自己的便條，確認內容和建立時間。
3. 身為資安人員，我不希望別人讀到我的便條，即使他知道 ID。
4. 身為資安人員，內容空白或太長時，我想知道原因，不想存進一則沒用的便條。
5. 身為系統管理者，我希望沒登入或沒有權限的人不能建立或讀取便條。

## Implementation Decisions

- **模組。** 只動 `workflow`。不依賴其他模組，不發事件。
- **契約。** `contracts/openapi/console-api.yaml` 有兩個操作，tag 是 `workflow`：`createNote`（`POST /api/v1/notes`）和 `getNote`（`GET /api/v1/notes/{noteId}`）。Portal 沒有這個功能。
- **權限。** `createNote` 要 `workflow:write`，`getNote` 要 `workflow:read`，已經加進 `security/authorization.md` 的權限清單。沒登入回 401，登入但沒有對應的權限回 403。
- **使用者身分從哪裡來。** 登入的 session。使用者的識別碼先用登入名稱。`SPEC-GAP(FEAT-0000)`：正式的使用者 ID 要等登入方式定案。測試用各後端提供的方式當作已登入，權限直接給測試用的使用者；使用者怎麼得到權限（角色、群組）不在這個功能裡。
- **資料存在哪裡。** `workflow` schema 的一張資料表 `note`，照 `docs/data-design.md`：
  - `id`：`uuid`，預設 `uuidv7()`（DC-30）。
  - `body`：`text`，1 到 200 個字元，不可以只有空白，用 `CHECK` 約束（DC-35）。照送來的內容儲存，不修剪。
  - `created_by`：`text`，建立者的識別碼，不可以是空字串。
  - `created_at`、`updated_at`、`version`（DC-32）。
- **建立者由資料庫的交易決定。** 建立時，`created_by` 取自交易的 `app.actor`（DC-12），不取自 API 的內容。讀取時，查詢條件帶上 `created_by` 等於 `current_setting('app.actor', true)`，所以別人的便條和不存在的便條結果相同。`app.actor` 由平台程式設定，做法見各後端 `AGENTS.md` 的〈資料庫〉。
- **資料範圍（zone）。** 便條屬於個人，不受區域管轄，資料表沒有 `zone_id`。照 `security/authorization.md` 的 AUTHZ-14，這裡寫明誰看得到：只有建立的人。AUTHZ-50 要的第三個測試因此是「別人的便條讀不到」，也就是 AC-0000-05。
- **稽核。** `SPEC-GAP(FEAT-0000)`：建立便條會改變狀態，照 DC-70 要寫稽核紀錄，但平台的稽核表 `core.audit_event` 和 core 的寫入函數還沒有。暖身不寫稽核。
- **錯誤。** 照 `contracts/conventions.md`：`application/problem+json`，帶穩定的 `code`。用到四個：`note.body-invalid`（422）、`note.not-found`（404）、`auth.unauthenticated`（401）、`auth.forbidden`（403）。
- **內容的規則由功能檢查。** 契約的 `body` 沒有寫長度限制，框架不會先擋下；1 到 200 個字元、不可以只有空白這條規則由 `workflow` 模組檢查，不合就回 422 `note.body-invalid`。
- **不在驗收範圍的輸入。** `noteId` 不是 UUID、請求缺少 `body` 欄位、帶了契約沒列的欄位、JSON 格式錯誤，這幾種情況由平台回 400 `request.invalid`（`contracts/conventions.md` 的 API-23），不用另外處理，也不用寫測試。
- **畫面。** 沒有畫面。這個功能只做後端，用 API 測試驗收。

## Testing Decisions

- 測試從 HTTP 這一層打進去，檢查回應的狀態碼和內容。只有「資料表多了一筆」這一項直接查資料庫。不測內部的類別或函式怎麼分工。
- 每條 AC 至少一個測試，測試名稱帶 AC 編號。
- 用真的 PostgreSQL，也就是各後端的測試資料庫。不用記憶體資料庫，不 mock 資料存取。
- 先例：各後端現有的登入底線測試（沒登入回 401）。

## Out of Scope

- 列出、修改、刪除便條。
- 把便條分享給別人。
- 稽核紀錄、事件、搜尋。
- 前端畫面和 Portal。

## Further Notes

- 兩套後端用同一份 spec、同一張票、同一份契約，`.docs-ref` 釘在這個分支的同一個 commit。
- 暖身不計分。跑的時候記下卡住的地方：是 harness 的問題（規則寫錯、指令不對、文件沒寫清楚）就修 harness，程式本身不修。
