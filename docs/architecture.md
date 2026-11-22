# 架構總覽與選型

SMC 分幾層、每一層之間通過什麼、每一項技術選了什麼和為什麼。這份是總覽：每一項的決定在它引用的 ADR 或規則裡，兩邊寫的不一樣時以那邊為準。

- **讀者。** 新加入的開發者、要評估這套架構的人，以及和使用者討論時要回答「為什麼這樣做」的人。
- **資料範圍。** 2026-11-22 之前的決定。狀態寫「方向」的還沒有 ADR，寫「還沒定」的沒有決定。
- **數字。** 都來自引用的 ADR，這裡沒有另外量。
- **不在這裡的。** 每個模組裡面怎麼設計，寫在 `domains/<模組>/` 的元件頁。

## 分層

從使用者往下到資料。一列是一個元件；同一層的排在一起。

| 層 | 元件 | 做什麼 | 用什麼做 | 狀態 | 依據 |
|---|---|---|---|---|---|
| 使用者 | 資安人員 | 在 Console 處理曝險、合規、例外、資產與任務 | | 已定 | `AGENTS.md` |
| 使用者 | IT 人員與一般員工 | 在 Portal 看自己保管的資產、訓練和要處理的事 | | 已定 | `AGENTS.md` |
| 畫面 | Console | 給資安人員的主控台 | React 19、Vite 8、TanStack Router 與 Query、React Aria Components、Tailwind 4 | 已定 | smc-frontend 的 `AGENTS.md` |
| 畫面 | Portal | 給全公司員工的入口，和 Console 是兩個 app | 和 Console 相同 | 已定 | smc-frontend 的 `AGENTS.md` |
| 畫面 | 共用的套件 | 元件（`@smc/ui`）、由契約產生的查詢和 mock（`@smc/api`）、和後端同名的模組套件 | orval、msw；主題由 `design/tokens.json` 產生 | 已定 | smc-frontend 的 `AGENTS.md` |
| API | console-api | Console 的 API | Spring Boot 4、Java 21 | 已定 | ADR 0009 |
| API | portal-api | Portal 的 API。不能含 `ctem`、`connectivity`、`graph` 和任何 engine | Spring Boot 4、Java 21 | 已定 | smc-backend 的 `AGENTS.md` |
| API | 平台 | 每個部署單位共用：預設拒絕、授權檢查、照契約檢查請求、交易、migration | Spring Security、`libs/smc-runtime` | 已定 | `security/baseline.md` |
| 背景工作 | ingest-worker | 收資料來源送進來的資料，存成來源紀錄 | | 方向，還沒建 | `docs/data-design.md`〈外部來源資料〉 |
| 背景工作 | analysis-worker | 規則評估、攻擊路徑、評分這類重的計算 | | 方向，還沒建 | 沒有 ADR |
| 背景工作 | collector | 部署在 DMZ 或 OT，讀取來源，只透過 ingest API 送資料 | | 方向，還沒建 | ADR 0008 |
| 模組 | 22 個領域模組 | 一個領域一個模組：規則、entity、migration 和交易都在模組裡 | Spring Modulith 驗證邊界；JPA 加 Flyway | 已定 | ADR 0009；`domains/modules.md` |
| 資料 | PostgreSQL | 一個叢集、一個資料庫；每個模組一個 schema 和一個帳號 | PostgreSQL 18.7 以上，pg_bigm | 已定 | ADR 0002 |
| 資料 | 搜尋的讀模型 | 跨類型搜尋，唯一入口是 `search.find()` | 在 PostgreSQL 裡 | 已定 | ADR 0003 |
| 資料 | outbox | 資料和事件寫在同一個交易，接收端分批取件 | 在 PostgreSQL 裡 | 已定，表還沒建 | ADR 0008 |
| 資料 | 物件儲存 | 備份、封存的歷史資料、附件、稽核錨點 | SeaweedFS 4.x | 已定，還沒驗證 | ADR 0004 |
| 外部 | 身分提供者 | 登入、多因子驗證、條件式存取 | OpenID Connect | 方向 | `security/baseline.md` 待決的第 1 項；AUTHZ-08 |
| 外部 | 資料來源 | 掃描器、資產清冊、端點防護、防火牆管理、雲端、身分目錄 | 各來源一個連接器 | 還沒定要接哪些 | `docs/data-design.md`〈外部來源資料〉 |

## 邊界

每一層之間只有一種東西通過。架構的規則大部分就是這幾條。

| 邊界 | 通過的東西 | 擋下什麼 | 依據 |
|---|---|---|---|
| 畫面和 API | 只有契約（OpenAPI 3.1）定義的請求和回應；瀏覽器只拿 session cookie，不拿 token | 前後端各自發明欄位；兩邊都由契約產生程式碼，對不上就建置失敗 | `AGENTS.md` 底線 2；`contracts/conventions.md` |
| API 和模組 | controller 只實作契約產生的介面，把模組的結果轉成回應；權限由介面帶著 | controller 自己寫 SQL、開交易或另外定權限 | AUTHZ-05 |
| 模組和模組 | 只讀對方公開的 `pub_` view 或函數；其餘靠事件 | 直接讀寫別的模組的資料表；跨 schema 的外鍵 | DC-13、DC-14 |
| 模組和資料庫 | 每個交易切換到模組自己的帳號，帶著使用者和他的區域範圍 | 用一個全能的帳號連線；交易之外讀資料 | DC-11、DC-12 |
| 外部資料和實體 | 收進來的資料先存成來源紀錄，實體只由整併算出來 | 收集器或連接器直接改實體 | DC-112 |
| 收集器和後端 | 只走 ingest API | 收集器直接連資料庫 | ADR 0008 |
| 三個 repo | code repo 只讀 smc-docs，版本釘在 `.docs-ref`；前後端只透過契約溝通 | 需求寫在程式或口頭約定裡 | `AGENTS.md` |

## 安全的幾層

一個請求要過的關，由外到內。目標是 OWASP ASVS 5.0 第 3 級，逐條的現況在 `security/asvs-l3.md`。

| 層 | 做什麼 | 現況 | 依據 |
|---|---|---|---|
| ingress | TLS、請求大小上限、限流、指名可信任的代理 | 還沒部署 | `security/baseline.md` 待決的第 4、7 項 |
| 平台 | 預設拒絕、安全標頭、CSRF、大小上限、照契約檢查請求 | 有，每次建置都測 | `security/baseline.md` |
| 登入 | 沒登入回 401 | 預設拒絕有了，登入功能還沒做 | SEC-30 |
| 權限 | 每個操作檢查契約寫的權限，沒有就回 403，而且在讀請求的內容之前 | 有 | AUTHZ-03、AUTHZ-05 |
| 資料範圍 | 只看得到自己區域的資料，範圍外的當作不存在 | 平台會把範圍帶進交易；過濾由每個功能做 | AUTHZ-10 到 AUTHZ-13 |
| 資料庫 | 交易裡只有所屬模組的帳號，碰不到別的模組的資料表 | 有 | DC-11 |
| 稽核 | 改變狀態的操作和敏感資料的讀取都留紀錄；紀錄只能新增，串成雜湊鏈 | 做法定了，表還沒建 | ADR 0007；LOG-08 |

## 選型

每一項寫選了什麼、沒選什麼、為什麼、驗證到哪裡。「什麼時候重新看」是事先寫下的條件：條件沒出現就不換。

| 題目 | 選了什麼 | 沒選的 | 為什麼 | 驗證到哪裡 | 什麼時候重新看 | 狀態 | 依據 |
|---|---|---|---|---|---|---|---|
| 主資料庫 | PostgreSQL 18（18.7 以上），加 pg_bigm、pg_trgm、btree_gist、btree_gin | MongoDB、CockroachDB、Redis、Elasticsearch（授權不符合）；分散式 SQL（對一個小團隊是過度設計）；ParadeDB 社群版（搜尋索引不會複寫到 standby） | 搜尋、網段、區間、稽核都在同一套資料庫裡完成，要常駐維運的有狀態元件只剩資料庫和物件儲存 | PoC 十項測試、62 個判定項目，在 Mac 上四成資料量全部通過。Ubuntu 上的完整資料量、K8s 上的切換與還原還沒驗證 | 2027 年第一季後評估 PostgreSQL 19 | 已定 | ADR 0002 |
| 搜尋 | 在 PostgreSQL 裡做：pg_bigm 的索引、讀模型、唯一入口 `search.find()` | 另外架搜尋引擎；pg_trgm；用 Row-Level Security 做搜尋的範圍 | 兩個字的關鍵字 6.5 毫秒，pg_trgm 是 32 毫秒；範圍寫在函數裡 16 毫秒，Row-Level Security 是 1,075 毫秒 | PoC 每個決定都有對照組，數字是 Mac 上四成資料量的 p95 | 搜尋文件超過約 1,000 萬筆、要全文搜尋大量 log、要錯字容忍或同義詞時，評估 OpenSearch | 已定 | ADR 0003；ADR 0001 |
| 事件 | PostgreSQL 的 outbox | 一開始就架 message broker | 每秒 200 筆變更時投影延遲 216 毫秒，標準是 5,000 毫秒；少維運一套有狀態的元件；之後加 broker 不用重寫 | PoC 量過延遲。多個部署單位同時取件沒有涵蓋 | 輪詢的延遲或吞吐不足，或外部系統要訂閱事件時，再選 RabbitMQ 或 Kafka | 已定 | ADR 0008 |
| 物件儲存 | SeaweedFS 4.x | MinIO 社群版（已經封存） | Apache 2.0 授權，支援 Object Lock，可以自建 | 整份還沒驗證 | K8s 階段確認 Object Lock 擋得下刪除和覆寫 | 已定，還沒驗證 | ADR 0004 |
| 圖與攻擊路徑 | PostgreSQL 的節點表和邊表，遞迴查詢加批次計算 | 另外架圖資料庫 | 圖的功能排在 P2，MVP 沒有 | 遞迴查詢的批次時間 PoC 沒有涵蓋，做圖的第一個功能之前要量 | 批次超過排程時間，或要互動式的多跳查詢時，先評估 Apache AGE，再不夠用 Neo4j 社群版 | 已定，還沒量 | ADR 0005 |
| 歷史資料 | 按月分割；舊月份封存成 Parquet，用 DuckDB 2.0.0 LTS 查 | 全部留在主表 | 只增不減的資料放在主表會越來越慢，趨勢報表卻要看好幾年 | PoC 在持續寫入下每秒 2,997 列，標準是 2,850 列；封存後筆數和原表一致。K8s 上的排程還沒驗證 | 明細掃描超過數十秒，或要在數十億列上做秒級的互動查詢時，評估 ClickHouse | 已定 | ADR 0006 |
| 稽核防竄改 | 只能新增的雜湊鏈，每日把鏈尾寫到開了 Object Lock 的 bucket | 只靠資料庫的權限 | 資料庫的管理者能停用觸發器，所以要有資料庫之外的錨點才算完整 | PoC 在竄改後指出了正確的那一筆；8 個連線同時寫入每秒 3,984 筆。Object Lock 還沒驗證 | | 已定 | ADR 0007 |
| 後端 | Spring Boot 4 多模組，用 Spring Modulith 驗證模組邊界 | Django | 兩套後端用同一份規格、票、契約和資料庫並排做了實驗，照事先定的評分表是 4.55 分對 4.40 分；事先定的規則是差距不到 0.5 分就不換 | 同一張票兩套各做 3 次，六次都是第一次驗證就通過 | | 已定，2026-11-21 | ADR 0009 |
| 資料存取 | JPA 的 entity 和 repository；資料表只由 SQL 的 migration 建立 | 用 `JdbcClient` 直接寫 SQL（實驗當時的做法） | 2026-11-21 的決定。資料表和規格逐行相同這一點不變：Hibernate 不建也不改資料表，測試和啟動時都拿 entity 和資料表比對 | 改用 JPA 之後同一張票再做 3 次，都是第一次驗證就通過，agent 看不到的 28 項檢查三次都通過 | | 已定 | ADR 0009；smc-backend 的 ADR 0004 |
| 測試資料庫 | 測試用 Testcontainers 啟動自己的 PostgreSQL | 連開發環境的資料庫再複製一份（原本的做法） | 跑測試只要 Docker 開著，不會碰到開發用的資料；映像檔和初始化腳本和開發環境是同一份 | 每次建置都在跑。公司的 CI 和開發機能不能跑 Docker 還沒有答案 | 公司不能跑 Docker 時，加回「連到一台現成的 PostgreSQL」 | 已定，2026-11-21 | DC-92；smc-backend 的 ADR 0003 |
| API | 契約先行：OpenAPI 3.1，前後端都由契約產生程式碼 | 由後端的程式碼產生契約 | 前後端只透過契約溝通；授權和請求的檢查也由契約產生，功能不用各寫一次 | 後端每次建置都跑一份契約探針，看呼叫的人實際拿到什麼 | | 已定 | `AGENTS.md` 底線 2；`contracts/conventions.md` |
| 前端 | React、Vite、Tailwind；路由用 TanStack Router；元件用 React Aria Components | React Router、Radix；表格不用 TanStack Table | 理由沒有寫成 ADR | | | 已定；缺 ADR | smc-frontend 的 `AGENTS.md` |
| 外部標準 | 資料表自己設計，欄位的意義和列舉值對齊 OCSF 1.9.0 | 直接拿標準當資料表結構 | 那樣做的話標準升版就是資料庫的結構變更，命名也和 SMC 的慣例衝突 | 對照表的欄位對 1.9.0 的 schema 逐欄查過 | 標準升版時，改對照表並列出受影響的欄位 | 已定 | ADR 0010 |
| 外部資料 | 先存成來源紀錄，實體由整併算出來 | 收進來直接寫進實體 | 資料來自很多系統、彼此會矛盾；出問題時要能從實體往回查到來源和那一次匯入 | 草稿的六張表在 PostgreSQL 16 上用假資料跑過，18 上還沒 | | 已定 | ADR 0011 |
| 模組的隔離 | 一個模組一個 schema 和一個資料庫帳號，每個交易切換到模組的帳號 | 每個部署單位一個帳號，模組邊界只靠程式檢查 | 程式繞過模組邊界時，資料庫會拒絕 | 做出來了，改用 JPA 之後也一樣。實際用起來的負擔要靠第一個正式功能看 | 做不下去時退回每個部署單位一個帳號 | 已定 | DC-11、DC-12 |
| 登入 | 由後端向身分提供者換取並保管 token，瀏覽器只拿 session cookie | 瀏覽器自己保管 token | SMC 不保存密碼，多因子驗證交給身分提供者 | 還沒做 | | 方向 | `security/baseline.md` 待決的第 1 項 |
| 部署 | 地端 Kubernetes；資料庫用 CloudNativePG 1.30.x，一主二備、同步複寫 | | 元件都要自建 | 切換與還原還沒驗證；畫面和 API 怎麼部署還沒定 | | 資料庫的部分已定 | ADR 0002；`security/baseline.md` 待決的第 4 項 |
| 安全基線 | OWASP ASVS 5.0 第 3 級 | 第 2 級（原本的目標） | 2026-11-21 的決定 | 345 條逐條對照過，現況和缺口在對照表 | | 已定 | `security/asvs-l3.md` |

## 還沒有 ADR 的

選型表裡狀態不是「已定」、或寫「缺 ADR」的，各差什麼：

- **前端的選型。** 選了什麼寫在 smc-frontend 的 `AGENTS.md`，為什麼沒選 React Router、Radix 和 TanStack Table 沒有留在任何 repo。補一份 ADR 之前，這一項的理由只能問當時做決定的人。
- **登入。** 方向有了，身分提供者是哪一個、Portal 的使用者怎麼登入還沒定，要到公司才問得到。
- **部署。** 資料庫以外的部分還沒有決定：畫面和 API 怎麼部署、migration 由誰在什麼時候執行、背景工作的三個部署單位什麼時候建。
- **背景工作。** ingest-worker、analysis-worker、collector 只有名稱。第一個要收外部資料的元件（資料來源與匯入）寫元件頁時，一起定它們各做什麼。
