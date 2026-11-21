# 資料設計慣例

給 agent 和開發者照著做的資料設計規則，共 54 條，兩套後端都適用。寫 migration 或資料存取之前先讀。決定的理由在 `docs/adr/0002` 到 `0008`。

「依據」欄寫 PoC 的已經在資料庫 PoC 量過；寫「既有」的沿用先前的決定；寫「新定」的是 2026 年 11 月為了補齊 schema、帳號、命名與 migration 而定的，要靠並排實驗和第一個正式功能驗證。

## 資料庫

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-01 | 一個叢集、一個資料庫 `smc`，所有模組共用 | PoC |
| DC-02 | 建庫參數：編碼 UTF8、排序規則 `C`、字元分類 `zh_TW.UTF-8`、locale 提供者 libc；資料庫時區 UTC。連線的時區也固定用 UTC，不跟著機器的設定 | PoC；時區新定 |
| DC-03 | 擴充套件由平台安裝：開發環境是 smc-backend 的 `dev/postgres/initdb/`，K8s 是叢集定義。migration 不建擴充套件 | 新定 |
| DC-04 | PostgreSQL 版本 18.7 以上 | PoC |
| DC-05 | 應用程式的連線設三個時間上限：一句 SQL 30 秒（`statement_timeout`）、等鎖 10 秒（`lock_timeout`）、交易閒置 60 秒（`idle_in_transaction_session_timeout`）。由平台在建立連線時設定，功能的程式不用做。真的需要更久的工作，在自己的交易裡用 `SET LOCAL` 放寬，並在 spec 寫明理由。執行 migration 的連線只設等鎖的上限（DC-85） | 新定；ASVS 15.2.2 |

## Schema 與帳號

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-10 | schema 名稱等於模組名稱；模組的資料表只放在自己的 schema。`public` 只放擴充套件 | 既有 |
| DC-11 | 帳號分三層。`smc_owner` 擁有所有 schema 與物件，不能登入。`smc_<模組>` 只能讀寫自己 schema 的資料表，不能登入。登入帳號一個部署單位一個，例如 `smc_all_in_one`、`smc_portal_api`，設成 NOINHERIT，只加入它包含的模組的帳號，本身沒有任何資料權限。另有兩個工具用的登入帳號：`smc_migrate` 只能成為 `smc_owner`，用來執行 migration；`smc_test` 只存在開發環境，用來建立和刪除測試資料庫 | 新定 |
| DC-12 | 每個交易開頭設三個值：`SET LOCAL ROLE smc_<模組>`、`SET LOCAL app.zones`（使用者的區域代碼，逗號分隔）、`SET LOCAL app.actor`（使用者 ID）。一律用 `SET LOCAL`，連線池才不會把設定帶到別的請求。這三個值由後端的平台程式設定，功能的程式不自己下這些指令；一個交易只有一個模組的身分 | PoC 驗過 `app.zones`；其餘新定 |
| DC-13 | 跨模組只能讀對方公開的 view。view 放在提供方的 schema，名稱以 `pub_` 開頭；提供方的 migration 明確授權給使用方的模組帳號，schema 的 `USAGE` 和 view 的 `SELECT` 兩個都要，少了前者會得到 `permission denied for schema`。這份授權要和程式裡宣告的模組相依一致 | 既有；命名新定；授權的寫法 2026-11-17 驗證 |
| DC-14 | 不建跨 schema 的外鍵，跨模組只存對方的 ID。模組內一律建外鍵 | 新定 |
| DC-15 | `search` schema 的資料表不授權給其他模組的帳號，只授權執行 `search.find()` | PoC |
| DC-16 | 平台稽核表是 `core.audit_event`。其他模組透過 core 公開的函數寫入，不直接寫表 | 新定 |
| DC-17 | schema 由平台建立，並設好預設權限：migration 在 schema 裡建的資料表和序列，模組自己的帳號直接可用，不用另外授權。函數預設只有自己的模組能執行，要給別的模組用，就在提供方的 migration 明確 `GRANT EXECUTE`（使用方同樣要有 schema 的 `USAGE`）。函數要做呼叫者本來沒有權限的事才宣告 `SECURITY DEFINER`，例如 core 的稽核寫入和 `search.find()`；這種函數一定寫 `SET search_path = pg_catalog, pg_temp`，參數只當資料用，不拼進 SQL | 新定；PostgreSQL 文件〈Writing SECURITY DEFINER Functions Safely〉 |
| DC-18 | 程式裡存取資料表一律寫出 schema 名稱，例如 `connectivity.golden_rule`，不靠 search path。跨模組的存取因此在 SQL 裡一定看得到對方的 schema | 新定 |
| DC-19 | `pub_` view 和 `SECURITY DEFINER` 函數是以擁有者的身分讀資料，資料表上依區域過濾的 row policy 對它們不生效：沒有設定 `app.zones` 也讀得到全部。受區域管轄的資料透過它們公開時，view 或函數自己要寫出 `app.zones` 的條件，而且要有範圍外的測試 | 新定；2026-11-17 在 PostgreSQL 18.7 驗證 |

## 命名

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-20 | 全部用小寫英文加底線。資料表用單數名詞，例如 `asset`、`exception_request`，不加模組前綴 | PoC 的寫法 |
| DC-21 | 主鍵叫 `id`，外鍵叫 `<對象>_id`。時間點以 `_at` 結尾，期間以 `_period` 結尾，布林以 `is_` 或 `has_` 開頭 | 新定 |
| DC-22 | 約束與索引的名稱：`<表>_pkey`、`<表>_<欄>_key`、`<表>_<欄>_fkey`、`<表>_<欄>_check`、`<表>_<欄>_excl`、`<表>_<欄>_idx`；pg_bigm 的索引用 `<表>_<欄>_bigm_idx` | 新定 |
| DC-23 | 公開給其他模組的 view 以 `pub_` 開頭；篩選計數用的彙總表以 `_facet` 結尾 | 新定 |

## 主鍵與共通欄位

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-30 | 會出現在 API、網址或事件裡的實體，主鍵用 `uuid`，預設值 `uuidv7()` | 新定；PoC 是用 bigint 量的 |
| DC-31 | 只增不減的大量資料，例如觀測、稽核、outbox，主鍵用 `bigint GENERATED ALWAYS AS IDENTITY` | PoC |
| DC-32 | 每張實體表都有 `created_at`、`updated_at`（`timestamptz NOT NULL`）和 `version`（`integer NOT NULL DEFAULT 0`）。`version` 用來做樂觀鎖，也放進事件 | 既有；欄位名稱新定 |
| DC-33 | 不做通用的軟刪除欄位。要保留歷史就用狀態欄或有效期間 | 新定 |
| DC-34 | 受區域管轄的資料表要有 `zone_id`，或能由關聯取得；查詢一律帶入使用者的區域範圍，範圍外的情況要有測試 | 既有 |

## 型別

DC-35：欄位型別照這張表選。網段和期間交給資料庫的型別與約束，重疊的資料在寫入時就被拒絕，不靠應用程式檢查；這一點 PoC 驗過。

| 用途 | 型別 | 說明 |
|---|---|---|
| 時間點 | `timestamptz` | 不用不帶時區的 `timestamp` |
| IP 位址與網段 | `inet`、`cidr` | 包含與交集用內建運算子，索引用 GiST |
| 期間 | `tstzrange`、`daterange` | 含起不含迄；不可重疊時用 `EXCLUDE` 約束加 btree_gist |
| port 範圍 | `int4range` | |
| 列舉值 | `text` 加 `CHECK` | 不用 PostgreSQL 的 enum 型別，之後加值比較容易 |
| 半結構資料 | `jsonb` | 只放原始資料、廠商特有欄位、證據快照；會被篩選、關聯或約束的值要升成欄位 |
| 文字 | `text` | 不用 `varchar(n)`；長度限制寫成 `CHECK` |
| 識別碼 | `uuid` | 見 DC-30 |

## 搜尋

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-40 | 搜尋文字先正規化再存：全形轉半形、轉小寫、「臺」視為「台」。用 `core.norm()`，存成自動產生的欄位，索引和查詢套用同一個函數 | PoC；函數放 core 是新定 |
| DC-41 | 清單內的關鍵字搜尋用 pg_bigm 的 GIN 索引加 `LIKE likequery(core.norm($1))`，中文和英數都一樣 | PoC |
| DC-42 | 跨類型搜尋只走 `search.find()`；沒設定 `app.zones` 就回傳 0 筆 | PoC |
| DC-43 | 搜尋的權限不靠 Row-Level Security | PoC |
| DC-44 | 符合的資料超過 1 萬筆就限量，改成從最新的往回找；畫面顯示「超過 1 萬筆」 | PoC |
| DC-45 | 篩選面板的筆數查彙總表，不直接算明細；彙總表更新時不鎖讀取 | PoC |
| DC-46 | 要被搜尋到的實體，變更時在同一個交易寫一筆 outbox 事件，由投影服務更新讀模型 | PoC |
| DC-47 | 清單的總筆數（契約的 `totalSize`，契約慣例 API-35）最多數到 1 萬：`SELECT count(*) FROM (SELECT 1 FROM … WHERE … LIMIT 10001) AS capped`，讀到 10,001 筆就停。條件和取清單那一句相同，包含資料範圍。不寫沒有上限的 `count(*)`；會被篩選的欄位要有索引，否則符合的資料很少時，這一句和取清單那一句都得掃完整張表 | 新定；上限沿用 DC-44。200 萬筆的表上量過（PostgreSQL 18.7，smc-docs #32）：符合 100 萬筆時，數到底 102 到 155 毫秒，數到 10,001 筆就停 1.5 到 1.8 毫秒 |

## 事件與 outbox

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-50 | 資料變更和事件在同一個交易寫入 | PoC |
| DC-51 | 事件命名 `smc.<module>.<event>`；內容只有 ID 與值，加上發生時間和實體的 `version`；欄位只增不改 | 既有 |
| DC-52 | 取件用 `FOR UPDATE SKIP LOCKED` 分批；處理要冪等；同一批裡同一個實體只套用最後一筆 | PoC |
| DC-53 | outbox 的實體表由後端框架決定，後端語言定案後再定 | 待定 |

## 歷史資料

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-60 | 只增不減的大量資料按月分割，分割區叫 `<表>_y2026m11` 這種形式；未來的月份預先建好 | PoC；命名新定 |
| DC-61 | 封存的順序：轉成 Parquet、核對筆數、最後才刪分割區 | PoC |
| DC-62 | 封存後的資料用 DuckDB 直接查 Parquet，不灌回資料庫 | PoC |

## 稽核

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-70 | 改變狀態的操作都寫一筆稽核紀錄：誰、何時、對什麼、改前和改後 | 既有 |
| DC-71 | 稽核表只能新增，並串成雜湊鏈；migration 不可以停用它的觸發器 | PoC |
| DC-72 | log 和稽核內容只記識別碼；設定內容和憑證不進 log | 既有 |

## Migration

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-80 | 每個模組管自己 schema 的 migration，放在模組的目錄。工具依後端而定：Spring Boot 用 Flyway，Django 用內建的 migration | 新定 |
| DC-81 | 只往前：已經合併的 migration 不修改、不刪除，要改就加新的 | 新定 |
| DC-82 | 破壞性的變更分三步，不放在同一版：先加新結構、再搬資料並改程式、最後移除舊結構 | 新定 |
| DC-83 | migration 以 `smc_owner` 的身分執行，用 `smc_migrate` 登入；應用程式的登入帳號沒有改結構的權限 | 新定 |
| DC-84 | 給其他模組的授權寫在 migration 裡：提供方負責 `GRANT` 自己的 `pub_` view 和公開的函數 | 新定 |
| DC-85 | 大表加索引用 `CREATE INDEX CONCURRENTLY`；執行 migration 的連線設 `lock_timeout` | 新定 |
| DC-86 | 測試和 CI 都在全新的資料庫從頭跑完所有 migration；有 ORM 的後端另外檢查模型和 migration 沒有落差 | 新定 |
| DC-87 | 帳號和 schema 由平台建立：開發環境是 smc-backend 的 `dev/postgres/initdb/`，K8s 用叢集定義。migration 不建帳號，也不建 schema | 新定 |

## 測試資料

| 編號 | 規則 | 依據 |
|---|---|---|
| DC-90 | 位址只用文件保留網段 192.0.2.0/24、198.51.100.0/24、203.0.113.0/24，以及 0 和 255 開頭的任意位址與遮罩 | 既有 |
| DC-91 | 只用假資料；公司環境的名稱、位址、廠牌不進 repo | 既有 |
| DC-92 | 需要資料庫的測試自己啟動一個資料庫的容器（Testcontainers），映像檔、建庫參數和初始化腳本都和開發環境的相同；在容器裡從樣板 `smc_template` 複製一個測試資料庫，從頭套上所有 migration。測試不碰有資料的資料庫，容器跑完就移除 | 2026-11-21 決定，取代原本「用開發環境的同一個資料庫服務」；smc-backend #61 |

## 還沒驗證或還沒定的事

- **每個交易切換模組帳號（DC-11、DC-12）。** 兩套後端都做出來了（2026-11-17）。Spring Boot 依 `@Transactional` 所在的 package 自動切換；Django 要明確寫出模組，而且它內建的使用者、session 資料表要另外以 core 模組的身分讀寫。實際用起來的負擔由並排實驗量。做不下去的話，退回每個部署單位一個帳號，模組邊界只靠程式檢查。
- **uuid 主鍵（DC-30）。** PoC 的數字是用 bigint 量的。搜尋讀模型改用 uuid 後，要在第一個正式功能或下一次 PoC 重量跨類型搜尋。
- **outbox 的實體表（DC-53）。** 等後端語言定案。
- **正式環境的 migration（DC-83）。** 由誰、在什麼時候執行還沒定；模組之間的 migration 有先後相依時怎麼排也還沒定。
- **讓擁有者也受 row policy 限制（DC-19）。** 資料表加 `FORCE ROW LEVEL SECURITY` 之後，`pub_` view 和 `SECURITY DEFINER` 函數會自動套用範圍，不用每個自己寫條件，漏寫就不可能發生。代價是 migration 搬資料時也看不到範圍外的資料，要另外處理。要不要改用這個做法，由第一個正式功能「網路區域樹與資料範圍」決定；在那之前照 DC-19。
- **連線數（DC-05）。** Spring Boot 用框架預設的連線池，每個部署單位 10 條；Django 每個請求開一條新的連線，沒有連線池。正式環境每個部署單位最多用幾條、連線池放在應用程式裡還是另外架，要寫成文件（ASVS 13.1.2）。等後端語言定案，和 K8s 資料平台一起定。
- **區域範圍怎麼表示（DC-12、DC-34）。** 代碼的格式、含不含子區域，由第一個正式功能「網路區域樹與資料範圍」決定。
