# 05: 確認：上層真的換了，和 `core` 自己跟上的事

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01、02；FEAT-0005 的票 01（事件）；FEAT-0003 的票 01、02（稽核、區域的歷程）；FEAT-0026 的票 03（重算標籤和關鍵度的背景工作）。只動 smc-backend。票 03、04 還沒做也可以做這一張：測試用假的實作。

**What to build:** `confirmZoneMove`，照規格〈確認〉的八步；事件 `smc.core.zone-moved`；`core.asset_recalc` 多一種要做的事（一個區域搬了），背景工作照它重算那裡的資產。

## 不能動的

- 確認的交易只寫 `core` 的東西：那個區域的上層、搬移、稽核、事件、一列 `core.asset_recalc`。不叫別的模組寫。
- 沒有任何一列資料的 `zone_id` 因為搬移而改。
- 先拿區域樹的鎖，再讀樹、再檢查。
- 摘要不符的時候什麼都不寫。
- 事件和上層的修改在同一個交易。
- 底下的區域不各發事件、不各記稽核。

## Backend

- [ ] AC-0037-49 確認，規格〈例子〉第 4 步的最後：乙帶 `If-Match`、現在的 `impactDigest` 和說明，200、`confirmed`、`decidedBy` 是乙、有 `decidedAt` 和 `decisionComment`。`getZone`（新竹）的 `parentId` 是機房、`version` 加一；新竹實驗室的上層還是新竹、`version` 沒有變。
- [ ] AC-0037-50 提出的人自己確認：403 `zone-move.own-proposal`。之後新竹的上層、搬移的狀態和 `version`、稽核紀錄的筆數、事件的筆數都和之前一樣。
- [ ] AC-0037-51 沒帶 `If-Match` 是 428；舊的版本 412；`impactDigest` 不是 64 個十六進位的字 400；沒帶說明 400。
- [ ] AC-0037-52 影響變了，〈例子〉第 4 步：乙讀了之後，機房多一筆指派；乙用原本的摘要確認是 409 `zone-move.impact-changed`，什麼都沒寫。重新讀到新的摘要再確認是 200。假的實作換了指紋也是 409。
- [ ] AC-0037-53 數量變了不擋：乙讀了之後新竹多一台資產，用原本的摘要確認是 200；搬移上存的 `impact.assetCount` 是 5。
- [ ] AC-0037-54 確認時再檢查：等的時候機房被停用，409 `zone.parent-retired`、搬移還是 `proposed`；新竹被停用，409 `zone.retired`；新竹實驗室底下加區域加到搬完會超過第 8 層，422 `zone.too-deep`。擋住的事解決之後確認得過。
- [ ] AC-0037-55 確認過的搬移：`getZoneMove` 的 `impact` 是確認那一刻的（之後機房再多一筆指派也不變）、`previousParent` 是辦公室、`newParent` 是機房、`blockedBy` 是空的。再確認一次是 409 `zone-move.not-proposed`。
- [ ] AC-0037-56 稽核兩筆，「誰」都是乙：種類 `zone-move`（狀態、說明、摘要）；種類 `zone`、對象是新竹（`parentId` 的改前和改後、搬移的識別碼、跟著走的區域數、每一行的模組、代碼和筆數、會看不到和會新看得到的各幾個）。`listZoneHistory`（新竹）看得到後一筆；新竹實驗室的歷程沒有多。（MVP-1 的出場條件 ②）
- [ ] AC-0037-57 事件：一個 `smc.core.zone-moved`，實體是新竹，內容有 `parentId`（機房）、`previousParentId`（辦公室）、`zoneMoveId`。搬到最上層的那一次沒有 `parentId`。沒有替新竹實驗室另外發。確認被擋下時沒有事件。
- [ ] AC-0037-58 資料範圍，〈例子〉第 5 步：確認之後的下一個請求，小陳的 `listZones` 和 `listAssets` 沒有新竹和實驗室的東西、`getAsset`（sw-03）是 404；小林都看得到；小王、小張、小李看到的和之前一樣。
- [ ] AC-0037-59 標籤和關鍵度：確認的交易寫了一列 `core.asset_recalc`。背景做完之後，那裡的四台都沒有「辦公」的標籤（各一個 `asset-tags-changed`），lab-srv-01 的關鍵度是關鍵（一個 `asset-criticality-changed`），lab-fw-01 還是高。台北的資產沒有被碰（`updated_at` 沒有變）。沒有任何規則提到區域時，背景做完沒有一列被改、沒有事件。
- [ ] AC-0037-60 沒有東西換區域：確認前後，那裡每一台資產、每一筆發現的 `zone_id` 一樣。
- [ ] AC-0037-61 同時和搬回去：兩個人同時確認同一件，一個 200、另一個 409 或 412，上層只換一次、事件只有一個。確認之後再提出把新竹搬回辦公室、由另一個人確認：`listZones` 的樹和最初一樣，兩次搬移都在清單上。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0037 smc-backend` 的輸出。
- 要附的數字，不當門檻：確認一次搬移（一百一十一個區域、兩個假的實作）從請求到回應多久，其中拿鎖到交易結束多久。量測在 SQL 這一層改上層是 2 到 4 毫秒。
