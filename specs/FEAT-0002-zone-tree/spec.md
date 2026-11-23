# FEAT-0002 網路區域樹與資料範圍

> **草稿，還不能實作（2026-11-23）。** 這份規格從元件頁 `domains/core/zones.md` 寫出來。元件頁有十題擋住規格、還沒有人決定；照流程應該題目定了才寫規格。這裡先照每一題的建議寫，讓人有具體的東西可以看和改。下面〈先假設的答案〉列出每一題假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前元件頁的狀態不動，票的狀態是 `draft`，不要 `/implement`。

這份規格實現元件頁的 ZONE-C01、ZONE-C02、ZONE-C04、ZONE-C07、ZONE-C08、ZONE-C09、ZONE-C10。ZONE-C03（搬移）和 ZONE-C05（CSV 匯入）留給下一份規格，理由在〈Out of Scope〉。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| ZONE-Q01 第一層分什麼 | 選項 1：第一層分對外和內網；環境（地端、雲端、OT）是區域的屬性，哪一朵雲另外用文字記 | 「下層的對外或內網跟著上層」這條規則（AC-0002-02）拿掉；其餘不變 |
| ZONE-Q02 資料範圍含不含下層 | 選項 1：含 | 範圍的展開拿掉（AC-0002-04），指派的說明文字 |
| ZONE-Q03 交易裡放 ID 還是代碼 | 選項 1：放展開後的區域 ID | 〈資料範圍怎麼算〉那一段；選 1 要改 `docs/data-design.md` 的 DC-12（這個 PR 還沒改） |
| ZONE-Q04 範圍的過濾做在哪裡 | 選項 2：受區域管轄的資料表加 row policy，條件「只算一次」（量測見 `docs/measurements/2026-11-23-postgres18/README.md`）。區域和網段這兩張表自己不加，理由在〈誰看得到區域樹〉 | 〈給其他模組的規矩〉那一段；DC-19、DC-34 |
| ZONE-Q05 網段可不可以一個包住另一個 | 選項 2：可以，位址屬於包住它的網段裡最小的那一個 | 選 1 時加排除約束和錯誤碼 `zone-segment.cidr-overlaps`，AC-0002-30 改成「重疊被拒絕」 |
| ZONE-Q06 同一個私有網段出現在不同的環境 | 選項 1：有位址空間，內建一個預設的 | 選 2 時拿掉建立位址空間的操作，表留著只有一列 |
| ZONE-Q07 角色和範圍從哪裡來（擋開發） | 指派的對象先用登入名稱，只有 `user` 一種 | 見〈身分和權限從哪裡來〉的 `SPEC-GAP` |
| ZONE-Q09 區域可不可以搬 | 這份規格不做搬移 | 下一份規格 |
| ZONE-Q13 區域樹誰看得到 | 選項 1：自己範圍內的區域，加上它們上層的名稱 | 選 2 時 `listZones` 和 `getZone` 不過濾，AC-0002-03、AC-0002-07 改寫 |
| ZONE-Q14 能不能改自己的資料範圍 | 選項 1：不能 | 選 2 時拿掉 `zone-scope-grant.own-scope`（AC-0002-42） |
| ZONE-Q15 規模 | 區域 1,000 個以內、最多 8 層、網段 20,000 筆以內 | 測試資料的大小；超過很多時「每個請求重算範圍」要重新看 |

契約慣例沒寫到、草稿先這樣寫的兩件事，定案前要補進 `contracts/conventions.md` 和 `security/authorization.md`：

- **輸入是敏感資料的查詢用 POST。** 用位址查區域（`resolveAddress`）不改變任何狀態，但位址不能放在路徑和 query（API-71），所以用 `POST /api/v1/address-lookups`，位址放 body。
- **同一個操作，多一個權限的人看得比較多。** `listZones`、`getZone`、`listZoneSegments` 的權限是 `core:read`；呼叫的人如果另外有 `core:admin`，看得到全部區域。每個操作仍然只對到一個權限（AUTHZ-03），多看到的部分是這份規格寫的資料範圍規則（AUTHZ-14）。

## Problem Statement

資安人員各自負責公司網路的一部分：有人管對外的服務，有人管辦公區，有人管雲端，有人管廠區的 OT。現在的 SMC 不知道一台資產、一條規則、一筆發現屬於網路的哪一塊，所以三件事都做不到：清單沒辦法依「哪一區」篩選；沒辦法讓一個人只看到他負責的那幾區；規則沒辦法說「這一條套用在對外的區域」。

平台管理者也沒有地方把公司的網路怎麼分區、哪個網段屬於哪一區、誰負責哪幾區寫下來。這些現在散在網路團隊的清冊和每個人的腦子裡。

沒有這一塊，後面的資產清冊、規則、發現、例外都沒有共同的篩選維度，也沒有辦法限制誰看得到什麼。

## Solution

平台管理者在 Console 的設定裡維護一棵**區域樹**：最上面分對外和內網，底下一層一層分下去；每個區域有代碼、名稱、環境。每個區域底下登記它的**網段**。任何人可以用一個 IP 查出它屬於哪個區域。

平台管理者把區域**指派**給人：指派一個區域，那個人就看得到它和它底下的所有區域。這組區域是他的**資料範圍**。

從這之後，每一個請求都帶著呼叫者的資料範圍。範圍外的資料對他來說不存在：清單裡沒有、總筆數不算、直接開網址是「找不到」。資安人員另外可以在頂部列把畫面縮小到某個環境或某幾個區域（**環境範圍**），只能在自己的資料範圍裡縮小。

這份規格做出區域樹、網段、指派，並讓區域樹自己的畫面照這套規則運作。之後每個元件的資料表掛上 `zone_id`，就自動受同一套規則管。

## User Stories

括號裡是元件頁上的編號。

**看區域樹**

1. 身為資安人員，我想要看到我負責的區域排成一棵樹，這樣我知道自己的範圍長什麼樣子。（ZONE-C01）
2. 身為資安人員，我想要看到每個區域的代碼、名稱、對外或內網、環境和有幾個網段，這樣我不用另外去問網路團隊。（ZONE-C01）
3. 身為資安人員，我想要看到我負責的區域上面那幾層的名稱，這樣我知道它在整個網路裡的位置。（ZONE-C01）
4. 身為資安人員，我不想看到別人負責的區域叫什麼名字，因為區域的名稱會透露網路怎麼分。（ZONE-C09）
5. 身為平台管理者，我想要看到整棵樹，這樣我才能管理它。（ZONE-C01）
6. 身為資安人員，我想要把樹篩成只看某個環境或只看啟用中的區域，這樣區域多的時候找得到。（ZONE-C01）

**維護區域**

7. 身為平台管理者，我想要在最上層或某個區域底下新增區域，這樣網路多了一塊時可以馬上登記。（ZONE-C02）
8. 身為平台管理者，我想要替區域取一個之後不會變的代碼，這樣紀錄和報表裡的區域不會因為改名而對不起來。（ZONE-C02）
9. 身為平台管理者，我想要在新增時被擋下重複的代碼，這樣不會有兩個分不清楚的區域。（ZONE-C02）
10. 身為平台管理者，我想要改區域的名稱和環境，這樣組織調整時不用重建。（ZONE-C02）
11. 身為平台管理者，我想要在兩個人同時改同一個區域時被提醒，這樣後存的人不會不知不覺蓋掉先存的。（ZONE-C02）
12. 身為平台管理者，我想要把不再使用的區域停用而不是刪掉，這樣掛在它上面的資料和紀錄都還在。（ZONE-C02）
13. 身為平台管理者，我想要停用時被擋下「底下還有啟用中的區域」的情況，這樣不會留下掛在停用區域底下的啟用區域。（ZONE-C02）
14. 身為平台管理者，我想要把停用的區域恢復，這樣停錯了可以救回來。（ZONE-C02）
15. 身為稽核人員，我想要每一次新增、修改、停用和恢復都留下誰、什麼時候、改前和改後，這樣區域樹怎麼變的查得出來。（ZONE-C02）

**網段**

16. 身為平台管理者，我想要替區域登記網段（IPv4 和 IPv6），這樣 SMC 知道一個位址屬於哪一區。（ZONE-C04）
17. 身為平台管理者，我想要登記時被擋下寫錯的網段，這樣清冊裡不會有不是網段的東西。（ZONE-C04）
18. 身為平台管理者，我想要把一大段登記給一個區域、裡面的一小段登記給另一個區域，這樣可以照網路團隊的清冊原樣登記。（ZONE-C04）
19. 身為平台管理者，我想要把同一個私有網段分別登記在地端和某個雲端的虛擬網路，這樣位址重複的環境不會混在一起。（ZONE-C04）
20. 身為平台管理者，我想要移除登記錯的網段。（ZONE-C04）
21. 身為資安人員，我想要輸入一個 IP 就知道它屬於哪個區域、是哪個網段，這樣看到一個陌生的位址時知道該找誰。（ZONE-C04）
22. 身為資安人員，我查到的位址如果屬於我看不到的區域，我想要得到和「查不到」一樣的答案，這樣別人的網路怎麼分不會從這裡漏出去。（ZONE-C09）

**資料範圍**

23. 身為平台管理者，我想要把一個區域指派給一個人，他就看得到這個區域和它底下的全部，這樣新增子區域時不用回頭補。（ZONE-C07）
24. 身為平台管理者，我想要查一個人被指派了哪些區域，這樣人員異動時知道要收回什麼。（ZONE-C07）
25. 身為平台管理者，我想要查一個區域有誰看得到（包含從上層指派下來的），這樣知道敏感的區域有哪些人碰得到。（ZONE-C07）
26. 身為平台管理者，我想要收回指派，而且對方的下一個操作就生效，這樣人調走之後不會還看得到。（ZONE-C07）
27. 身為資安主管，我想要平台管理者不能替自己指派或收回區域，這樣擴大自己的範圍一定要經過第二個人。（ZONE-C07）
28. 身為稽核人員，我想要每一次指派和收回都記下是誰給了誰哪個區域，這樣範圍怎麼來的查得出來。（ZONE-C07）
29. 身為還沒有被指派任何區域的人，我想要看到「你還沒有資料範圍，請找平台管理者」，而不是一片空白或錯誤。（ZONE-C09）

**範圍生效和環境範圍**

30. 身為資安人員，我想要清單和總筆數都只算我範圍內的，這樣我看到的數字就是我要負責的數字。（ZONE-C08、ZONE-C09）
31. 身為資安人員，我直接打開一個範圍外的網址時想要看到「找不到」，和打開不存在的網址一樣。（ZONE-C09）
32. 身為資安人員，我想要在頂部列把畫面切到某個環境或某幾個區域，這樣今天只處理雲端時不用每一頁都重新篩。（ZONE-C10）
33. 身為資安人員，我想要切換之後換頁、重新整理都還在，並且可以把網址傳給同事，這樣不用每次重選。（ZONE-C10）
34. 身為資安人員，我想要頂部列只列得出我看得到的環境和區域，這樣不會選到一個選了也沒有資料的範圍。（ZONE-C10）
35. 身為前端的開發者，我想要一個共用的區域篩選元件，這樣之後每一張受區域管轄的清單都用同一個，不用各寫各的。（ZONE-C08）

## Implementation Decisions

### 模組和契約

- 模組是 `core`，契約的 tag 是 `core`，在 `contracts/openapi/console-api.yaml`。這是第一份正式的契約。Portal 不用區域（ZONE-Q10），`portal-api.yaml` 不動。
- 新增兩個權限，這個 PR 加進 `security/authorization.md` 的權限清單：`core:read`（看區域、網段、位址空間，用位址查區域）、`core:admin`（改區域樹、網段、位址空間、資料範圍的指派）。

### 操作

| 操作 | 方法和路徑 | 權限 | 看得到哪些 | 稽核 |
|---|---|---|---|---|
| `listZones` | `GET /api/v1/zones` | `core:read` | 見〈誰看得到區域樹〉 | 不記（見〈稽核〉） |
| `getZone` | `GET /api/v1/zones/{zoneId}` | `core:read` | 同上；範圍外回 404 `zone.not-found` | 不記 |
| `createZone` | `POST /api/v1/zones` | `core:admin` | 全部 | `core.zone.created` |
| `updateZone` | `PATCH /api/v1/zones/{zoneId}` | `core:admin` | 全部 | `core.zone.updated`，改前和改後 |
| `retireZone` | `POST /api/v1/zones/{zoneId}/retirement` | `core:admin` | 全部 | `core.zone.retired` |
| `reactivateZone` | `POST /api/v1/zones/{zoneId}/reactivation` | `core:admin` | 全部 | `core.zone.reactivated` |
| `listZoneSegments` | `GET /api/v1/zones/{zoneId}/segments` | `core:read` | 區域要在範圍內；只看得到名稱的上層也回 404 | 不記 |
| `createZoneSegment` | `POST /api/v1/zones/{zoneId}/segments` | `core:admin` | 全部 | `core.zone-segment.created` |
| `deleteZoneSegment` | `DELETE /api/v1/zones/{zoneId}/segments/{segmentId}` | `core:admin` | 全部 | `core.zone-segment.deleted` |
| `resolveAddress` | `POST /api/v1/address-lookups` | `core:read` | 查到的區域要在範圍內，不在就回和查不到一樣的 404 `address-lookup.not-found` | 不記 |
| `listAddressSpaces` | `GET /api/v1/address-spaces` | `core:read` | 全部（位址空間不受區域管轄，AUTHZ-14） | 不記 |
| `createAddressSpace` | `POST /api/v1/address-spaces` | `core:admin` | 全部 | `core.address-space.created` |
| `listZoneScopeGrants` | `GET /api/v1/zone-scope-grants` | `core:admin` | 全部（指派不受區域管轄） | 記讀取（見〈稽核〉） |
| `createZoneScopeGrant` | `POST /api/v1/zone-scope-grants` | `core:admin` | 全部 | `core.zone-scope-grant.created`：誰給了誰哪個區域 |
| `deleteZoneScopeGrant` | `DELETE /api/v1/zone-scope-grants/{grantId}` | `core:admin` | 全部 | `core.zone-scope-grant.deleted` |

清單都照 API-30 到 API-35 分頁；預設依建立時間由新到舊。區域樹的畫面一次一頁（200 筆）把全部取回來，在畫面上排成樹。

### 資料

四張表，都在 `core` schema，欄位照元件頁〈資料模型〉和 `docs/data-design.md` 的慣例（主鍵、`created_at`、`updated_at`、`version` 不重複列）。

- **`core.zone`**：`code`（全表唯一，建立後不改）、`name`、`parent_id`（同一張表的外鍵，最上層是空的）、`exposure`（`internet-facing`、`intranet`）、`environment`（`on-premises`、`cloud`、`ot`）、`cloud_provider`（文字，只有雲端的區域有）、`status`（`active`、`retired`）。
  - 下層的 `exposure` 和上層一樣（ZONE-Q01）。
  - 最多 8 層。上層不能繞回自己；這份規格沒有搬移，建立時只會往下長，所以不會發生，但要有資料庫的檢查擋住直接改資料的情況。
  - 不做刪除。停用的區域留著（DC-33）。
- **`core.address_space`**：`code`（唯一）、`name`、`is_default`。migration 建一筆預設的（`default`），而且只能有一筆是預設。
- **`core.zone_segment`**：`zone_id`、`address_space_id`、`cidr`（資料庫的 `cidr` 型別，DC-35）、`note`。同一個位址空間裡同一個網段只能出現一次。可以一個包住另一個（ZONE-Q05）。
- **`core.zone_scope_grant`**：`subject_kind`（現在只有 `user`）、`subject_ref`（登入名稱）、`zone_id`、`granted_by`（取自交易的 `app.actor`，不取自請求）。同一個對象對同一個區域只有一筆。

### 資料範圍怎麼算、什麼時候生效

- 一個人的資料範圍 = 指派給他的每個區域，加上這些區域底下的全部區域（ZONE-Q02）。停用的區域照樣算在內：它上面的資料還在。
- 每個請求開始時由 `core` 重新算一次：登入的人 → 他的指派 → 展開下層 → 一組區域的 ID。這組 ID 放進這個請求的 `Actor`，平台在每個交易開頭寫進 `app.zones`（DC-12、ZONE-Q03）。不快取在 session 裡，所以指派被收回後下一個請求就生效（AUTHZ-07）。
- 沒有任何指派的人，範圍是空的，查不到任何受管轄的資料（AUTHZ-12）。
- 這一步需要平台提供接點，見〈平台要先做的事〉。

### 誰看得到區域樹

- 一般情況（ZONE-Q13）：`listZones` 回傳範圍內的區域（全部欄位，`isInScope` 是 `true`），加上它們的每一層上層。不在範圍內的上層只帶 `id`、`name`、`parentId` 和 `isInScope: false`，其餘欄位不出現。`totalSize` 是這兩種加起來的筆數。
- `getZone`：範圍內回全部欄位；只看得到名稱的上層回上面那四個欄位；其餘回 404 `zone.not-found`，和不存在一樣（API-24）。
- `listZoneSegments`：區域在範圍內才回；只看得到名稱的上層也是 404。
- 呼叫的人另外有 `core:admin` 時，三個操作都看得到全部區域的全部欄位；`isInScope` 仍然照他自己的範圍填。管理區域樹的人本來就要看整棵樹，但這不會讓他看到其他元件裡範圍外的資料：那些只看 `app.zones`。
- 因為有「管理的人看全部」這條規則，`core.zone` 和 `core.zone_segment` 這兩張表**不加 row policy**，過濾寫在 `core` 自己的查詢裡，並且每個操作都有範圍外的測試。這是 ZONE-Q04 的規矩唯一的例外，理由寫進表的註解。

### 規則和錯誤碼

平台已經回的（401、403 `auth.forbidden`、400、404 `request.not-found`、412、428）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 區域不存在，或在呼叫者的範圍外 | 404 | `zone.not-found` |
| 代碼已經有人用 | 409 | `zone.code-taken` |
| 上層不存在 | 422 | `zone.parent-not-found` |
| 上層已經停用（新增下層、恢復下層時） | 409 | `zone.parent-retired` |
| 對外或內網和上層不一樣 | 422 | `zone.exposure-differs-from-parent` |
| 超過 8 層 | 422 | `zone.too-deep` |
| 不是雲端的區域卻帶了哪一朵雲 | 422 | `zone.cloud-provider-not-allowed` |
| 停用時底下還有啟用中的區域 | 409 | `zone.has-active-children` |
| 區域已經停用（新增網段時） | 409 | `zone.retired` |
| 網段不存在，或不屬於路徑上的那個區域 | 404 | `zone-segment.not-found` |
| 網段的寫法不對，或主機的位元不是零 | 422 | `zone-segment.cidr-invalid` |
| 同一個位址空間已經有這個網段 | 409 | `zone-segment.cidr-taken` |
| 位址空間不存在（新增網段時） | 422 | `zone-segment.address-space-not-found` |
| 位址空間的代碼已經有人用 | 409 | `address-space.code-taken` |
| 位址的寫法不對 | 422 | `address-lookup.address-invalid` |
| 位址空間不存在（查位址時） | 422 | `address-lookup.address-space-not-found` |
| 沒有網段包住這個位址，或它的區域在呼叫者的範圍外 | 404 | `address-lookup.not-found` |
| 指派或收回的對象是自己 | 403 | `zone-scope-grant.own-scope` |
| 同一個對象已經有這個區域的指派 | 409 | `zone-scope-grant.exists` |
| 指派的區域不存在 | 422 | `zone-scope-grant.zone-not-found` |
| 指派不存在 | 404 | `zone-scope-grant.not-found` |

- 網段和位址的解析用後端 `core` 已經有的 `Cidr` 和 `IpAddress`，不另外寫（smc-backend 的 `AGENTS.md`）。
- 「自己」的判斷：`subjectRef` 和登入的人的登入名稱相同（比對時不分大小寫）。違反時不留下任何資料（AUTHZ-52），被拒絕的那一次要留下紀錄（AUTHZ-21）：平台的 log 會不會自動記到功能自己回的 403，實作時確認，不會就由這個操作記。
- 重複停用、重複恢復不算錯：回 200 和現在的狀態，不多記一筆稽核。

### 並行修改

`updateZone`、`deleteZoneSegment`、`deleteZoneScopeGrant` 照 API-50：回應帶 `ETag`，請求要帶 `If-Match`，版本不符 412、沒帶 428。停用和恢復是 POST，重複做結果一樣，不用帶。412 和 428 由平台回，見〈平台要先做的事〉。

### 稽核

- 會改變狀態的九個操作各記一筆，事件名稱見〈操作〉的表。內容：誰（`app.actor`）、什麼時候、哪個操作、對象的種類和 ID、對象所屬的區域、改前和改後的值。`updateZone` 記有變動的欄位；指派記對象的種類、登入名稱和區域。
- `listZoneScopeGrants` 記讀取：誰查了哪個人或哪個區域的指派。
- 區域、網段、位址空間的讀取不記：它們是設定，不是敏感資料的明細。要不要記要等資料分級（AUDIT-Q03）；定了之後如果算敏感，補上讀取的紀錄。
- `SPEC-GAP(FEAT-0002)`：**寫稽核紀錄的函數還沒有。** 它屬於「平台稽核」（AUDIT），規格在這之後。這份規格的票先對著一個介面寫「要記什麼」，測試確認每個操作交出了正確的內容；AUDIT 做出來時接上真正的表。在接上之前，這個功能不能上正式環境（`AGENTS.md` 底線 3）。

### 身分和權限從哪裡來

- `SPEC-GAP(FEAT-0002)`：**還沒有登入功能**（「登入、角色與權限」，ACCESS）。後端現在只有「沒登入一律 401」的基線。這份規格的後端票用測試裡的假使用者驗收（登入名稱和權限由測試給）；真的登入做出來之前，這個功能只能在測試和本機看。
- 指派的對象先只有 `user`，用登入名稱認（ZONE-Q07）。身分提供者的群組帶得進來之後，加一種 `group`：契約的列舉加一個值，是相容的變更。
- 第一位平台管理者怎麼來：有 `core:admin` 的人不需要任何指派就能建立區域和指派別人，但不能指派自己。所以至少要有兩位平台管理者，才有人能互相指派。這一點要寫進上線的步驟。

### 給其他模組的規矩

這個功能同時定下後面每個元件要照做的事，寫進 `docs/data-design.md`（題目定了之後，這個 PR 還沒改）：

- **受區域管轄的資料表**帶 `zone_id`（DC-34），加 row policy，條件一律寫成「只算一次」：`zone_id = ANY ((SELECT string_to_array(current_setting('app.zones', true), ',')::uuid[])::uuid[])`。不加 `FORCE`。直接把那一串函數寫在條件裡的寫法由檢查工具擋下（量測：每一列重算，慢十幾倍到幾百倍）。
- **`pub_` view 和 `SECURITY DEFINER` 函數**照 DC-19 自己寫範圍的條件，同樣用「只算一次」或子查詢的寫法。
- **`core.pub_zone`**：其他模組讀區域的名稱、上層、對外或內網、環境、狀態用的 view，授權給現有的每個模組帳號（每個模組本來就能用 core）。不依範圍過濾：算繼承的模組要讀得到上層。因此它不能直接拿來回給使用者；給使用者看的區域資料一律走這份規格的 API。
- **查位址屬於哪個區域的函數**（`core` 公開、其他模組的帳號可以執行）：給一個位址空間和一個位址，回最小的那個網段的區域 ID；查不到回空。不依範圍過濾：匯入資產的背景工作要用它歸區。
- 區域或指派變了要不要發事件：這份規格不發，見〈Out of Scope〉。

### 畫面

都在 Console，路由放在需要登入的那一層底下。設計系統的元件照 `design/components/`，清單、空狀態、錯誤、高影響操作照 `design/patterns.md`。

`SPEC-GAP(FEAT-0002)`：**這三個畫面沒有設計稿**，prototype 只有頂部列的環境範圍。先照下面的文字和 `design/patterns.md` 做，截圖給使用者看過再定；需要新的元件（例如樹）時，先回 smc-docs 補 `design/`，不在前端自己做一個。

| 畫面 | 誰 | 內容和操作 | 讀取的 API |
|---|---|---|---|
| 設定 › 區域 | 有 `core:read` 的人；新增、修改、停用的按鈕只有 `core:admin` 看得到 | 區域排成樹（清單加縮排）：名稱、代碼、對外或內網、環境、網段數、狀態。只看得到名稱的上層顯示成不可點的灰色列。點一個區域從右邊開面板：欄位、網段的清單、新增和移除網段。上方有「用位址查區域」的輸入框 | `listZones`、`getZone`、`listZoneSegments`、`listAddressSpaces`、`resolveAddress` |
| 設定 › 資料範圍 | 有 `core:admin` 的人 | 兩種查法：輸入登入名稱看他的指派；選一個區域看誰看得到（標出是直接指派還是從上層來的）。指派、收回 | `listZoneScopeGrants`、`listZones` |
| 頂部列的環境範圍 | 每個人 | 目前選的範圍；選單列出「全部」、看得到的環境（雲端再分哪一朵）和區域。沒有任何資料範圍時顯示說明 | `listZones` |

- 按鈕依權限顯示只是方便，權限在後端檢查（AUTHZ-04）。前端怎麼知道登入的人有哪些權限，要等 ACCESS；在那之前管理的按鈕一律顯示，沒有權限的人按了會得到 403 的畫面。`SPEC-GAP(FEAT-0002)`。
- 錯誤訊息依 `code` 顯示（API-21），上表每個 `code` 都要有對應的中文訊息。收到 `request.unknown-field` 或 `request.unknown-parameter` 時提示重新整理（API-63）。
- 停用、移除網段、收回指派是高影響操作，要先確認。412 時提示「別人剛改過」，重新載入後再試。
- **環境範圍放在網址的 search 參數**，只放區域的 ID 或環境的代碼；換頁時保留。區域的名稱、網段這些資料不寫入瀏覽器的儲存（`AGENTS.md` 底線 6）。
- 共用的區域篩選元件放在 `@smc/ui` 或 `core` 的模組套件，由實作決定；它把選到的區域變成清單 API 的 `zoneId` 參數（API-36、API-37），給之後受區域管轄的清單用。這份規格還沒有那種清單：區域的頁面照環境範圍在畫面上把樹縮小。

### 平台要先做的事

這三件是 smc-backend 平台層（`libs/smc-runtime`）的工作，屬於 harness，不是 `/implement` 的票。Claude 可以在雲端另開 PR，或由人處理；做好之前對應的票被擋住。

1. **把登入的人和他的資料範圍帶進每個請求。** 現在只有測試會呼叫 `ActorContext`。平台要在每個已登入的請求開始時，向 `core` 提供的一個介面要這個人的區域，包住整個請求。擋住票 01。
2. **`If-Match`（API-50）。** 412 `request.precondition-failed` 和 428 `request.precondition-required` 在慣例裡寫著「還沒做」。擋住票 02，以及票 03、04 的刪除。
3. **稽核的接點**：見〈稽核〉的 `SPEC-GAP`。可以先只有介面。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，看狀態碼、回應的內容和 `code`，再用另一個請求確認資料真的變了或真的沒變。不測內部的類別怎麼分。
- **後端的 seam 是 HTTP。** 每條 AC 的測試從部署單位 `console-api` 的 HTTP 打進去（MockMvc 加上測試自己啟動的 PostgreSQL），用假的登入名稱和權限。這是 smc-backend 現有的做法，前例是 `apps/all-in-one` 的 `SecurityBaselineTests` 和契約探針的測試。測試要直接看資料表時（確認被拒絕的操作沒有留下資料），照後端 `AGENTS.md` 寫一個小的輔助類別。
- **每個操作至少三個測試**（AUTHZ-50）：沒登入 401、沒有權限 403、範圍外 404（清單則是不出現、`totalSize` 不計入）。不受區域管轄的操作（位址空間、指派），第三個改成這份規格寫的規則。
- **被拒絕的操作不留副作用**（AUTHZ-52）：每一種 403、409、422 之後，確認資料沒有變。
- **給其他模組用的 view 和函數**另外有資料庫層的測試：用別的模組的帳號讀得到、沒有設範圍也讀得到（它們本來就不過濾），而且別的模組的帳號碰不到 `core` 的四張表。前例是 `DatabaseAccessTests`。
- **網段和位址的計算**（包不包住、最小的那一個、IPv4 和 IPv6）可以另外寫單元測試，前例是 `smc-core` 的 `CidrTests`；AC 的測試仍然走 HTTP。
- **前端的 seam 是路由。** 每個畫面的測試把路由掛起來，後端用契約產生的 msw mock：看得到什麼、按了之後送出什麼請求、每個 `code` 顯示什麼訊息。畫面另外用 Playwright 截圖：正常、空的、載入中、錯誤、沒有權限、沒有資料範圍。
- **量一次，不當成門檻。** 票 01 完成時附上一次量測：2,000 個區域、其中 20 個在範圍內時，`listZones` 經過 JPA 的回應時間。這是 `docs/measurements/2026-11-23-postgres18/README.md`〈這次沒有量的〉第一項的替代：區域表自己沒有 row policy，所以它量的是「每個請求重算範圍」加上查詢的成本。row policy 經過 JPA 的成本，等第一張受管轄的資料表（資產）再量。

## Out of Scope

- **搬移區域（ZONE-C03）。** 要先顯示對規則、例外和使用者的影響，而規則和例外還不存在；ZONE-Q09 也還沒定。等「控制項與框架」有了再寫。
- **CSV 匯入網段（ZONE-C05）。** 匯入的格式、預覽和批次操作的 API 寫法都還沒定（`contracts/conventions.md`〈還沒定的事〉）。第一次建立區域樹先用畫面一筆一筆建；筆數多到不行時，這一項排在下一份規格的最前面。
- **IPAM 同步（ZONE-C06）、未分區（ZONE-C11）、雲端帳號的歸屬（ZONE-Q12）。** MVP-2。
- **群組的指派。** 等 ACCESS（ZONE-Q07）。
- **事件。** 區域或指派變了之後通知其他模組，要等 outbox（MODEL-Q06、MODEL-Q07）；MVP-1 還沒有訂閱的人。
- **刪除區域、刪除位址空間、改位址空間的名稱。**
- **區域之間允許什麼流量、黃金規則怎麼繼承、Portal 的範圍。** 元件頁〈不做的事〉。
- **稽核紀錄的表和查詢、登入。** 各自的元件。

## Further Notes

- 元件頁在 `domains/core/zones.md`。這份規格核定時，把元件頁的狀態改成「已轉規格」、用詞那一節的詞搬進 `GLOSSARY.md`（這個 PR 先建了檔案）。
- 票在 `issues/`，五張，都是 `draft`。順序：01 是地基，02、03、04、05 都只被 01 擋住，可以同時做。
- 契約裡的 `If-Match` 寫成選填的標頭：沒帶時要回 428，不是「請求不合契約」的 400。
- 量測（`docs/measurements/2026-11-23-postgres18/README.md`）支持的兩個做法：範圍每個請求重設一次的成本約 0.2 毫秒，和區域的數目（到 200 個）無關；row policy 和查詢裡自己寫條件一樣快。兩個數字都只到 SQL 這一層。
