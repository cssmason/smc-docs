# 02: 一條規則落在哪些區域

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01；FEAT-0002 的票 03（網段）。只動 smc-backend。

**What to build:** `core.pub_zone_segment`（`core` 的 migration）；算落點的那一段：一個區域自己的位址、規則的一邊怎麼變成落點、原因和註記。它是純的計算，放在模組裡、另外有單元測試；這一張的 AC 用 `listRuleComparisons` 的 `sourceSpan`、`destinationSpan` 看（那個操作在票 06，可以一起做）。

## 不能動的

- 位址和網段用 `core` 的 `Cidr`、`IpAddress`；包不包住交給它們，不自己算位元。
- 單元測試的資料就是規格〈例子〉的表，一列一個案例。
- 註記不影響結果。

## Backend

- [ ] AC-0020-09 讀得到網段：`connectivity` 的帳號讀 `core.pub_zone_segment` 讀得到每一個位址空間的每一個網段，不看交易的範圍；`vuln` 的帳號是 permission denied。
- [ ] AC-0020-10 一個區域自己的位址：用〈例子〉的網段，`198.51.100.0/25` 碰到台北和新竹、不碰辦公室；`198.51.100.0/24` 碰到內網、台北、新竹、機房；`198.51.100.192/26` 只碰內網；`192.0.2.0/24` 不碰任何區域、是外面。
- [ ] AC-0020-11 例子的落點：〈例子〉的十二條規則，`listRuleComparisons` 回的 `sourceSpan`、`destinationSpan` 和那張表的「來源落在」「目的落在」一樣；關著的和拒絕的兩條沒有落點。
- [ ] AC-0020-12 任意位址、有範圍：`r-101` 的來源是外面；`w-1` 的來源和目的都是內網、`isWhole` 是 true。
- [ ] AC-0020-13 任意位址、不限範圍：這台設備沒有對照表時，`r-101` 的原因有 `source-reach-unknown`、`r-103` 有 `destination-reach-unknown`。有對照表但 `guest` 沒對到時，`w-4` 的原因有 `source-reach-unknown`、註記有 `device-zone-unmapped`。
- [ ] AC-0020-14 設備的區域沒對照、位址寫明：沒有對照表時 `r-102`、`r-104` 的落點和有對照表時一樣，註記有 `device-zone-unmapped`，結果仍然是 `within`。
- [ ] AC-0020-15 沒寫設備的區域：`r-105` 在有對照表的設備上，落點是新竹和機房（範圍是設備接著的區域）；把對照表改成只有 `dmz` 是對外服務區，`r-105` 兩邊的原因是 `source-outside-device-zone`、`destination-outside-device-zone`。
- [ ] AC-0020-16 不屬於任何網段的位址：`w-5`（寫 trust）的來源落在內網、`isWhole` 是 false、註記有 `address-unregistered`；`r-109`（寫 untrust，對到外面）的來源落在外面、沒有註記；設備沒有對照表時 `w-5` 的來源落在外面。
- [ ] AC-0020-17 位址和設備的區域對不起來：規則寫 trust、來源位址是 `203.0.113.10`：原因 `source-outside-device-zone`，那一邊沒有落點，結果是 `undetermined`。
- [ ] AC-0020-18 網域名稱和讀不出來的：`r-106` 是 `destination-fqdn`、`r-112` 是 `source-address-unreadable`，那一邊沒有落點。`r-108` 的來源一個讀不出來、一個讀得出來：落點是外面，原因有 `source-address-unreadable`。
- [ ] AC-0020-19 一段位址和 IPv6：`203.0.113.10-203.0.113.11` 落在對外服務區；`198.51.100.60-198.51.100.70` 落在台北和新竹；把 `2001:db8:1::/48` 登記在機房之後，位址是 `2001:db8:1::10` 的規則落在機房。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0020 smc-backend` 的輸出。
