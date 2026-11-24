# 模組

三個 repo 用同一組模組名稱：後端模組、前端模組、契約的 tag 和權限前綴都一樣。新增或改名模組前先寫 ADR，並同步 `.spectral.yaml` 的 `smc-tag-is-module`（`scripts/check.sh` 會比對）。

模組名稱定了 22 個（2026-11-16）。下面這張表只列契約的 tag 可以用的 11 個：前 10 個後端已經有骨架；`report` 是契約先用了它的 tag，骨架由 FEAT-0010 建。22 個各負責什麼、誰需要誰，在 `modules.md`。一個模組裡每個元件的設計寫成元件頁，放在 `domains/<模組>/`，寫法見 `component-page.md`。

| 模組 | 職責 |
|---|---|
| `core` | 資產與身分解析、負責人、zone、crown jewels、權限與稽核、資料來源與匯入批次的登錄 |
| `workflow` | 任務、SLA、ITSM 派送、自動化規則 |
| `exception` | 資安例外 |
| `connectivity` | 網路連通性 |
| `vuln` | 發現與弱點 |
| `compliance` | golden rule、控制項、框架對應 |
| `graph` | 跨模組資產圖、攻擊路徑、choke point（read model） |
| `scoring` | 統一風險評分 |
| `ctem` | 曝險訊號、外部攻擊面、曝險驗證 |
| `search` | 跨模組搜尋（read model） |
| `report` | 總覽的版面、每天的快照；之後的趨勢和合規報表 |

依賴方向見 `modules.md`。目前寫進建置的只有 scoring 依賴 ctem，其餘是功能拆解時整理的資料流向，在元件頁或規格確認後才算數。

## 領域事件

- 跨部署單位的事件命名為 `smc.<module>.<event>`，例如 `smc.exception.request-approved`。
- 內容只帶 ID 和值，加上 `occurredAt` 和 entity 的版本號，讓接收端可以丟掉過時的事件。
- 欄位只增不改；不相容時改用新的事件名稱。
- 各模組的事件寫在 `domains/<module>/events.md`。broker 尚未定案。
- 事件、稽核紀錄和契約提到一種實體時，用 `entity-kinds.md` 的代碼；`scripts/check.sh` 會核對。
