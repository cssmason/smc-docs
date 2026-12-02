# 03: 弱點，和把結果登記成發現

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01、02；FEAT-0005 的票 02（發現的登記）。只動 smc-backend。

**What to build:** `vuln.weakness`、`vuln.finding_detail`、`vuln.finding_source_link`（這個來源對那一筆發現還報不報記在連結上）；寫入的一側把對得到資產的來源紀錄變成弱點和發現，透過 `vuln` 的那一組入口登記到 `core`；預覽算得出會新增幾筆。這一張只做「出現的」：沒出現的怎麼算在票 04。

## 不能動的

- 一筆發現是一個弱點、在一台資產、的一個位置。同一筆不會因為重掃或換一台掃描器變成兩筆。
- 寫進 `core` 的鍵是 `vuln` 編的一個固定的值，不含資產。
- 對不到資產的結果、資訊性的結果不建弱點、不登記成發現。
- 位置對不起來就是兩筆，不猜。
- 狀態只有 `vuln` 透過 `core` 的入口改得了；沒有任何讓人改發現的 HTTP 操作。

## Backend

- [ ] AC-0027-25 整個第一批：例子甲的第一批放行之後，發現是 F1 到 F6 六筆，資產、弱點、位置、嚴重度和規格的表一樣；每一筆在 `core.finding` 有一列：種類 `vulnerability`、依據是 `weakness` 和弱點的識別碼、區域是資產的區域、`reported_severity` 是掃描器給的、`severity` 是空的、`disposition` 是 `none`。
- [ ] AC-0027-26 一列三個編號：一列的 `cves` 有三個公開編號：一筆來源紀錄、三筆發現，位置一樣；`vuln.finding_source_link` 三列指到同一筆來源紀錄。
- [ ] AC-0027-27 沒有公開編號的檢查：第 3 列建出弱點 `scan-a:C-200`，種類 `scanner-check`、名稱是那一列的 `title`、分類是錯誤的設定。之後同一個來源把這個檢查的名稱改了：弱點的名稱跟著換，分類不變。
- [ ] AC-0027-28 有公開編號的列不另外建檢查：第一批之後弱點是四個（三個公開編號加 `scan-a:C-200`），沒有 `scan-a:C-100`。公開編號的弱點名稱先是編號本身。
- [ ] AC-0027-29 產品決定是不是同一個檢查：兩個來源都沒有寫產品，各送檢查 `C-200`：兩個弱點（`scan-a:C-200`、`scan-b:C-200`）。兩個來源登錄的產品都寫 `Example Scanner`（一個寫成全形）：同一個弱點，編號用整理過的產品名稱。
- [ ] AC-0027-30 一個弱點、兩筆發現（MVP-7 的出場條件 ① 的資料那一半）：CVE-2099-0001 只有一個弱點，F1 和 F5 的 `weakness.id` 是同一個。
- [ ] AC-0027-31 重掃是同一筆：甲的第一批原樣再傳一次（`scannedAt` 一樣）：`vuln.finding_detail` 和 `core.finding` 的列數、每一筆的識別碼、版本、`openedAt` 都沒變，沒有新的事件。
- [ ] AC-0027-32 兩台掃描器併成一筆：乙的第一批放行之後，F3 還是同一筆（識別碼不變），`sourceCount` 是 2，`sources` 有甲和乙各自的檢查編號和嚴重度；`reported_severity` 從中變成高，`core` 發一個 `finding-changed`。同一個來源的另一個檢查也報 CVE-2099-0004 在 `tcp/22`：`sources` 多一筆，`sourceCount` 不變（數的是來源，不是檢查）。
- [ ] AC-0027-33 位置不一樣是兩筆：乙報的 CVE-2099-0002 在 `tcp/443`，和 F2 的位置（元件 `libexample`）不一樣：多一筆 F7，重大；F2 不變。
- [ ] AC-0027-34 是不是登入掃到的：F1 到 F6 的 `isAuthenticated` 是 true，F7 是 false。F3 兩個來源一個是、一個不是：true。
- [ ] AC-0027-35 鍵不含資產：`core.finding` 的 `dedup_key` 裡沒有資產、弱點的識別碼；同一筆發現前後兩批登記用的是同一個鍵。同一台資產、同一個弱點、同一個位置同時由兩個交易登記（兩個來源的批次同時在處理）：只有一筆，沒有交易失敗到使用者看得到（唯一索引擋下的那一邊重讀之後照做）。
- [ ] AC-0027-36 預覽：甲的第一批的預覽：`newCount` 5（五筆來源紀錄）、`changedCount`、`unchangedCount`、`goneCount` 都是 0、`openedFindingCount` 6、`resolvedFindingCount` 0、`unmatchedHostCount` 1、`nonFindingCount` 1；前 50 筆對應的結果看得到檢查編號、公開編號和位置。乙的第一批：`newCount` 2、`openedFindingCount` 1。預覽之後取消：`vuln` 的每一張表和 `core.finding` 都沒有變。
- [ ] AC-0027-37 批次的稽核：批次做完時記一筆，身分是系統，內容是新增、重新打開、解決各幾筆發現、幾台主機對不到；沒有一筆發現一筆。log 裡沒有弱點的編號、主機名稱、位址。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0027 smc-backend` 的輸出。
