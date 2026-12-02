# 03: 整份套用

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 02；FEAT-0003 的票 01（寫稽核紀錄）；FEAT-0003 的票 02（區域的歷程）只擋 AC-0038-26。區域樹的鎖是 FEAT-0037 的票 01 建的：那一張還沒做時由這一張建，寫法照那一份規格。只動 smc-backend。

**What to build:** `applyZoneSegmentImport`：一個交易裡照票 02 的計算把整份清單做完，每一筆變動記稽核。另外讓 FEAT-0002 的 `createZoneSegment`、`deleteZoneSegment` 在交易一開始拿區域樹的鎖。

## 不能動的

- 一個請求一個交易：全部生效，或都不生效。
- 結果由後端重算；用戶端送來的只有列和摘要，不相信別的。
- 被擋下的套用不留下任何資料，也不記稽核（AUTHZ-52）。
- 稽核紀錄在交易的最後寫；「誰」取自 `app.actor`。
- 網段和備註不進 log。
- `createZoneSegment`、`deleteZoneSegment` 的契約和回應不變。

## Backend

- [ ] AC-0038-19 規格〈例子〉：帶著預覽的 `digest` 套用，200，`addCount` 4、`moveCount` 1、`noteChangeCount` 1、`removeCount` 1、`unchangedCount` 2，有 `importId`。之後：S3 還是同一個識別碼、區域是機房、`version` 加一；S4 的備註是「機櫃 A、B」；S5 不存在；多了四筆；S1、S2、S6 的 `version` 沒有變。`listZones` 的 `segmentCount`：辦公室 1、台北 1、新竹 3、機房 4、對外服務區 0。
- [ ] AC-0038-20 再做一次是安全的：同一份清單再預覽，九列都是沒有變；帶舊的 `digest` 再套用是 409 `zone-segment-import.preview-changed`；帶新的 `digest` 套用是 200、沒有 `importId`，網段和稽核紀錄的筆數都沒有變。
- [ ] AC-0038-21 整份或都不：九列再加一列不能套用的，帶那一份預覽的 `digest`，422 `zone-segment-import.rows-rejected`；六筆網段、它們的 `version` 和稽核紀錄的筆數都沒有變。
- [ ] AC-0038-22 看到的就是做的，各回 409 `zone-segment-import.preview-changed`、什麼都沒變：預覽之後有人手動新增了清單裡要新增的那個網段；有人手動移除了 S4；送來的是另一份清單的 `digest`。預覽之後有人動了和清單無關的網段：照樣 200。
- [ ] AC-0038-23 預覽之後，清單裡要新增網段的那個區域被停用：422（那一列現在不能套用）；恢復之後帶原來的 `digest` 套用是 200。另一個案例：換區域的那一列沒帶 `note`，套用之後那個網段的備註還在；帶空字串，備註沒有了。
- [ ] AC-0038-24 鎖：另一條連線拿著區域樹的鎖時，`applyZoneSegmentImport`、`createZoneSegment`、`deleteZoneSegment` 都等它，放掉之後才回來。兩個請求同時套用同一份：一個 200、一個 409，網段只變一次、稽核紀錄只有一組。
- [ ] AC-0038-25 稽核：例子套用之後多九筆，都是 `applyZoneSegmentImport`、同一個人、帶同一個 `importId`。種類 `zone-segment` 的八筆：新增四筆（網段、位址空間、備註）、改備註一筆（改前和改後）、移除一筆（被移除的那一筆）、換區域兩筆（一筆帶新竹、寫去了機房；一筆帶機房、寫從新竹來）。種類 `zone-segment-import` 的一筆：對象是 `importId`、有五個數字、不帶區域。
- [ ] AC-0038-26 區域的歷程（`listZoneHistory`）：新竹四筆（三筆新增、一筆搬走）、機房三筆（搬來、改備註、新增）、對外服務區一筆（移除）。
- [ ] AC-0038-27 權限和格式：沒登入 401；只有 `core:read` 的人 403、什麼都沒變。`previewDigest` 不是 64 個十六進位的字、沒帶 `previewDigest`，是 400（平台回）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0038 smc-backend` 的輸出。
- 一次量測，只附數字：兩萬筆網段、五千列裡三千筆有變，套用經過 JPA 多久、其中稽核紀錄占多少（量測在 SQL 這一層是 0.46 秒，稽核占八成）。
