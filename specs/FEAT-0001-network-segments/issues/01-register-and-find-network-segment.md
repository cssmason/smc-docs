# 01：登記網段，用位址查網段

Status: ready-for-agent
Blocked by: 無，可以直接開始

## 要達成什麼

登入 Console 的使用者可以用 API 登記一個網段，再用一個 IP 位址查出它屬於哪個網段；登記過的網段不能重疊。規格在上一層的 `spec.md`，契約是 `contracts/openapi/console-api.yaml` 的 `createNetworkSegment` 和 `findNetworkSegmentByAddress`。

這張票只有 Backend 段，沒有畫面。

## 哪些不能動

- 只動 `workflow` 模組，以及 Console 這個部署單位的 HTTP 介面。Portal 不提供這個功能。
- 不新增契約以外的操作、欄位或錯誤 `code`。契約裡的 `createNote` 和 `getNote` 是另一個功能的，這張票不做。
- 資料表照 spec 的「資料存在哪裡」和 `docs/data-design.md`，不新增其他資料表。`cidr` 欄位用 PostgreSQL 的 `cidr` 型別，`attributes` 用 `jsonb`，不重疊用排除約束。
- 建立者一律取自交易的 `app.actor`，不接受呼叫者在內容裡指定。
- 不寫稽核紀錄，不發事件；spec 已經標了 `SPEC-GAP(FEAT-0001)`。
- 不改 harness 檔案。需要改的時候停下來說明。

## Backend

怎樣算完成：下面每一條都有自動化測試，測試名稱帶 AC 編號；`scripts/verify.sh` 通過。

- [ ] AC-0001-01 有 `workflow:write` 權限的登入使用者，用 `cidr` 是 `192.0.2.0/24`、`name` 是 1 到 100 個字元、`attributes` 有兩個屬性的內容登記網段，得到 201；回應的 `cidr`、`name`、`attributes` 和送出的相同，`createdBy` 是登入的使用者，`id` 和 `createdAt` 由系統產生。不帶 `attributes` 時，回應的 `attributes` 是空的物件。
- [ ] AC-0001-02 登記之後，`workflow` schema 的 `network_segment` 資料表多一筆：`cidr` 欄位的型別是 `cidr`，值是送出的網段；`attributes` 欄位的型別是 `jsonb`，內容和送出的相同；`created_by` 是登入的使用者。
- [ ] AC-0001-03 `cidr` 是 `192.0.2.5/24`、`192.0.2.0/33` 或 `not-a-network` 時，得到 422，`code` 是 `network-segment.cidr-invalid`，資料表沒有多出資料。
- [ ] AC-0001-04 已經有 `192.0.2.0/24` 時，再登記 `192.0.2.0/24`、`192.0.2.128/25` 或 `192.0.2.0/23`，都得到 409，`code` 是 `network-segment.overlap`，資料表沒有多出資料；登記 `198.51.100.0/24` 得到 201。
- [ ] AC-0001-05 `network_segment` 資料表有排除約束：已經有 `192.0.2.0/24` 時，繞過 API 直接對資料表新增 `192.0.2.128/25`，資料庫會拒絕（SQLSTATE `23P01`）。
- [ ] AC-0001-06 有 `workflow:read` 權限的使用者（不必是登記的人）用 `192.0.2.77` 查，得到 200，內容是 `192.0.2.0/24` 那個網段；用 `203.0.113.9` 查（沒有網段包含它），得到 404，`code` 是 `network-segment.not-found`；用 `192.0.2.300` 或 `192.0.2.0/24` 查，得到 422，`code` 是 `network-segment.address-invalid`。
- [ ] AC-0001-07 `name` 是空字串、只有空白，或超過 100 個字元時，得到 422，`code` 是 `network-segment.name-invalid`，資料表沒有多出資料。
- [ ] AC-0001-08 沒登入時，兩個操作都得到 401，`code` 是 `auth.unauthenticated`；登入但沒有對應的權限時，兩個操作都得到 403，`code` 是 `auth.forbidden`，網段沒有被登記。

要附的證據：`scripts/verify.sh` 的完整輸出；在 smc-docs 執行 `scripts/trace.sh FEAT-0001 <這個 repo 的名稱>` 的輸出，八條 AC 都要找得到測試。
