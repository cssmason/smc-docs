# 03: 網段和用位址查區域

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；刪除網段另外被平台的前置工作第 2 項（`If-Match`）擋住。

**What to build:** 平台管理者替區域登記網段，可以照網路團隊的清冊原樣登記：一大段給一個區域、裡面的一小段給另一個區域，位址重複的環境用位址空間分開。任何有權限的人輸入一個 IP，就知道它屬於哪個區域、哪個網段；屬於自己看不到的區域時，得到的答案和查不到一樣。其他模組可以用同一套規則替資產歸區。

## 不能動的

- 契約：只實作 `listZoneSegments`、`createZoneSegment`、`deleteZoneSegment`、`resolveAddress`、`listAddressSpaces`、`createAddressSpace`。
- 網段和位址的解析用 `core` 已經有的 `Cidr` 和 `IpAddress`，不另外寫。
- 範例和測試資料只用保留位址（`AGENTS.md` 底線 7），網段不能比 /24 寬。
- 不做 CSV 匯入、不做 IPAM 同步。

## Backend

- [ ] AC-0002-27 位址空間：`listAddressSpaces` 一開始就有一筆預設的（`isDefault` 是 `true`）；`createAddressSpace` 回 201；代碼重複回 409 `address-space.code-taken`。
- [ ] AC-0002-28 `createZoneSegment` 收 IPv4 和 IPv6 的網段，回 201 和 `ETag`；沒帶 `addressSpaceId` 時放進預設的位址空間；區域的 `segmentCount` 跟著變。
- [ ] AC-0002-29 新增網段的規則各回對應的 `code`，而且沒有留下資料：寫法不對或主機的位元不是零 422 `zone-segment.cidr-invalid`；同一個位址空間已經有這個網段 409 `zone-segment.cidr-taken`（另一個位址空間可以有同一個網段）；位址空間不存在 422 `zone-segment.address-space-not-found`；區域已經停用 409 `zone.retired`；區域不存在 404 `zone.not-found`。
- [ ] AC-0002-30 一個網段可以落在另一個區域的網段裡面：兩筆都收。
- [ ] AC-0002-31 `listZoneSegments`：區域在範圍內才回，可以分頁；範圍外的區域、只看得到名稱的上層都回 404 `zone.not-found`；另外有 `core:admin` 的人每個區域都看得到。
- [ ] AC-0002-32 `deleteZoneSegment` 回 204；沒帶 `If-Match` 回 428、版本不符回 412；網段不存在或不屬於路徑上的區域回 404 `zone-segment.not-found`。
- [ ] AC-0002-33 `resolveAddress` 回包住這個位址的網段裡最小的那一個和它的區域，IPv4 和 IPv6 都可以；沒帶位址空間時查預設的，同一個網段在兩個位址空間時各查各的。
- [ ] AC-0002-34 `resolveAddress` 的拒絕：沒有網段包住它，和它的區域在呼叫者的範圍外，回完全相同的 404 `address-lookup.not-found`；位址寫錯 422 `address-lookup.address-invalid`；位址空間不存在 422 `address-lookup.address-space-not-found`。
- [ ] AC-0002-35 六個操作各有 401 和 403。
- [ ] AC-0002-36 稽核：`core.zone-segment.created`、`core.zone-segment.deleted`、`core.address-space.created` 各交出一筆；用位址查區域不記。
- [ ] AC-0002-37 給其他模組的函數：別的模組的帳號可以執行，給位址空間和位址，回最小的那個網段的區域 ID，查不到回空；沒有設範圍也查得到。

## Frontend

- [ ] AC-0002-38 區域的面板列出它的網段（網段、位址空間、備註），可以新增；移除要先確認；AC-0002-29 的每個 `code` 顯示對應的訊息。
- [ ] AC-0002-39 「用位址查區域」：輸入位址，顯示區域和網段，可以點到那個區域；查不到和寫錯各有訊息。
- [ ] AC-0002-40 位址空間只有預設的一個時，畫面不顯示選擇位址空間的欄位；有兩個以上才顯示。

## 要附的證據

- `scripts/verify.sh` 和 `trace.sh FEAT-0002` 的輸出。
- AC-0002-38、AC-0002-39 的截圖（含查不到的畫面）。
