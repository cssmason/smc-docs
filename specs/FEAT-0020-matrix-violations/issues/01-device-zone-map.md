# 01: 設備的區域對照

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0018 的票 01（矩陣和端點的寫法）、FEAT-0019 的票 04（`pub_device_rule_set`）。只動 smc-backend。

**What to build:** `getDeviceZoneMap`、`replaceDeviceZoneMap`，`connectivity.device_zone_map` 和它的 migration。

## 不能動的

- 對照表不帶自己的區域；兩個操作先確認那台資產在呼叫者的資料範圍內（讀 `core.pub_asset`）。
- 端點的寫法和檢查用 FEAT-0018 的那一套，不另外寫。
- 名稱照 DC-40 正規化之後比。

## Backend

- [ ] AC-0020-01 還沒有人對過：`fw-edge-01` 匯入規格〈例子〉的規則之後，`getDeviceZoneMap` 回 `revision` 0、`entries` 是空的、有 ETag；`deviceZones` 是 `dmz`（1、3）、`trust`（4、3）、`untrust`（3、2），`isMapped` 都是 false，`unmappedDeviceZoneCount` 是 3。
- [ ] AC-0020-02 換整張：帶 `If-Match` 是版本 0，送〈例子〉的三筆（`untrust` 是外面、`dmz` 是對外服務區、`trust` 是內網）。回 `revision` 1；再讀一次三個名稱的 `isMapped` 都是 true、`unmappedDeviceZoneCount` 是 0，端點帶區域的代碼和名稱。
- [ ] AC-0020-03 版本：沒帶 `If-Match` 回 428；帶舊的版本回 412，內容沒有變。
- [ ] AC-0020-04 內容不合，一次全部回：同一個名稱兩筆（`Trust` 和 `trust`；`device-zone-map.zone-repeated`）、一筆裡同一個端點兩次（`device-zone-map.endpoint-repeated`）、`kind` 是 `zone` 卻沒有 `zoneId`（`zone-matrix.endpoint-invalid`）、不存在的區域（`zone-matrix.zone-not-found`）、停用的區域（`zone-matrix.zone-retired`）。回 422 `device-zone-map.content-invalid`，`errors` 有五筆，各指到 `/entries/N/...` 對的位置、帶規格那張表的代碼；什麼都沒存。
- [ ] AC-0020-05 上限：501 筆、一筆 21 個端點、名稱 201 個字，都是 400。500 筆存得進去、讀得回來。
- [ ] AC-0020-06 誰能做：資產不存在或在呼叫者的資料範圍外，兩個操作都回 404 `device-zone-map.asset-not-found`；沒登入 401；沒有 `connectivity:read` 讀是 403；有 `connectivity:read`、沒有 `connectivity:write` 換是 403。端點的區域在呼叫者的範圍外也對得上去。
- [ ] AC-0020-07 換了之後：這台設備被排進去重新比（票 05）；稽核紀錄一筆，種類 `device-zone-map`，有改前和改後、帶設備的區域；讀 `getDeviceZoneMap` 留一筆讀取紀錄。
- [ ] AC-0020-08 跟著資產：這台資產併入另一台、那一台還沒有對照表：對照表搬過去；那一台已經有：留那一台自己的。資產退場，對照表還在。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0020 smc-backend` 的輸出。
