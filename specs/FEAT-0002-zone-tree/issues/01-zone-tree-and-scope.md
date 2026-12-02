# 01: 建立區域，依資料範圍看區域樹

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 平台的前置工作第 1 項（把登入的人和他的資料範圍帶進每個請求），見 `spec.md`〈平台要先做的事〉。沒有別的票擋住。

**What to build:** 平台管理者在「設定 › 區域」新增區域，區域排成一棵樹。其他人打開同一頁，只看得到指派給自己的區域、它們底下的區域，以及上層的名稱；沒有被指派任何區域的人看到的是說明，不是整棵樹。這張票同時做出「每個請求重算資料範圍」，後面每張票都靠它。

資料範圍的指派 API 在票 04。這張票的測試直接在資料表放指派（照 smc-backend `AGENTS.md` 寫輔助類別）。

## 不能動的

- 契約 `contracts/openapi/console-api.yaml`：這張票只實作 `listZones`、`getZone`、`createZone`，不改契約。契約寫得不對就停下來回 smc-docs。
- 平台層（`libs/`、`test-support/`、各單位測試裡的平台檢查）。需要改就停下來說明。
- `core.zone` 和 `core.zone_segment` 不加 row policy（`spec.md`〈誰看得到區域樹〉）。
- 區域樹的資料不寫入瀏覽器的儲存。

## Backend

- [ ] AC-0002-01 `createZone` 可以建立最上層的區域和某個區域底下的區域：回 201、`ETag` 和建立好的區域；之後 `getZone` 讀得到同樣的內容。
- [ ] AC-0002-02 建立時的規則各回對應的 `code`，而且沒有留下資料：代碼重複 409 `zone.code-taken`；上層不存在 422 `zone.parent-not-found`；對外或內網和上層不同 422 `zone.exposure-differs-from-parent`；會超過 8 層 422 `zone.too-deep`；不是雲端卻帶了 `cloudProvider` 422 `zone.cloud-provider-not-allowed`。
- [ ] AC-0002-03 `listZones` 依資料範圍：範圍內的區域帶全部欄位、`isInScope` 是 `true`；它們的上層如果不在範圍內，只帶 `id`、`name`、`parentId`、`isInScope: false`；其他區域不出現，`totalSize` 只算回傳的這些。（MVP-1 的出場條件 ①）
- [ ] AC-0002-04 指派在一個區域，它底下每一層的區域都在範圍內。
- [ ] AC-0002-05 沒有任何指派的人，`listZones` 回空的清單，`totalSize` 是 0。（MVP-1 的出場條件 ③）
- [ ] AC-0002-06 另外有 `core:admin` 的人，`listZones` 和 `getZone` 看得到全部區域的全部欄位；`isInScope` 照他自己的指派。
- [ ] AC-0002-07 `getZone`：範圍內回全部欄位和 `ETag`；只看得到名稱的上層回那四個欄位；範圍外的區域和不存在的 ID 回同樣的 404 `zone.not-found`。（MVP-1 的出場條件 ①）
- [ ] AC-0002-08 `listZones` 的 `status`、`environment`（可以帶好幾個）篩選和分頁：照 `nextPageToken` 走到底，每個區域剛好出現一次。
- [ ] AC-0002-09 資料範圍每個請求重算：拿掉一筆指派之後，同一個人的下一個請求就看不到那些區域。
- [ ] AC-0002-10 `createZone`、`listZones`、`getZone` 各有沒登入的 401 和沒有權限的 403。
- [ ] AC-0002-11 `createZone` 成功時交出一筆稽核內容（操作是 `createZone`、誰、對象、建立的值）；被拒絕時不交出。（MVP-1 的出場條件 ②）
- [ ] AC-0002-12 `core.pub_zone`：別的模組的帳號讀得到全部區域，沒有設範圍也一樣；它讀不到 `core.zone` 這張表。

## Frontend

- [ ] AC-0002-13 「設定 › 區域」把區域排成樹，顯示名稱、代碼、對外或內網、環境、網段數、狀態；只看得到名稱的上層顯示成不可點的灰色列。區域超過一頁時全部取回來才排。
- [ ] AC-0002-14 可以依狀態和環境篩選。
- [ ] AC-0002-15 新增區域的表單可以選上層；成功後新的區域出現在樹上；AC-0002-02 的每個 `code` 都顯示對應的中文訊息。
- [ ] AC-0002-16 載入中、還沒有任何區域、沒有資料範圍、後端出錯、沒有權限（403）各有畫面。

## 要附的證據

- `scripts/verify.sh` 的完整輸出（兩個 repo 各一份）和 `trace.sh FEAT-0002` 的輸出。
- AC-0002-13、AC-0002-15、AC-0002-16 的截圖。
- 一次量測：2,000 個區域、其中 20 個在範圍內時，`listZones` 第一頁的回應時間（`spec.md`〈Testing Decisions〉最後一點）。只附數字，不當成通過的條件。
