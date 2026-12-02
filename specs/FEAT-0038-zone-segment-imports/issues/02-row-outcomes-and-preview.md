# 02: 一列會做什麼，和預覽

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0002 的票 01、03（區域、位址空間、網段）；FEAT-0004 的票 01（登入的人是誰）。只動 smc-backend。

**What to build:** `core` 裡「給一份清單和現在的網段，回每一列的結果」的那一段計算（不碰資料庫），代表整份結果的摘要，和 `previewZoneSegmentImport`。套用（票 03）用同一段。

## 不能動的

- 預覽什麼都不寫：不寫表、不記稽核、不留讀取紀錄。
- 預覽和套用用同一段計算，不寫兩份。
- 網段的解析只用 `core` 的 `Cidr`；「同一個網段」比的是讀進來之後的值。
- 一列的結果和它在清單裡的順序無關。
- 回應只有列的位置、結果、原因和現在的區域；送來的網段和備註不放回去，也不進 log。

## Backend

- [ ] AC-0038-08 規格〈一列會做什麼〉那張表的十三種狀況各一個案例（模組的單元測試，不啟動 Spring）。同時符合兩種時取表上前面的那一種，三個案例：區域不存在而且網段寫錯；新的網段設到停用的區域而且和另一列重複（是 `duplicate`）；`remove` 寫了別的區域而且和另一列重複（是 `duplicate`）。
- [ ] AC-0038-09 規格〈例子〉的九列：`rowCount` 9、`addCount` 4、`moveCount` 1、`noteChangeCount` 1、`removeCount` 1、`unchangedCount` 2、`rejectedCount` 0。`rows` 是七筆，`index` 是 1、2、3、4、5、7、8；`index` 2 的是 `move`、`currentZone` 是新竹；`index` 3 的是 `change-note`、`currentZone` 是機房；`index` 4 的是 `remove`、`currentZone` 是對外服務區；四筆 `add` 沒有 `currentZone`。
- [ ] AC-0038-10 不能套用的七種原因，照〈例子〉最後那張表各放進一份清單：那一列是 `rejected`、帶對的 `reason`，`rejectedCount` 對；重複的兩列都是 `duplicate`；`zone-mismatch` 的帶 `currentZone`（新竹）；同一份裡其餘的列照樣有結果。回應都是 200。
- [ ] AC-0038-11 比的是值：`2001:DB8:10::/64` 設到機房是沒有變（S6）；它和 `2001:db8:10:0::/64` 在同一份裡，兩列都是 `duplicate`。主機的位元不是零的、不是網段的字串是 `cidr-invalid`；同一個字串，這裡和 `createZoneSegment` 的判斷一樣（各試五個字串）。
- [ ] AC-0038-12 備註的三種寫法：沒帶 `note` 的列，對一筆有備註的網段是沒有變；`note` 是空字串，對有備註的網段是 `change-note`、對沒有備註的是沒有變；`note` 和現在的一樣是沒有變。`remove` 的列帶著備註照樣是 `remove`。
- [ ] AC-0038-13 位址空間和大小：沒帶 `addressSpaceId` 就是預設的；同一個網段在 `lab` 和預設的是兩筆（例子的第 8 列是 `add`）。大的包小的各看各的：`198.51.100.0/25` 設到辦公室是 `add`。
- [ ] AC-0038-14 停用和內建只擋放進去：停用的區域上原有的網段照原樣寫一列是沒有變，換一個備註是 `change-note`，`remove` 是 `remove`，設到啟用中的區域是 `move`；把別的區域的網段設到停用的區域是 `zone-retired`。`remove` 寫「未分區」、而那個網段在新竹，是 `zone-mismatch`；`remove` 寫「未分區」、而沒有那個網段，是沒有變。
- [ ] AC-0038-15 預覽不改任何東西：做完之後網段、稽核紀錄、讀取紀錄的筆數都沒有變。資料沒變時，同一份清單的 `digest` 每次一樣（64 個十六進位的字）；清單裡的某個網段被改了備註、被換到別的區域之後，`digest` 不一樣；和清單無關的網段變了，`digest` 一樣；清單的兩列對調，`digest` 不一樣。
- [ ] AC-0038-16 資產清冊還沒有的時候，`affectedAddressCount` 是 0、`isAffectedAddressCountCapped` 是 false（有了之後在票 05）。`calculatedAt` 是算的時間。
- [ ] AC-0038-17 契約的上限在這個操作上有效：5,000 列收；5,001 列、0 列、`action` 寫別的字、列裡多一個欄位、`note` 超過 500 個字，都是 400（平台回）。
- [ ] AC-0038-18 權限：沒登入 401；只有 `core:read` 的人 403。有 `core:admin`、資料範圍是空的的人照樣拿到結果和 `currentZone` 的名稱。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0038 smc-backend` 的輸出。
- 一次量測，只附數字：兩萬筆網段、一份五千列的清單，預覽經過 JPA 多久（量測在 SQL 這一層是 23 毫秒）。
