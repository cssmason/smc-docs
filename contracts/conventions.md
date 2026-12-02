# 契約慣例

Console 和 Portal 的契約都照這裡寫。能用工具檢查的規則在 `.spectral.yaml`，由 `scripts/check.sh` 執行；表格的「檢查」欄寫著規則名稱的就是。其餘靠審查。

依據用的是公開、通行的來源：IETF 的 RFC、OWASP ASVS 5.0（應用程式安全驗證標準）、Zalando 的 RESTful API 指引（以下寫「Zalando」加規則編號）和 Google 的 API 改進提案（AIP）。SMC 沒有照單全收，和這些來源不同的地方列在〈和通行做法不同的地方〉，每一項都寫了理由。

## 路徑與命名

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-01 | 路徑以 `/api/v<主版本>/` 開頭。片段用 kebab-case、名詞複數，例如 `/exception-requests`；路徑參數用 camelCase | Zalando 129、134；參數的寫法是既有決定 | `smc-path-style` |
| API-02 | 資源用名詞，動作用 HTTP 方法表達，網址裡不放動詞。不是增刪改查的動作，寫成子資源：`POST /exception-requests/{requestId}/approval` | Zalando 141、143 | 審查 |
| API-03 | operationId 用 camelCase，動詞開頭：`getZone`、`createExceptionRequest`、`approveExceptionRequest`。回傳多筆的操作一律以 `list` 開頭 | 既有 | `smc-operation-id-camel` |
| API-04 | 欄位名稱用 camelCase。布林以 `is`、`has` 開頭，時間點以 `At` 結尾 | 既有 | `smc-property-camel`、`smc-timestamp-format` |
| API-05 | 每個操作只有一個 tag，就是模組名稱 | 既有 | `smc-single-module-tag`、`smc-tag-is-module` |

## 方法與狀態碼

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-10 | GET 不改變狀態。會改變狀態的操作用 POST、PUT、PATCH 或 DELETE | RFC 9110；ASVS 3.5.3 | 審查 |
| API-11 | 建立成功回 201 和建立的資源；讀取和修改成功回 200 和資源；刪除成功回 204，沒有內容 | RFC 9110 | 審查 |
| API-12 | 部分修改用 PATCH，內容是 JSON Merge Patch（`application/merge-patch+json`）：出現的欄位才改，`null` 表示清除 | RFC 7396 | 審查 |
| API-13 | 要跑很久的操作回 202 和一個可以查進度的資源，不讓連線等著。格式等第一個需要的功能再定 | RFC 9110；Zalando 253 | 審查 |

## 錯誤

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-20 | 4xx 和 5xx 一律是 `application/problem+json`，內容用契約的 `Problem`：`title`、`status`、`code` 必填，`detail`、`errors` 選填 | RFC 9457；Zalando 176 | `smc-error-problem-json`、`smc-problem-shape` |
| API-21 | `code` 是穩定的識別字。前端依 `code` 顯示訊息，不依 `title` 或 `detail`。格式是 `<範圍>.<原因>`，小寫英文，單字之間用連字號。範圍通常是資源名稱，例如 `note.not-found`；和資源無關的用 `auth`、`request`、`server` | RFC 9457 的擴充欄位 | 審查 |
| API-22 | 下表的 `code` 由後端的平台程式回，功能不重新定義，也不用自己產生。契約裡每個操作只要列 401 和 403（API-70），其餘平台的狀態碼不用逐一列出 | 後端的平台程式 | 後端的測試 |
| API-23 | 請求不合契約（解析失敗、缺欄位、型別不對、超出契約寫的範圍）是 400 `request.invalid`；body 帶了契約沒列的欄位是 400 `request.unknown-field`，query 帶了契約沒列的參數是 400 `request.unknown-parameter`（API-38）；另外給代碼是為了讓用戶端認得出版本不同步（API-63），回應不帶那個欄位或參數的名稱。型別不對包含 JSON 的型別和契約不同：字串、數字、布林不互相轉換，`"3"` 不是數字，`3` 不是字串，帶小數的數字不是整數；`null` 不是值，欄位設成 `null`、或物件和陣列裡有 `null` 也算（API-40）；同一個物件裡名稱出現兩次也算。資源自己的規則不合是 422，`code` 寫出資源和原因，例如 `note.body-invalid`。資源沒有擋下、到了資料庫才因為值的寫法被拒絕時（文字不是該欄位的型別、太長、超出範圍），平台回 400 `request.invalid`，不回 500；這是最後一道，資源仍然要自己檢查 | RFC 9110 | 審查 |
| API-24 | 「不存在」和「存在但呼叫者看不到」回同樣的 404 和同一個 `code`，不讓人從回應分辨資源存不存在 | RFC 9110 第 15.5.4 節；ASVS 8.2.2 | 審查；範圍外的情況要有測試 |
| API-25 | 回應不帶內部細節：例外訊息、stack trace、SQL、主機名稱都不放。`detail` 可以寫給人看的原因，不放使用者送來的原文 | ASVS 16.5.1；Zalando 177 | 審查；後端的測試 |
| API-26 | 一次有好幾個欄位不合規則時用 `errors` 陣列，每筆有 `pointer`（JSON Pointer，指向請求裡的欄位）和 `code` | RFC 9457 的範例；RFC 6901 | 審查 |
| API-27 | 和資源目前的狀態衝突，例如核准一張已經撤回的申請，回 409，`code` 寫出原因 | RFC 9110 | 審查 |
| API-28 | 每一個 `code` 寫明它的狀態碼和它在哪裡出現，一個 `code` 只有一種狀態碼。操作直接回的 `code`（平台回的除外）寫在契約那個操作的 `description` 裡，操作並列出那個狀態碼；反過來，操作列的 404、409、422 都要在 `description` 寫出是哪一個 `code`，和另一個操作一樣時也寫出來；`errors` 裡每一筆的 `code` 契約不列，`description` 指到是哪一份規格。每一個 `code` 定在規格〈規則和錯誤碼〉的表（有 `code` 那一欄）：直接回的那一列有狀態碼，`errors` 裡的那一列有 `pointer`。驗到某個 `code` 的 AC 用反引號寫出整個 `code`。全部的 `code` 列在 `contracts/CODES.md`，那一頁是算出來的 | RFC 9457 第 4 節（定一種 problem type 要寫明它配哪個狀態碼） | `scripts/check-codes.mjs` |

平台回的 `code`：

| 狀況 | 狀態碼 | `code` | 現況 |
|---|---|---|---|
| 沒登入 | 401 | `auth.unauthenticated` | 有 |
| 已登入，但沒有這個操作的權限，或缺少 CSRF token | 403 | `auth.forbidden` | 有。沒登入的寫入一律是上一列的 401，帶不帶 token 都一樣（smc-backend #69）。沒有權限時，平台不先檢查請求的內容：請求合不合契約，回應都是這一列（smc-backend #70） |
| 請求不合契約 | 400 | `request.invalid` | 有 |
| 請求的 JSON 裡，同一個物件的名稱出現兩次（API-40） | 400 | `request.invalid` | 有（smc-backend #68）；在那之前，後面的蓋掉前面的 |
| 請求的 body 帶了契約沒列的欄位（API-45） | 400 | `request.unknown-field` | 有（smc-backend #62）；在那之前回的是 `request.invalid` |
| 請求的 query 帶了契約沒列的參數（API-38） | 400 | `request.unknown-parameter` | 有（smc-backend #64）；在那之前是忽略 |
| query 不照契約的寫法：只收一個值的參數帶了兩次、陣列裡有空的值、列舉的值不是契約寫的那個樣子、query 解不開（API-36、API-38） | 400 | `request.invalid` | 有（smc-backend #64）；在那之前，前三種照樣收下，解不開的會讓 query 的內容進到 log |
| 參數裡有 NUL（`%00`），query 和表單都算；表單欄位的名稱有控制字元（API-38） | 400 | `request.invalid` | 有（smc-backend #71）；在那之前照樣收下，到了資料庫才被拒絕 |
| 帶檔案的請求（multipart）拆不開 | 400 | `request.invalid` | 有（smc-backend #70）；在那之前是 500，而且任何路徑都一樣 |
| 參數或 body 超出契約的 schema 寫的範圍：長度、大小、項數、列舉（API-32、API-43、API-47） | 400 | `request.invalid` | 有（smc-backend #63）；在那之前，參數超出範圍回的是 500 |
| 資料庫因為值的寫法拒絕，而資源沒有先擋下（API-23） | 400 | `request.invalid` | 有（smc-backend #29、#38） |
| 路徑的寫法被防火牆拒絕：有 `//` 或 `;`。有沒有登入都一樣 | 400 | `request.invalid` | 有（smc-backend #38） |
| 路徑不存在 | 404 | `request.not-found` | 有 |
| 操作在契約裡，但還沒有人實作 | 404 | `request.not-found` | 有（smc-backend #30） |
| 方法不對 | 405 | `request.method-not-allowed` | 有 |
| 容器不交給應用程式的請求：`TRACE`，`/WEB-INF`、`/META-INF` 底下的路徑。沒登入時和其他路徑一樣是 401 | 405、404 | `request.method-not-allowed`、`request.not-found` | 有；這些回應原本沒有安全標頭（smc-backend #44） |
| 回應的格式談不攏 | 406 | `request.not-acceptable` | 有 |
| 請求沒說自己多大：用 `Transfer-Encoding` 串流，沒有 `Content-Length`；兩個同時出現也算 | 411 | `request.length-required` | 有，在真的伺服器上測過（smc-backend #44） |
| 請求超過平台的大小上限（API-47）。還沒讀 body 就回；先問再送（`Expect: 100-continue`）的用戶端只會收到這個回應，不會先被叫去送 body | 413 | `request.too-large` | 有，在真的伺服器上測過（smc-backend #44） |
| 請求的格式不支援 | 415 | `request.unsupported-media-type` | 有 |
| 版本不符（API-50） | 412 | `request.precondition-failed` | 還沒做 |
| 沒帶 `If-Match`（API-50） | 428 | `request.precondition-required` | 還沒做 |
| 被限流（API-73） | 429 | `request.rate-limited` | 還沒做 |
| 沒料到的錯誤 | 5xx | `server.error` | 有 |

**平台回不了的請求。** 請求壞到容器（Tomcat）讀不了時，容器不會把它交給應用程式，自己回 400：請求行或 header 不合 HTTP 的規格、兩個 `Content-Length` 互相矛盾、header 超過 8 KB、路徑解不開（`%zz`、編碼過的斜線）、根本不是 HTTP 的位元組。`CONNECT` 回 501，不支援的 HTTP 版本回 505。這些回應不是 problem，也沒有安全標頭，內容是一頁只有標題的 HTML：不帶伺服器的名稱和版本，不重複請求的內容，請求也不留在 log 裡。回 400 的那幾種，smc-backend #44 有測試盯著。正常的用戶端送不出這種請求。正式環境由 ingress 先擋下，回什麼在部署時定（`security/baseline.md` 待決的第 4 項）。

**回答的先後。** 一個請求有好幾個地方不對時，平台照這個順序回第一個：容器讀不了的（上一段）；路徑被防火牆拒絕；大小（413、411）；沒登入（401）；寫入缺 CSRF token（403）；路徑、方法、格式（404、405、406、415）；沒有這個操作的權限（403）；請求不合契約（400）；最後才輪到資源自己的規則（422、409）。所以測 401 和 403 時不用準備合契約的請求；沒有權限的人看不出請求哪裡寫錯，但分得出路徑存不存在。順序來自平台各層的先後；大小先於登入、登入先於 CSRF token、權限先於請求的內容這三段，在真的伺服器上測過（smc-backend #44、#69、#70）。

## 列表：分頁、排序、篩選

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-30 | 回傳多筆的操作一律分頁，第一版就要有；之後才加分頁是不相容的變更 | Zalando 159；Google AIP-158 | `smc-list-pagination` |
| API-31 | 用游標分頁，不用頁碼或 offset：只能一頁一頁往後翻，不能跳到第 N 頁。query 參數是 `pageSize` 和 `pageToken`，都是選填；回應是 `{ "items": [...], "nextPageToken": "...", "totalSize": 1284, "isTotalSizeCapped": false }`，沒有下一頁就不帶 `nextPageToken` | Zalando 160、248；Google AIP-158 | `smc-list-pagination`、`smc-list-envelope` |
| API-32 | `pageSize` 在契約寫明範圍和預設值：最小 1，上限不超過 200，預設通常是 50。超出範圍照 API-23 回 400，由平台擋下，功能不用自己寫 | Google AIP-158；Zalando 109 | `smc-list-pagination`；後端的測試（契約探針） |
| API-33 | `pageToken` 對用戶端是不透明的字串：不能自己組，可能過期，也不保證換版之後還有效。有效期間可以重複使用：畫面回上一頁，就是把那一頁當初的請求再送一次。換了篩選或排序就從頭開始；token 無效或過期回 400 `request.invalid`。一頁的筆數可能比 `pageSize` 少，還有沒有下一頁只看 `nextPageToken` | Google AIP-158 | 審查 |
| API-34 | 排序要穩定：預設依建立時間由新到舊，最後一定用 `id` 分出先後。開放排序時用 `sort`，逗號分隔，前面加 `-` 表示遞減，例如 `sort=-createdAt,name`；只接受契約列舉的欄位。契約把 `sort` 寫成一個字串，不寫成陣列：陣列的值不拆逗號（API-36），拆開和檢查由功能做 | Zalando 137 | 審查 |
| API-35 | 每一頁的回應都帶總筆數，最多數到 1 萬。`totalSize` 是符合篩選、而且在呼叫者資料範圍內（API-37）的筆數，0 到 10000 的整數；`isTotalSizeCapped` 是 `true` 表示實際超過 1 萬筆，這時 `totalSize` 是 10000。兩個都必填。後端數到 10,001 筆就停，不做沒有上限的計數（資料設計慣例 DC-47）。翻頁之間資料會變，筆數以最新拿到的那一頁為準。篩選面板上各選項旁邊的筆數是另一件事：另外定欄位，數字只能來自彙總表（DC-45） | Google AIP-158；資料設計慣例 DC-44、DC-45、DC-47 | `smc-list-envelope`；範圍外的資料不計入要有測試 |
| API-36 | 篩選用 query 參數，名稱就是欄位名稱。query 的參數只有單一的值和值的陣列，不放物件。多個值就重複同一個參數（`zoneId=a&zoneId=b`）：契約把它寫成陣列，不寫 `style` 和 `explode`（OpenAPI 的預設就是重複）。一個值就是一筆，逗號是值的一部分，不會被拆開；空的值不收。範圍用 `createdAfter`、`createdBefore` 這種寫法；關鍵字用 `q` | Zalando 137、236；重複參數是 OpenAPI 對陣列參數的預設（`style: form`、`explode: true`） | `smc-query-parameter-flat`、`smc-query-array-repeated`；後端的測試（契約探針） |
| API-37 | 資料範圍（zone）由後端依使用者套用，篩選參數只能在範圍內再縮小，不能放寬。`pageToken` 只記翻到哪裡：範圍和篩選一律以這次請求和登入的使用者為準，不從 token 取 | `AGENTS.md` 底線 3、4；ASVS 8.2.2 | 審查；範圍外的情況要有測試 |
| API-38 | query 只收契約列出的參數。多帶了沒列的參數回 400 `request.unknown-parameter`，回應不帶那個參數的名稱：打錯名稱的篩選不會變成沒有篩選，畫面和後端的版本不同步也看得出來（API-63）。只收一個值的參數帶了兩次回 400 `request.invalid`，不取第一個，也不接起來。列舉只認契約寫的值，大小寫不同、前後多了空白都不算（API-43），路徑裡的列舉也一樣。單一值的參數帶了但沒有值（`kind=`）等於沒帶。參數裡有 NUL（`%00`）回 400 `request.invalid`；其他控制字元平台不擋，要擋就在契約寫 `pattern`：搜尋的關鍵字可能帶著貼進來的 tab（2026-11-22 決定）。這些由平台擋下，功能不用自己寫 | 2026-11-21 決定；Zalando 109；ASVS 15.3.7（同一個參數從好幾個地方來） | 後端的測試（契約探針、`RealServerTests`） |
| API-39 | 受區域管轄的資料，它的清單都收同樣三個依區域縮小的條件：`withinZoneId`（這幾個區域和它們的下層）、`zoneEnvironment`（區域的環境）、`zoneCloudProvider`（哪一朵雲，照區域上寫的字，不分全形半形和大小寫）。用 GET 的清單引用 `components.parameters` 的 `WithinZoneId`、`ZoneEnvironmentFilter`、`ZoneCloudProviderFilter`；條件放在 body 的清單（API-71），欄位叫 `withinZoneIds`、`zoneEnvironments`、`zoneCloudProviders`。三個條件之間、它們和其他條件之間都是「而且」，同一個條件的幾個值是「或」。不存在或看不到的區域不算錯，只是什麼都對不到（API-37）。頂部列的環境範圍只用這三個條件表示，不展開成一串區域的識別碼：幾百個識別碼放進 query 會超過網址的長度，也超過陣列的上限。`zoneId` 留給頁面自己的區域篩選：指名的那幾個區域，不含下層 | `design/README.md` 的環境範圍；2026-11-24 提出，跟著 smc-docs 的這個 PR 審查 | 審查；每一張清單各有測試 |

## 資料格式

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-40 | JSON，UTF-8。選填欄位沒有值就不出現，不用 `null` 表示沒有；PATCH 的 `null` 是例外（API-12）。請求裡出現 `null` 由平台照 API-23 回 400，功能不用處理；回應裡沒有值的欄位由平台略過，不會送出 `null`。別人定的格式裡面的 `null` 不算，進來和出去都照原樣（API-48）。同一個物件裡名稱不重複：JSON 沒有規定重複時哪一個算數，各個解析器不一樣，所以出現兩次由平台回 400，別人定的格式裡面也一樣 | RFC 8259 第 4 節；ASVS 1.5.3；Zalando 123 | 後端的測試（契約探針） |
| API-41 | 時間點用 RFC 3339、UTC、以 `Z` 結尾；日期用 `YYYY-MM-DD`；一段時間的長度用 ISO 8601 的 duration | RFC 3339；Zalando 169、127 | `smc-timestamp-format` |
| API-42 | 識別碼是 UUID 字串。回應不帶資料庫的流水號 | 資料設計慣例 DC-30 | 審查 |
| API-43 | 列舉值是小寫、連字號分隔的字串。請求裡的列舉寫 `enum`，後端照它檢查，不在清單裡的值是 400。參數（query、path）的列舉要引用 `components.schemas` 裡的 schema，不直接寫在參數上：直接寫的話，後端產生的程式把它當成一般的字串，不檢查。回應裡的列舉寫 `x-extensible-enum`，不寫 `enum`：之後加值不算破壞相容，用戶端遇到沒見過的值要照樣顯示（當成一般的文字，或歸到「其他」），不能壞掉 | 寫法和事件名稱、錯誤 `code` 一致；Zalando 108、112 | `smc-response-enum-extensible`、`smc-parameter-enum-by-reference`；`check.sh` 的 oasdiff；後端的測試（契約探針） |
| API-44 | 網段寫成 CIDR 字串，例如 `203.0.113.0/24`；port 範圍寫成 `{ "from": 1, "to": 442 }` | 資料設計慣例 DC-35 | 審查 |
| API-45 | 請求的 body 只列出允許呼叫者設定的欄位，並寫 `additionalProperties: false`，裡面巢狀的物件也一樣；帶了沒列的欄位照 API-23 回 400，不默默丟掉。請求和回應不共用同一個 schema。這條管的是 SMC 自己定的格式；別人定的格式見 API-48 | ASVS 15.3.3；Zalando 109 | `smc-request-body-closed`、`smc-request-object-closed`；後端的測試 |
| API-46 | 回應只帶用得到的欄位，schema 不寫 `additionalProperties: false`。用戶端要忽略沒見過的欄位，之後加欄位才不算破壞相容 | ASVS 15.3.1；Zalando 108、111 | 審查 |
| API-47 | 請求裡長度不固定的欄位要寫上限：字串寫 `maxLength`，陣列寫 `maxItems`。整個請求另外有平台的上限：一般 2 MB，帶檔案（multipart）10 MB，超過回 413。欄位的上限要落在平台的上限裡面，超過欄位上限時才會照 API-23 回比較明確的 400 | OWASP API Security Top 10（2023）的 API4；ASVS 2.2.1、5.2.1 | 審查；後端的測試 |
| API-48 | 別人定的格式整包收，不看裡面有哪些欄位、是什麼型別：第三方的 webhook、廠商匯出的資料、收集器轉送的原始紀錄。契約用共用的 schema `RawJson` 表示這一段（`type: object`、`x-smc-raw: true`，不列欄位，也不寫 `additionalProperties`：不寫就是都收，寫了後端的程式產生器會把它當成 map），用 `$ref` 引用；它可以是 body 裡的一個欄位，也可以是整個 body，回應要把原文送回去時也用它。不列欄位、什麼都收的物件只有這一種寫法：其他的物件要列出欄位，或寫成值有型別的 map。平台對這一段不做 API-23、API-40、API-45 的檢查，多出來的欄位和 `null` 都收（只有名稱重複照樣不收：重複的名稱本來就留不住，只會剩最後一個；2026-11-22 決定維持），後端拿到的是整棵 JSON，而且一定是物件：陣列、字串、數字和 `null` 是 400。原文照樣保存，轉成 SMC 的欄位在對應的程式裡做，每個來源有自己的測試。大小仍然受 API-47 的上限管。SMC 自己定的格式不能用它來躲檢查：畫面送的請求、收集器包在原始紀錄外面的那一層，都照 API-45 | 2026-11-21 決定；Zalando 109（不拒絕沒見過的欄位時，要寫明怎麼處理） | `smc-request-body-closed`、`smc-raw-json-name`、`smc-raw-json-shape`、`smc-raw-json-by-reference`、`smc-free-form-is-raw-json`；後端的測試（契約探針） |

## 並行修改與重試

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-50 | 可以修改的資源帶 `version`，回應用 `ETag` 標頭帶同一個值。PUT、PATCH、DELETE 要帶 `If-Match`；版本不符回 412，沒帶回 428 | RFC 9110 的條件式請求；RFC 6585；資料設計慣例 DC-32 | 審查 |
| API-51 | 不能重複執行的 POST（會寄通知、會開單）接受 `Idempotency-Key` 標頭：同一把 key 重送，得到第一次的結果 | IETF httpapi 工作組的草案，還不是 RFC；Zalando 230 | 審查 |

## 版本與相容

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-60 | 主版本寫在路徑裡。同一個主版本內只做相容的變更：加操作、加選填欄位、在回應的列舉加值（API-43） | Google AIP-185；Zalando 106、107 | `check.sh` 的 oasdiff |
| API-61 | 不相容的變更分三步：先加新的，前端改用，再刪舊的。第三步由人放行。請求的欄位或 query 參數要淘汰時，第二步之後先在契約標 `deprecated: true`，後端收下但不處理；確定沒有用戶端還在送了，才做第三步刪掉。直接刪掉的話，還開著的舊畫面送的欄位會收到 400 `request.unknown-field`，送的篩選參數會收到 400 `request.unknown-parameter`（API-38） | 既有（`contracts/AGENTS.md`）；Zalando 109 | `check.sh` 的 oasdiff：它拿不準、只給警告的變更也擋下（`--fail-on WARN`），刪掉請求的欄位或參數、改掉請求的 `pattern` 都在裡面 |
| API-62 | 要淘汰的操作在契約標 `deprecated: true`，回應帶 `Deprecation` 和 `Sunset` 標頭 | RFC 9745；RFC 8594；Zalando 187、189 | 審查 |
| API-63 | 新增請求的欄位或 query 參數時後端先上線，畫面後上。用戶端收到 400 `request.unknown-field` 或 `request.unknown-parameter`，表示它送了這一版後端不認得的欄位或參數：畫面比後端新，或還開著的是舊畫面。畫面要提示使用者重新整理，不能當成使用者填錯 | 2026-11-21 決定 | 審查；前端的測試 |

## 安全

| 編號 | 規則 | 依據 | 檢查 |
|---|---|---|---|
| API-70 | 每個操作都有 `x-smc-permission`，並列出 401 和 403 | `AGENTS.md` 底線 3；ASVS 8.2.1；Zalando 104、105 | `smc-permission`、`smc-auth-responses` |
| API-71 | 敏感資料只放在 body 或標頭，不放在路徑和 query；路徑和 query 會留在 log 和瀏覽器的紀錄裡 | ASVS 14.2.1 | 審查 |
| API-72 | 回應不可快取、不可被嵌入、不載入外部內容、不給別的來源載入。這些標頭由後端的平台程式設定，契約不用寫 | ASVS 14.3.2、3.4.3、3.4.6、3.5.8 | 後端的測試 |
| API-73 | 被限流時回 429 和 `Retry-After` 標頭 | RFC 6585；Zalando 153 | 審查 |

## 和通行做法不同的地方

| 通行做法 | SMC 的做法 | 理由 |
|---|---|---|
| Zalando 118、130：欄位和 query 參數用 snake_case | camelCase（API-01、API-04） | 既有決定。前端的 TypeScript 直接用契約的名稱，不用轉換 |
| Zalando 135：不用 `/api` 當路徑開頭 | `/api/v1/`（API-01） | 既有的路徑。後端的安全基線假設畫面和 API 在同一個站台，這時要靠 `/api` 把 API 和靜態檔分開；部署方式還沒定，見下一節 |
| Zalando 114、115：版本放在 media type，不放路徑 | 主版本放路徑（API-60） | 照 Google AIP-185。proxy 的規則和 log 直接看得到版本，後端的程式產生器也支援 |
| Zalando 111：schema 不宣告 `additionalProperties: false` | 請求宣告，回應不宣告（API-45、API-46） | 行為和 Zalando 109 相同，都是拒絕沒見過的輸入欄位。後端的請求模型由契約產生，寫進契約才擋得住。前後端用同一版契約，新增請求欄位時後端先上線 |
| Zalando 154：陣列的參數要明寫是逗號分隔（`explode: false`）還是重複（`explode: true`） | 只有重複一種，不寫就是它（API-36） | 兩種都開放的話，同一個值有兩種讀法：後端的框架原本兩種都收，`tag=a,b` 會變成兩個 tag，值裡就不能有逗號。只留 OpenAPI 的預設，前端產生的程式送的也是這一種 |
| Zalando 240：列舉值用 UPPER_SNAKE_CASE | 小寫連字號（API-43） | 和事件名稱、錯誤 `code` 的寫法一致 |
| Zalando 112（現行版）：可以再加值的列舉用 `examples` 列出目前的值，並在說明裡標示 | 回應的列舉寫 `x-extensible-enum`（API-43），這是同一條規則較早的寫法 | 檢查相容性的工具（oasdiff）認得它：加值不會被當成不相容，寫成 `enum` 加值就會被擋下；`examples` 工具分不出來是列舉還是範例 |
| Zalando 144：非必要不用 UUID | 對外的識別碼一律 UUID（API-42） | 不外露流水號，跨系統也不會撞號；資料庫用依時間排序的 UUIDv7（DC-30） |
| Google AIP-136：自訂動作寫成 `:verb` | 寫成子資源（API-02） | 照 Zalando 141，網址裡不放動詞 |
| Google AIP-158：`pageSize` 超過上限時降為上限，不算錯誤 | 回 400（API-32） | 範圍寫在契約裡，後端由契約產生檢查；超出範圍一律拒絕，和其他參數一致 |
| Zalando 254：不回總筆數；用戶端真的需要時，用 `Prefer: return=total-count` 另外要求 | 每個列表、每一頁都回，最多數到 1 萬（API-35） | 清單畫面的結果數永遠看得到（`design/patterns.md`），每個列表都用得到。Zalando 擔心的是資料變多之後計數越來越貴；數到 10,001 筆就停，成本有上限 |
| Zalando 248：回應有 `self`、`first`、`prev`、`next`、`last` 五個游標 | 只有 `nextPageToken`（API-31） | 照 Google AIP-158。往回翻由畫面記住走過的每一頁（API-33）；`last` 要先知道總數才算得出來，游標分頁不提供。之後要讓連結直接指到中間某一頁時，加 `prevPageToken` 是相容的變更 |
| Google AIP-154、Zalando 182：沒帶版本的修改照樣放行，或由 API 自己決定要不要支援 | 沒帶 `If-Match` 回 428（API-50） | 規則和例外被兩個人同時修改是實際的風險。RFC 6585 定義 428 就是為了避免後寫的蓋掉先寫的 |

## 還沒定的事

- **畫面和 API 怎麼部署。** 後端的 session cookie 設了 `SameSite` 和 `__Host-` 開頭，等於假設畫面和 API 在同一個站台。這件事還沒有寫成 ADR；如果之後要分開部署，cookie、CSRF 和 CORS 都要重新設計。
- **欄位層級的權限。** 同一個資源裡，哪些欄位哪些人看得到（ASVS 8.2.3），等第一個有這種需求的功能。
- **批次操作與匯出。** 一次處理多筆、下載大量資料的格式還沒定。
- **事件與 webhook。** 對外推送不在這份慣例的範圍，見 `domains/README.md` 的領域事件。
