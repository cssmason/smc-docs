# FEAT-0001 並排實驗：網段登記

> 這是後端語言並排實驗（D-60）用的功能，不是產品功能。它只留在 `feat/FEAT-0001-network-segments` 分支，不合併進 main；兩套後端各做幾次，做出來的程式也不合併。它刻意用到暖身功能沒有碰的東西：PostgreSQL 的網段型別、不重疊的排除約束、JSONB。放在 `workflow` 模組只是因為暖身已經在兩邊走過這個模組，不代表產品的模組歸屬。

## Problem Statement

資安人員要知道一個 IP 位址屬於哪一個網段。現在沒有地方登記網段，也沒有辦法查。

## Solution

登入 Console 的使用者可以登記一個網段，之後用一個 IP 位址查出它屬於哪個網段。登記過的網段彼此不能重疊，所以一個位址最多屬於一個網段。

## User Stories

1. 身為資安人員，我想登記一個網段和它的名稱，之後查得到。
2. 身為資安人員，我想替網段加上幾個自訂的屬性（例如用途、負責單位），不必等系統加欄位。
3. 身為資安人員，我想用一個 IP 位址查出它屬於哪個網段。
4. 身為資安人員，我登記的網段和已有的網段重疊時，我想被擋下來並知道原因。
5. 身為資安人員，網段寫錯（不是網段位址、遮罩不合法）或名稱空白時，我想知道原因。
6. 身為系統管理者，我希望沒登入或沒有權限的人不能登記或查詢。

## Implementation Decisions

- **模組。** 只動 `workflow`。不依賴其他模組，不發事件。
- **契約。** 這個分支的 `contracts/openapi/console-api.yaml` 只有這個功能的兩個操作（暖身功能 FEAT-0000 的操作不在這個分支的契約裡，因為實驗的起點沒有它的程式），tag 是 `workflow`：`createNetworkSegment`（`POST /api/v1/network-segments`）和 `findNetworkSegmentByAddress`（`GET /api/v1/network-segments/by-address/{address}`）。Portal 沒有這個功能。
- **權限。** `createNetworkSegment` 要 `workflow:write`，`findNetworkSegmentByAddress` 要 `workflow:read`，都已經在 `security/authorization.md` 的權限清單。沒登入回 401，登入但沒有對應的權限回 403。
- **使用者身分從哪裡來。** 和 FEAT-0000 相同：登入的 session，識別碼先用登入名稱。`SPEC-GAP(FEAT-0001)`：正式的使用者 ID 要等登入方式定案。
- **資料存在哪裡。** `workflow` schema 的一張資料表 `network_segment`，照 `docs/data-design.md`：
  - `id`：`uuid`，預設 `uuidv7()`（DC-30）。
  - `cidr`：PostgreSQL 的 `cidr` 型別，不可以是 null。不用 `text` 存。
  - `name`：`text`，1 到 100 個字元，不可以只有空白，用 `CHECK` 約束（DC-35）。照送來的內容儲存，不修剪。
  - `attributes`：`jsonb`，不可以是 null，預設是空的物件；用 `CHECK` 約束限定它是 JSON 物件。
  - `created_by`：`text`，建立者的識別碼，取自交易的 `app.actor`（DC-12），不取自 API 的內容。
  - `created_at`、`updated_at`、`version`（DC-32）。
- **不重疊由資料庫保證。** 資料表有一個排除約束：任兩列的 `cidr` 不可以重疊（`EXCLUDE USING gist (cidr inet_ops WITH &&)`）。重疊包含三種：相同、包含別人、被別人包含。程式可以先查一次，但兩個請求同時進來時要靠這個約束擋下；被約束擋下時回 409，不可以變成 500。
- **網段的寫法。** `cidr` 要是網段位址：遮罩以外的位元都是 0，例如 `192.0.2.0/24`。`192.0.2.5/24`、`192.0.2.0/33`、`not-a-network` 都不合法。回應的 `cidr` 用 PostgreSQL 輸出的寫法。IPv4 和 IPv6 都收；驗收只用 IPv4。
- **用位址查。** `findNetworkSegmentByAddress` 用資料庫的包含運算子找出包含這個位址的那一列（`cidr >>= 位址`）。因為不重疊，最多一列。找不到回 404。`address` 不是合法的 IP 位址（例如 `192.0.2.300`、`not-an-address`）回 422。帶斜線的值（例如帶了遮罩的 `192.0.2.0/24`）不在驗收範圍：網址的一段不能有斜線，這種請求到不了這個操作。
- **資料範圍（zone）。** 實驗用的網段不分區域，資料表沒有 `zone_id`。照 `security/authorization.md` 的 AUTHZ-14，這裡寫明誰看得到：有 `workflow:read` 權限的人都查得到所有網段，和誰登記的無關。AUTHZ-50 要的第三個測試因此是「不屬於任何網段的位址查不到」，也就是 AC-0001-06 的 404。`SPEC-GAP(FEAT-0001)`：產品的網段會受區域管轄。
- **稽核。** `SPEC-GAP(FEAT-0001)`：和 FEAT-0000 相同，平台的稽核表還沒有，實驗不寫稽核。
- **錯誤。** 照 `contracts/conventions.md`：`application/problem+json`，帶穩定的 `code`。用到七個：`network-segment.cidr-invalid`（422）、`network-segment.name-invalid`（422）、`network-segment.address-invalid`（422）、`network-segment.overlap`（409）、`network-segment.not-found`（404）、`auth.unauthenticated`（401）、`auth.forbidden`（403）。
- **內容的規則由功能檢查。** 契約沒有寫 `cidr` 和 `name` 的格式與長度，框架不會先擋下；這些規則由 `workflow` 模組檢查，不合就回對應的 422。`cidr` 和 `name` 都不合時回 `network-segment.cidr-invalid`。
- **不在驗收範圍的輸入。** 請求缺少 `cidr` 或 `name`、`attributes` 不是物件或它的值不是字串、帶了契約沒列的欄位、JSON 格式錯誤，這幾種情況由平台回 400（`contracts/conventions.md` 的 API-23：帶了契約沒列的欄位是 `request.unknown-field`，其餘是 `request.invalid`），不用另外處理，也不用寫測試。
- **畫面。** 沒有畫面。這個功能只做後端，用 API 測試驗收。

## Testing Decisions

- 測試從 HTTP 這一層打進去，檢查回應的狀態碼和內容。不測內部的類別或函式怎麼分工。
- 直接查資料庫的有三種，都是驗收要的：資料表有沒有多一筆（AC-0001-02、03、04、07、08）、欄位的型別和內容（AC-0001-02）、排除約束本身（AC-0001-05）。
- 每條 AC 至少一個測試，測試名稱帶 AC 編號。
- 用真的 PostgreSQL，也就是各後端的測試資料庫。不用記憶體資料庫，不 mock 資料存取。
- 測試資料的位址只用 `192.0.2.0/24`、`198.51.100.0/24`、`203.0.113.0/24` 這三個保留網段裡的網段和位址。
- 先例：各後端現有的登入底線測試（沒登入回 401）。

## Out of Scope

- 列出、修改、刪除網段。
- 區域（zone）、網段的階層、VLAN、位址配置。
- 稽核紀錄、事件、搜尋。
- 前端畫面和 Portal。

## Further Notes

- 兩套後端用同一份 spec、同一張票、同一份契約，`.docs-ref` 釘在這個分支的同一個 commit。
- 每套後端跑幾次，每次都是全新的 session，由工具從同一個起點開始。
