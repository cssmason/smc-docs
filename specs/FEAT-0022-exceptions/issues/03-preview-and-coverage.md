# 03: 試算：蓋住什麼、要誰核准、到哪一天

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01、票 02；FEAT-0020 的票 03（違規）。只動 smc-backend。

**What to build:** `previewExceptionRequest`；「一筆發現符不符合一個範圍」和「關卡怎麼排」兩段計算；`connectivity.pub_violation` 和 `connectivity` 公開的服務型別（放在 `connectivity` 的資料夾）。

## 不能動的

- 試算不留任何資料。
- 一對區域看的是違規的位置，不是它違反的那一格訂在哪一層。
- 服務的整理和「落在裡面」只有 `connectivity` 的那一份；`exception` 不另外寫。
- 送出才檢查的那幾條，試算放在 `blockers`，不回 422。

## Backend

- [ ] AC-0022-23 發現的範圍：試算甲：`coveredCount` 1、`findings` 是 F1（標題、設備、嚴重度、`isOpen` 是 true）、`severity` 高、`isConditional` false、一關（`level` 1、沒有 `groupRef`、`reasons` 是 [`policy`]、`state` 是 `waiting`）、`limitDays` 180、`limitUntil` 2027-05-30、`effectiveUntil` 2027-03-01、`isCutToLimit` false、`blockers` 是空的。庚：蓋住 V1、V3，`zoneId` 是內網。（MVP-6 的出場條件 ②）
- [ ] AC-0022-24 資產的範圍：丁（fw-01、GR-FW-001）蓋住 F3；資產列 sw-01 加 fw-01：蓋住的還是只有 F3。只列 sw-01：`coveredCount` 0、沒有 `severity`、`steps` 是空的、`blockers` 有 `/scope` 的 `exception-request.nothing-covered`。（MVP-6 的出場條件 ②）
- [ ] AC-0022-25 區域的範圍：乙（GR-ACL-001、辦公室）蓋住 F2；範圍換成台北：蓋不到。嚴重度重大；用辦公室那一列政策：三關（`sec-managers`、`ciso-office`，第三關 `ciso-office`、原因 [`conditional-scope`]）；`limitDays` 60、`limitUntil` 2027-01-30、`isCutToLimit` true、`effectiveUntil` 2027-01-30。帶 `isBeyondLimitRequested`：第三關的原因是 [`conditional-scope`、`beyond-limit`]、`isCutToLimit` false、`effectiveUntil` 2027-03-31。（MVP-6 的出場條件 ②）
- [ ] AC-0022-26 一對區域的範圍：規格〈例子〉一對區域那張表的八列，蓋住的各是表上寫的。丙歸在機房、兩關都沒有群組（第二關原因 [`conditional-scope`]）；己用對外服務區的政策：`sec-managers`，再一關 `ciso-office`，`limitDays` 90。一筆 `isAnyService` 的違規：沒寫服務的例外蓋得住，寫了服務的蓋不住。（MVP-6 的出場條件 ②）
- [ ] AC-0022-27 整條控制項：戊蓋住 F1；多一筆 F4 之後蓋住 F1、F4。沒有 `zoneId`，用預設的政策：兩關都沒有群組。（MVP-6 的出場條件 ②）
- [ ] AC-0022-28 只算還在的：F1 解決之後甲的試算 `coveredCount` 是 0。一張蓋住重大和高各一筆的申請，`severity` 是重大，`findings` 重大的在前。蓋住 60 筆時 `findings` 只有 50 筆、`coveredCount` 是 60。沒有 `scoring` 算的嚴重度時用來源給的；兩個都沒有當成低。
- [ ] AC-0022-29 `blockers`：申請到的那一天是今天：`/requestedUntil` 的 `exception-request.until-in-past`；731 天後：`exception-request.until-too-far`。補償控制的類型沒有列補償控制、沒有剩餘風險：兩筆 `field-required`，`pointer` 各指到那一欄。等待維護沒有 `plannedFixDate`：`field-required`；比今天早：`date-invalid`。政策寫一定要補償控制時，風險接受沒有列：`field-required`；誤判不用。蓋住超過上限（把 `smc.exception.max-covered-findings` 調成 2 來測）：`exception-request.too-many-findings`。有 `blockers` 時試算照樣回 200。
- [ ] AC-0022-30 `connectivity` 公開的東西：`exception` 的帳號讀得到 `connectivity.pub_violation`（發現的識別碼、位置的兩端、`is_any_service`、超出的服務、狀態），只有 `app.zones` 裡的區域的，沒有設範圍時一筆都沒有；它讀不到 `connectivity.violation` 這張表。服務「落在裡面」：tcp/8440-8443 落在 [tcp/8000-8442、tcp/8443] 裡面；udp/53 不落在 tcp/53 裡面；ICMP 只落在 ICMP 裡面。
- [ ] AC-0022-31 誰能做、記什麼：`previewExceptionRequest` 沒登入 401、沒有 `exception:write` 403；內容不合規則回 422（和存草稿同一批檢查）。試算前後 `exception` 的表逐列一樣、沒有稽核紀錄；回的每一筆發現各有一筆讀取紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0022 smc-backend` 的輸出。
