# 物件儲存用 SeaweedFS

資料庫備份、封存的歷史資料、附件和稽核錨點都需要一個 S3 相容、可以自建的儲存。用 SeaweedFS 4.x（2026-11 決定）：Apache 2.0 授權，支援 Object Lock。MinIO 社群版已經封存，不列入。

- 建四個 bucket：備份與 WAL、封存的 Parquet、附件、稽核錨點。
- 稽核錨點的 bucket 在建立時就開 Object Lock，之後不能補開。
- 備份放在資料庫所在的 K8s 叢集之外。

## 後果

開發期用不到它，smc-backend 的 compose 只有 PostgreSQL；第一個需要附件或封存的功能出現時，再加進開發環境。

## 還沒驗證

整份都還沒驗證。要到 K8s 階段才能確認 Object Lock 確實擋下刪除和覆寫。
