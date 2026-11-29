# 主資料庫用 PostgreSQL 18 加 pg_bigm

SMC 要存關聯資料、做中文搜尋、比對網段與時間區間、保存稽核與歷史資料；維運的是一個小團隊，元件都要自建，而且只用開源授權。主資料庫用 PostgreSQL 18（18.7 以上），加上 pg_bigm 1.2-20250903、pg_trgm、btree_gist、btree_gin，K8s 上再加 pgaudit（2026-11 決定）。搜尋、網段、區間、稽核都在同一套資料庫裡完成，要常駐維運的有狀態元件只剩資料庫和物件儲存兩套。

- **一個叢集、一個資料庫。** 每個模組一個 schema 和專屬帳號，跨模組只讀對方公開的 view。規則在 `docs/data-design.md`。
- **建庫參數。** 編碼 UTF8、排序規則 C、字元分類 zh_TW.UTF-8、locale 提供者 libc。建庫後不能改。
- **K8s。** CloudNativePG 1.30.x，一主二備、同步複寫。它的預設字元分類是 C，叢集定義裡要明確寫出來。

## 依據

資料庫 PoC 的十項測試、62 個判定項目，在 Mac 上四成資料量全部通過。Ubuntu 上完整資料量的結果出來後，回來更新這一段。

## 排除的方案

MongoDB、CockroachDB、Redis、Elasticsearch 的授權不符合；分散式 SQL 對單一小團隊是過度設計；ParadeDB 社群版的搜尋索引不會複寫到 standby。

## 後果

- pg_bigm 要自建映像檔，PostgreSQL 每次出修補版都要重建。
- 版本不能低於 18.7：2026 年 11 月 12 日這一版修了會讓 GIN 索引損壞的問題，而搜尋索引全部是 GIN。
- 某個模組的寫入或儲存量佔整體一半以上時，用 logical replication 搬到獨立的叢集。
- 2027 年第一季後評估 PostgreSQL 19，條件是 CloudNativePG 和 pg_bigm 都支援，而且 19 已經出過修補版。

## 還沒驗證

Ubuntu 上的完整資料量；K8s 上的切換與還原。
