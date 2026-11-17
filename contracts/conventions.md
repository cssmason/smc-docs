# 契約慣例

Console 和 Portal 的契約都照這裡寫。能用工具檢查的規則在 `.spectral.yaml`，由 `scripts/check.sh` 執行；表格的「檢查」欄寫著規則名稱的就是。其餘靠審查。

依據用的是公開、通行的來源：IETF 的 RFC、OWASP ASVS 5.0（應用程式安全驗證標準）、Zalando 和 Google 公開的 API 設計指引。這裡只採用和 SMC 相符的部分，沒有照單全收。

## 路徑與命名

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-01 | 路徑以 `/api/v<主版本>/` 開頭。片段用 kebab-case、名詞複數，例如 `/exception-requests`；路徑參數用 camelCase | Zalando 指引 | `smc-path-style` |
| API-02 | 資源用名詞，動作用 HTTP 方法表達。不是增刪改查的動作，寫成子資源：`POST /exception-requests/{requestId}/approval` | Zalando 指引；Google AIP-136 | 審查 |
| API-03 | operationId 用 camelCase，動詞開頭：`getZone`、`createExceptionRequest`、`approveExceptionRequest`。回傳多筆的操作一律以 `list` 開頭 | 既有 | `smc-operation-id-camel` |
| API-04 | 欄位名稱用 camelCase。布林以 `is`、`has` 開頭，時間點以 `At` 結尾 | 既有 | `smc-property-camel`、`smc-timestamp-format` |
| API-05 | 每個操作只有一個 tag，就是模組名稱 | 既有 | `smc-single-module-tag`、`smc-tag-is-module` |

## 方法與狀態碼

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-10 | GET 不改變狀態。會改變狀態的操作用 POST、PUT、PATCH 或 DELETE | RFC 9110；ASVS 3.5.3 | 審查 |
| API-11 | 建立成功回 201 和建立的資源；讀取和修改成功回 200 和資源；刪除成功回 204，沒有內容 | RFC 9110 | 審查 |
| API-12 | 部分修改用 PATCH，內容是 JSON Merge Patch（`application/merge-patch+json`）：出現的欄位才改，`null` 表示清除 | RFC 7396 | 審查 |
| API-13 | 要跑很久的操作回 202 和一個可以查進度的資源，不讓連線等著。格式等第一個需要的功能再定 | RFC 9110 | 審查 |

## 錯誤

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-20 | 4xx 和 5xx 一律是 `application/problem+json`，內容用契約的 `Problem`：`title`、`status`、`code` 必填，`detail`、`errors` 選填 | RFC 9457 | `smc-error-problem-json`、`smc-problem-shape` |
| API-21 | `code` 是穩定的識別字。前端依 `code` 顯示訊息，不依 `title` 或 `detail`。格式是 `<範圍>.<原因>`，小寫英文，單字之間用連字號。範圍通常是資源名稱，例如 `note.not-found`；和資源無關的用 `auth`、`request`、`server` | RFC 9457 的擴充欄位 | 審查 |
| API-22 | 下表的 `code` 由後端的平台程式回，功能不重新定義，也不用自己產生 | 兩套後端的平台程式 | 後端的測試 |
| API-23 | 請求的格式或型別不合契約（解析失敗、缺欄位、型別不對）是 400 `request.invalid`。資源自己的規則不合是 422，`code` 寫出資源和原因，例如 `note.body-invalid` | RFC 9110 | 審查 |
| API-24 | 「不存在」和「存在但呼叫者看不到」回同樣的 404 和同一個 `code`，不讓人從回應分辨資源存不存在 | ASVS 8.2.2 | 審查；範圍外的情況要有測試 |
| API-25 | 回應不帶內部細節：例外訊息、stack trace、SQL、主機名稱都不放。`detail` 可以寫給人看的原因，不放使用者送來的原文 | ASVS 16.5.1 | 審查 |
| API-26 | 一次有好幾個欄位不合規則時用 `errors` 陣列，每筆有 `pointer`（JSON Pointer，指向請求裡的欄位）和 `code` | RFC 9457 的範例；RFC 6901 | 審查 |
| API-27 | 和資源目前的狀態衝突，例如核准一張已經撤回的申請，回 409，`code` 寫出原因 | RFC 9110 | 審查 |

平台回的 `code`：

| 狀況 | 狀態碼 | `code` | 現況 |
|---|---|---|---|
| 沒登入 | 401 | `auth.unauthenticated` | 兩套後端都有 |
| 沒有這個操作的權限，或缺少 CSRF token | 403 | `auth.forbidden` | 兩套後端都有 |
| 格式或型別不合契約 | 400 | `request.invalid` | 兩套後端都有 |
| 路徑不存在 | 404 | `request.not-found` | 兩套後端都有 |
| 方法不對 | 405 | `request.method-not-allowed` | 兩套後端都有 |
| 回應的格式談不攏 | 406 | `request.not-acceptable` | 兩套後端都有 |
| 請求的格式不支援 | 415 | `request.unsupported-media-type` | 兩套後端都有 |
| 版本不符（API-50） | 412 | `request.precondition-failed` | 還沒做 |
| 沒帶 `If-Match`（API-50） | 428 | `request.precondition-required` | 還沒做 |
| 被限流（API-73） | 429 | `request.rate-limited` | 還沒做 |
| 沒料到的錯誤 | 5xx | `server.error` | 兩套後端都有 |

## 列表：分頁、排序、篩選

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-30 | 回傳多筆的操作一律分頁，第一版就要有；之後才加分頁是不相容的變更 | Zalando 規則 159；Google AIP-158 | `smc-list-pagination` |
| API-31 | 用游標分頁，不用頁碼或 offset。query 參數是 `pageSize`（預設 50，上限 200）和 `pageToken`；回應是 `{ "items": [...], "nextPageToken": "..." }`，沒有下一頁就不帶 `nextPageToken` | Zalando 規則 160；Google AIP-158 | `smc-list-pagination`、`smc-list-envelope` |
| API-32 | `pageToken` 對用戶端是不透明的字串：不能自己組，也不保證換版之後還有效。換了篩選或排序就從頭開始 | Google AIP-158 | 審查 |
| API-33 | 排序要穩定：預設依建立時間由新到舊，最後一定用 `id` 分出先後。開放排序時用 `sort`，逗號分隔，前面加 `-` 表示遞減，例如 `sort=-createdAt,name`；只接受契約列舉的欄位 | Zalando 指引 | 審查 |
| API-34 | 不回總筆數。畫面要顯示筆數時另外定欄位，數字只能來自彙總表；超過 1 萬筆時照資料設計慣例處理 | 資料設計慣例 DC-44、DC-45 | 審查 |
| API-35 | 篩選用 query 參數，名稱就是欄位名稱。多個值就重複同一個參數（`zoneId=a&zoneId=b`）；範圍用 `createdAfter`、`createdBefore` 這種寫法；關鍵字用 `q` | Zalando 指引 | 審查 |
| API-36 | 資料範圍（zone）由後端依使用者套用，篩選參數只能在範圍內再縮小，不能放寬 | `AGENTS.md` 底線 3、4；ASVS 8.2.2 | 審查；範圍外的情況要有測試 |

## 資料格式

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-40 | JSON，UTF-8。選填欄位沒有值就不出現，不用 `null` 表示沒有；PATCH 的 `null` 是例外（API-12） | RFC 8259 | 審查 |
| API-41 | 時間點用 RFC 3339、UTC、以 `Z` 結尾；日期用 `YYYY-MM-DD`；一段時間的長度用 ISO 8601 的 duration | RFC 3339 | `smc-timestamp-format` |
| API-42 | 識別碼是 UUID 字串。回應不帶資料庫的流水號 | 資料設計慣例 DC-30 | 審查 |
| API-43 | 列舉值是小寫、連字號分隔的字串。用戶端要能容忍沒見過的值，之後加值才不算破壞相容 | Zalando 指引 | 審查 |
| API-44 | 網段寫成 CIDR 字串，例如 `203.0.113.0/24`；port 範圍寫成 `{ "from": 1, "to": 442 }` | 資料設計慣例 DC-35 | 審查 |
| API-45 | 請求的 body 只列出允許呼叫者設定的欄位，並寫 `additionalProperties: false`；多出來的欄位後端一律不處理。回應只帶用得到的欄位 | ASVS 15.3.3、15.3.1 | `smc-request-body-closed` |

## 並行修改與重試

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-50 | 可以修改的資源帶 `version`，回應用 `ETag` 標頭帶同一個值。PUT、PATCH、DELETE 要帶 `If-Match`；版本不符回 412，沒帶回 428 | RFC 9110 的條件式請求；RFC 6585；資料設計慣例 DC-32 | 審查 |
| API-51 | 不能重複執行的 POST（會寄通知、會開單）接受 `Idempotency-Key` 標頭：同一把 key 重送，得到第一次的結果 | IETF httpapi 工作組的草案，還不是 RFC；做法已被廣泛採用 | 審查 |

## 版本與相容

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-60 | 主版本寫在路徑裡。同一個主版本內只做相容的變更：加操作、加選填欄位、加列舉值 | Zalando 指引 | `check.sh` 的 oasdiff |
| API-61 | 不相容的變更分三步：先加新的，前端改用，再刪舊的。第三步由人放行 | 既有（`contracts/AGENTS.md`） | `check.sh` 的 oasdiff |
| API-62 | 要淘汰的操作在契約標 `deprecated: true`，回應帶 `Deprecation` 和 `Sunset` 標頭 | RFC 9745；RFC 8594 | 審查 |

## 安全

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-70 | 每個操作都有 `x-smc-permission`，並列出 401 和 403 | `AGENTS.md` 底線 3；ASVS 8.2.1 | `smc-permission`、`smc-auth-responses` |
| API-71 | 敏感資料只放在 body 或標頭，不放在路徑和 query；路徑和 query 會留在 log 和瀏覽器的紀錄裡 | ASVS 14.2.1 | 審查 |
| API-72 | 回應不可快取、不可被嵌入、不載入外部內容。這些標頭由後端的平台程式設定，契約不用寫 | ASVS 14.3.2、3.4.3、3.4.6 | 後端的測試 |
| API-73 | 被限流時回 429 和 `Retry-After` 標頭 | RFC 6585 | 審查 |

## 還沒定的事

- **欄位層級的權限。** 同一個資源裡，哪些欄位哪些人看得到（ASVS 8.2.3），等第一個有這種需求的功能。
- **批次操作與匯出。** 一次處理多筆、下載大量資料的格式還沒定。
- **事件與 webhook。** 對外推送不在這份慣例的範圍，見 `domains/README.md` 的領域事件。
