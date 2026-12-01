# FEAT-0011 控制項與黃金規則（MVP-4 的第一份：規則庫、核准、各區域的參數）

**草稿，還不能實作（2026-11-25）。** 這份規格從元件頁 `domains/compliance/controls.md` 寫出來。元件頁有十一題擋住規格，還沒有人決定；照流程應該題目定了才寫規格。這裡先照每一題的建議寫，下面〈先假設的答案〉列出每一題假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前元件頁的狀態不動，票的狀態是 `draft`，不要 `/implement`。

**元件頁拆成兩份規格，這是第一份。** MVP-4 另外還有規則評估的兩份。元件頁的十五件事怎麼分，寫第二份（FEAT-0012）時照相依重新排過一次：

| | 這一份 | 第二份（FEAT-0012） | 規則評估和它之後的（FEAT-0013 到 FEAT-0015、FEAT-0017） |
|---|---|---|---|
| 元件頁的編號 | CONTROL-C02（檢查的內容除外）、C03、C04、C08 到 C11；C01 裡不靠檢查結果的篩選 | CONTROL-C12、C13、C15；C01 的框架篩選 | C02 的檢查內容、C06（FEAT-0013）；C05（FEAT-0014）；C14 和 C01 的「檢查了幾個、幾個不合格」（FEAT-0015）；C07（FEAT-0017） |
| 內容 | 規則庫：控制項、固定的編號、版本；每一次變更都要別人核准；控制項在哪些區域生效、往下繼承；各區域的參數、只能更嚴；每個區域實際算數的值 | 框架、條文、控制項對到哪些條文、缺口 | 收設備的設定、檢查怎麼寫、結果和證據、只觀察；重新評估、試算、用檔案匯入規則、合規率 |
| 擋住它的 | 元件頁的題目；區域樹（FEAT-0002）、稽核（FEAT-0003）、角色（FEAT-0004） | 這一份 | 這一份；合規率另外要第二份的對應 |

這一份做完，MVP-4 的第二個出場條件驗得到：下層區域的參數只能更嚴，放寬會被擋下（票 05 的 AC-0011-54、AC-0011-55）。

這一份的控制項還沒有「檢查的內容」：它說得出要求什麼、在哪裡生效、值是多少，還不能拿去比對設備。檢查怎麼寫是 EVAL-Q01，由 FEAT-0013 加進控制項的內容。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| CONTROL-Q01 「黃金規則」和「控制項」 | 選項 1：規則庫裡的一條叫控制項；它在某個區域生效、帶著那裡的值，就是那個區域的一條黃金規則 | 契約的名稱（`Control`、`GoldenRule`）；整份規格的用詞 |
| CONTROL-Q02 規則分哪幾類 | 選項 1 的三類：`fw`、`acl`、`cfg`。區域矩陣當成一條控制項的參數是「區域矩陣與違規」的事，這一份不做 | `ControlRuleType` |
| CONTROL-Q03 編號怎麼編 | 訂的人自己填，建立後不改、不重用。格式只管「大寫英數、用連字號分段」，`GR-CFG-001` 和公司現有的編號都放得進去 | `code` 的 `pattern`；要自動產生時多一個「給下一個編號」的操作 |
| CONTROL-Q04 「只能更嚴格」怎麼判斷 | 選項 1：每個參數定義時寫明方向，後端比。這一份補了三件它沒寫的事：布林怎麼比、網段怎麼比、上層後來改嚴之後什麼算數（CONTROL-Q17） | 〈參數的方向〉；票 05 |
| CONTROL-Q05 規則的修改要誰核准 | 選項 1：新增、修改、退役、改區域的值，都要送出的人以外的一個人核准 | 〈變更〉；有兩個人核准時 `control_change` 要能記好幾個決定 |
| CONTROL-Q06 新規則什麼時候開始算數 | 這一份只有「核准就生效」。只觀察在規則評估的第一份（FEAT-0013） | 那一份在內容裡加一個欄位，這一份不用改 |
| CONTROL-Q09 個別設備不適用時怎麼辦 | 選項 1：適用的條件寫在控制項上。這一份只有設備的類型。平台在 FEAT-0013，它沒有另外加欄位：替哪些平台寫了檢查，就是評哪些平台（EVAL-Q18）。標籤還沒有 | `assetTypes` |
| CONTROL-Q10 規則和參數誰看得到 | 選項 1：控制項的內容，有讀取權限的人都看得到；各區域的值只看得到自己範圍內的，加上上層訂的 | 〈誰看得到什麼〉；`compliance.zone_rule_in_sight` |
| CONTROL-Q11 規則庫內建多少 | 這一份不內建任何一條。測試用的範例是假的 | 要內建時多一支放資料的 migration |
| CONTROL-Q12 退役之後 | 選項 1：不刪除。這一份只做得到「不再生效、歷史留著」：發現、任務和例外都還沒有 | 那三個元件各自的規格 |
| CONTROL-Q13 一次變更可以帶什麼（新題目） | 選項 1：一次變更只管一個控制項，可以同時帶它的內容和幾個區域的區域規則，一起核准、一起生效。同一個控制項同時只有一個變更在等核准 | `NewControlChange`；〈變更〉 |
| CONTROL-Q14 誰來核准（新題目） | 選項 1：另外一個內建的角色「規則核准人」，加掛在別的角色上；資安人員不能核准 | `security/authorization.md`〈內建的角色〉；票 01 的 AC-0011-01 |
| CONTROL-Q15 核准的人要不要有那些區域的資料範圍（新題目） | 選項 1：要。變更動到的每個區域都要在核准的人的範圍內；只改內容的變更不看範圍 | AC-0011-60；選 2 時核准的人要讀得到範圍外的值，`compliance.zone_rule_in_sight` 要多一條路 |
| CONTROL-Q16 「全部區域」怎麼表示（新題目） | 選項 1：控制項的內容裡一個欄位 `isBoundEverywhere`；全公司一樣的值就是參數的預設值 | 選 2 時區域樹要多一個內建的最上層，那是 FEAT-0002 的事 |
| CONTROL-Q17 上層後來改嚴了，下層原本的值怎麼辦（新題目） | 選項 1：什麼都不改寫。算數的是整條線上最嚴的；下層那個值標成「不再照原樣算數」，核准前列得出來、核准後在區域頁看得到 | 〈黃金規則：一個區域實際算數的〉；AC-0011-68 |
| CONTROL-Q18 還沒送出的草稿誰看得到（新題目） | 選項 1：只有寫的人 | AC-0011-03；選 2 時拿掉那個條件 |
| CONTROL-Q19 參數的型別和名稱能不能改（新題目） | 選項 1：一個名稱在同一個控制項裡只有一種型別；拿掉的名稱不再用；拿掉之後各區域原本的值留著但不算數 | AC-0011-41、AC-0011-70 |
| CONTROL-Q20 被退回的變更能不能改了再送（新題目） | 選項 1：不能，退回就定了。畫面可以拿它的內容開一份新的 | 選 2 時狀態多一條「退回 → 草稿」 |
| ZONE-Q09 區域搬到別的上層 | 搬移的操作還沒有（ZONE-C03 留給區域樹的下一份）。這一份保證的是：上層換了之後不用改任何一列，下一次讀黃金規則就照新的上層 | AC-0011-71 |
| AUDIT-Q03 哪些資料算敏感 | 參數的值和預設值可能是管理網段、伺服器的位址，算拓撲資料：讀一個控制項、它的版本、區域規則、黃金規則、一筆變更都記讀取。規則庫的清單和變更的清單不帶值，不記 | 契約上標 `x-smc-read-audit` 的五個操作 |

CONTROL-Q07（合規率怎麼算）是 FEAT-0015 的題目，CONTROL-Q08（內建哪個框架）是第二份的，這一份都沒有用到。

元件頁寫了、這一份沒有照做的八件事：

- **核准記在「變更」上，不記在版本上。** 元件頁的 `control_version` 有 `state` 和 `approvals`。區域的值也要核准（CONTROL-Q05），所以核准另外放一張 `control_change`，內容和區域規則走同一套；`control_version` 只放生效過的內容，只增不改。
- **控制項沒有「草稿」這個狀態。** 第一次核准之前它不存在，只存在變更裡；狀態只有 `active` 和 `retired`。沒有核准過的東西不會被別的地方指到。
- **參數的定義放在版本的內容裡，沒有 `control_parameter` 這張表。** 哪個參數算環境值、哪個方向算更嚴，改它要核准、也要看得到是哪一版改的（CONTROL-Q04 的建議）；放在版本裡就自然做到。
- **`control_binding` 和 `zone_parameter` 合成一張 `zone_rule`**：一個區域對一個控制項自己訂的事，綁不綁和值一起改、一起核准。
- **不是只和「最近一層上層」比。** 比的是上面每一層合起來給的值；整條線都守規矩時兩種比法一樣，上層後來改嚴之後才有差（CONTROL-Q17）。
- **`targets` 只有設備的類型。** 平台的寫法由收設定的那一份（FEAT-0013）定。它定的是：不加「適用的平台」這一欄，檢查是一種平台寫一組，有檢查而沒有某個平台的那一組時，那個平台的設備是「評估不了」，不是「不適用」（那一份的〈評哪些〉）。
- **核准的人不是「全部都看得到」**：見 CONTROL-Q15。
- **`compliance.pub_control` 和事件這一份沒有。** 第一個要讀它的是例外或任務的第二份，到時候加；規則評估在同一個模組裡直接讀。任務（FEAT-0016）和例外（FEAT-0022）的草稿後來都沒有讀它：控制項的編號和名稱用 `FindingSubjectSource` 問。控制項頁多一個「對這條控制項申請例外」的按鈕是 AC-0022-88。

慣例沒寫到、草稿先這樣寫的六件事，定案前要補進 `contracts/conventions.md`、`docs/data-design.md` 和 `security/authorization.md`：

- **一次回好幾個錯。** 變更的內容不合規則時回 422 `control-change.content-invalid`，`errors` 裡每一個不合的地方一筆：`pointer` 指到請求裡的位置，`code` 是原因（API-26 第一次用到）。`pointer` 指的是變更的內容，形狀和 `createControlChange` 的 body 一樣；送出和核准時回的也照這個形狀。
- **核准和退回也帶 `If-Match`。** API-50 只寫 PUT、PATCH、DELETE。核准的人核准的是他看到的那一版：他讀完之後作者收回、改過、再送出，他手上的版本就不對了，回 412。
- **整份換掉草稿用 PUT。** 草稿的內容是一整份巢狀的東西（內容、好幾個區域的規則），用 JSON Merge Patch 改陣列裡的一項做不到；`replaceControlChange` 整份換（同 `saveDashboard`）。
- **寫的時候說自己是照哪一版寫的。** 變更的 body 帶 `baseVersion`：控制項在編輯畫面打開時的版本。這是把 `If-Match` 的做法用在「改的是另一個資源」的情況：草稿可以放好幾天，放的期間控制項被別人改了，送出時要擋下。
- **模組自己用的 `SECURITY DEFINER` 函數。** DC-17、DC-19 講的是給別的模組用的；這一份在 `compliance` 裡面用一個，讓範圍內的人讀得到上層區域訂的值。量過、驗過（`docs/measurements/2026-11-23-postgres18/README.md`〈區域規則：讀得到上層訂的，寫不到範圍外的〉）。
- **職責分離在資料庫也擋。** `control_change` 有一條 `CHECK`：決定的人不能是寫的人。AUTHZ-21 只說在後端檢查。

這一份疊在 smc-docs #58 上面。

## Problem Statement

公司對網路設備和防火牆有一套要求，現在寫在文件裡。哪一條在哪個區域要守、門檻是多少、誰改過、誰同意的，要翻文件和問人才知道。一個區域想訂得比公司寬，沒有東西擋；上層把要求改嚴了，下層有沒有跟上，也沒有人看得出來。

SMC 之後要拿設備的設定去比對這些要求、算合規率、開任務，都要先有一個地方把要求本身講清楚：有固定的編號、有版本、每一次修改有人核准、知道在哪些區域生效、每個區域的值是多少、那個值是哪一層訂的。

## Solution

- **規則庫。** 每一條要求是一個**控制項**，有固定的編號。內容改一次就是一個新版本，舊的版本都留著，看得到誰送的、誰核准的、前後差在哪裡。
- **變更要別人核准。** 新增、改內容、退役、改某個區域的值，都先寫成一份**變更**：草稿、送出、另一個人核准或退回。核准的那一刻才生效，在那之前一切照舊。自己送出的自己不能核准。
- **定在區域上，往下繼承。** 控制項可以在全部區域生效，也可以綁在某幾個區域上；綁在一個區域，它底下的區域都要守。在一個區域生效的控制項，連同那裡的值，就是那個區域的一條**黃金規則**。下層可以多綁，沒有辦法把上層傳下來的拿掉。
- **各區域的值只能更嚴。** 控制項裡可以依區域不同的值是**參數**，每個參數寫明哪個方向算更嚴。區域訂的值比上面給的寬，後端直接拒絕，畫面說明要放寬請走例外。
- **算數的值查得到。** 每個區域的每條黃金規則，每個參數現在算數的值是多少、是哪一層訂的、缺不缺，一次查得到。上層後來改嚴了，下層原本的值不會被改寫，但會被標出來：它不再照原樣算數。

## User Stories

1. 身為訂規則的人，我想要新增一條控制項，寫明它要求什麼、是哪一類、多嚴重、適用哪些種類的設備、不合格時怎麼修，這樣大家看的是同一份要求。（CONTROL-C02）
2. 身為訂規則的人，我想要替控制項定義可以依區域不同的參數：型別、哪個方向算更嚴、預設值，這樣同一條要求不用每個區域抄一份。（CONTROL-C02、C09）
3. 身為資安人員，我想要控制項有固定的編號，內容怎麼改編號都不變，這樣任務、例外和稽核講的是同一條。（CONTROL-C03）
4. 身為稽核人員，我想要看到一條控制項的每一版：內容、誰送的、誰核准的、什麼時候生效，並比得出兩版差在哪裡。（CONTROL-C03）
5. 身為訂規則的人，我想要先存草稿、想好了再送出，送出之後還可以收回來改。（CONTROL-C04）
6. 身為核准規則的人，我想要看到等我核准的變更：它要改什麼、現在是什麼、核准之後除了它自己說的還會動到什麼，然後核准，或寫明原因退回。（CONTROL-C04）
7. 身為資安主管，我想要送出的人不能核准自己的變更，而且這件事不是靠畫面把按鈕藏起來。（CONTROL-C04）
8. 身為資安人員，我想要變更在核准之前什麼都不影響：規則庫、各區域的黃金規則都照舊。（CONTROL-C04）
9. 身為訂規則的人，我想要指定一條控制項在全部區域或某幾個區域生效，底下的區域自動跟著，這樣不用每一層各設一次。（CONTROL-C08）
10. 身為區域的負責人，我想要在區域頁看到這一區要守的每一條：自己訂的、上層傳下來的、下層另外訂的。（CONTROL-C08）
11. 身為訂規則的人，我想要替一個區域訂它自己的值，而且新增控制項、選區域、填值可以一次送出、一次核准。（CONTROL-C09）
12. 身為資安主管，我想要下層區域訂的值比上層寬時被擋下，並告訴他要放寬請走例外；上層傳下來的規則在下層沒有辦法停用。（CONTROL-C10）
13. 身為區域的負責人，我想要查得到每條黃金規則的每個參數在我這一區算數的值、是哪一層訂的；缺值時看得出來這一條在這裡評估不了。（CONTROL-C11）
14. 身為核准規則的人，我想要在核准一次改嚴之前看到：底下哪些區域原本的值會因此不再照原樣算數。（CONTROL-C09、CONTROL-Q04）
15. 身為資安人員，我想要在規則庫依類型、嚴重度、狀態、區域篩選，也能用編號或名稱找。（CONTROL-C01 的一部分）
16. 身為訂規則的人，我想要讓一條不再需要的控制項退役，寫明原因，一樣要別人核准；退役之後它的內容和每一版都還查得到。（CONTROL-Q12）
17. 身為區域的負責人，我想要只有我這幾個區域的人和上層的人看得到我這一區的值，因為裡面有管理網段。下層的人看得到我訂的，因為那些對他們也算數。（CONTROL-Q10）
18. 身為稽核人員，我想要每一次起草、送出、收回、核准、退回都有紀錄，讀過各區域的值也有紀錄。

## Implementation Decisions

### 模組和契約

- 都在 `compliance` 模組，契約的 tag 是 `compliance`。契約是 `contracts/openapi/console-api.yaml`，這個 PR 加了十四個操作（共 110 個）。
- 新增三個權限：`compliance:read`、`compliance:write`、`compliance:approve`，和第五個內建的角色「規則核准人」（`rule-approver`）。哪個角色拿到哪個，已經加進 `security/authorization.md`。`compliance:admin` 等第二份。
- 種類代碼多三個：`control`（有自己的頁面）、`control-change`（有自己的頁面）、`zone-rule`。
- `compliance` 只依賴 `core`：區域的上下層、狀態、環境讀 `core.pub_zone`；這個請求的資料範圍從平台放進交易的 `Actor` 讀，不從請求的參數讀。

### 操作

| 操作 | 方法和路徑 | 權限 | 另外的規則 | 讀取紀錄 |
|---|---|---|---|---|
| `listControls` | `GET /api/v1/controls` | `compliance:read` | | 不記：清單不帶值 |
| `getControl` | `GET /api/v1/controls/{controlId}` | `compliance:read` | | 記 |
| `listControlVersions` | `GET /api/v1/controls/{controlId}/versions` | `compliance:read` | | 記（只記條件和筆數） |
| `listZoneRules` | `GET /api/v1/zone-rules` | `compliance:read` | 範圍內區域的，加上它們上層的 | 記，帶區域 |
| `listZoneGoldenRules` | `GET /api/v1/zones/{zoneId}/golden-rules` | `compliance:read` | 區域要在範圍內 | 記，帶區域 |
| `listControlChanges` | `GET /api/v1/control-changes` | `compliance:read` | 別人的草稿不在裡面 | 不記：清單不帶內容 |
| `createControlChange` | `POST /api/v1/control-changes` | `compliance:write` | 帶的每個區域要在範圍內 | |
| `getControlChange` | `GET /api/v1/control-changes/{changeId}` | `compliance:read` | 別人的草稿是 404；範圍外區域的規則只算數量 | 記 |
| `replaceControlChange` | `PUT /api/v1/control-changes/{changeId}` | `compliance:write` | 只有作者；只有草稿；每個區域仍在範圍內 | |
| `deleteControlChange` | `DELETE /api/v1/control-changes/{changeId}` | `compliance:write` | 只有作者；只有草稿 | |
| `submitControlChange` | `POST /api/v1/control-changes/{changeId}/submission` | `compliance:write` | 只有作者；每個區域仍在範圍內 | |
| `withdrawControlChange` | `POST /api/v1/control-changes/{changeId}/withdrawal` | `compliance:write` | 只有作者 | |
| `approveControlChange` | `POST /api/v1/control-changes/{changeId}/approval` | `compliance:approve` | 不是作者；每個區域要在範圍內 | |
| `rejectControlChange` | `POST /api/v1/control-changes/{changeId}/rejection` | `compliance:approve` | 不是作者；每個區域要在範圍內 | |

- 八個改變狀態的操作都留稽核紀錄（〈稽核和讀取紀錄〉）。
- `replaceControlChange`、`deleteControlChange` 照 API-50 帶 `If-Match`；`approveControlChange`、`rejectControlChange` 也帶。
- `listZoneRules` 是受區域管轄的資料的清單，收 API-39 的三個條件。規則庫和變更的清單不是：控制項和變更屬於規則庫，不屬於哪一個區域，不跟頂部列的環境範圍。

### 控制項的內容

一條控制項有固定的編號和一份現在生效的內容。內容每核准一次修改就多一版，版次從 1 開始。

- **編號**（`code`）：新增時填，之後不改；退役的控制項的編號也不再給別人用。大寫英數、用連字號分段（契約的 `pattern`）。
- **內容**：`name` 一句話說它要求什麼；`ruleType` 是 `fw`、`acl`、`cfg` 其中一個；`severity` 是訂的人給的嚴重度，四級，它是計分的輸入，不是最後的嚴重度（`AGENTS.md` 底線 5）；`description` 說明；`remediation` 不合格時怎麼修；`assetTypes` 適用的設備種類，用資產清冊的類型（FEAT-0007 的 `AssetType`），沒有填就是每一種；`isBoundEverywhere` 是不是在全部區域生效；`parameters` 參數的定義。
- **參數的定義**：`name` 是區域規則和之後的檢查用來指它的名稱，小寫字母開頭的英數；`label` 是畫面上叫它什麼；`valueType` 型別；`strictness` 哪個方向算更嚴；`defaultValue` 沒有任何區域訂值時的值，可以沒有。一條控制項最多 20 個參數。
- **值**有四種型別：`integer`（0 到十億的整數）、`boolean`、`string-list`、`cidr-list`。兩種清單都當成集合：重複的只算一個，順序照送來的。網段要是 `io.smc.core.Cidr` 讀得成的寫法（IPv4 或 IPv6，主機的位元是 0），存和回都用它給的標準寫法。
- **改版時參數的規矩**（CONTROL-Q19）：一個名稱在同一個控制項裡只有一種型別，改型別要換一個名稱；拿掉的名稱之後不能再用。可以加新的參數、拿掉舊的、改 `label`、改預設值、改方向。改方向是放寬的口子（把一個比得出寬嚴的參數改成環境值），所以它和其他修改一樣看得到前後、要別人核准。
- 現在生效的內容放在 `compliance.control` 上，每一版的內容另外放在 `compliance.control_version`；兩邊在同一筆交易寫。
- FEAT-0013 在內容裡加了三欄：檢查的內容（`checks`）、模式（`mode`）、觀察到哪一天（`observeUntil`）。都是選填，照 API-60。
- FEAT-0040 的草稿在內容裡加了 `ruleChecks`：對設備規則的檢查，類型是 `fw` 才有，和 `checks` 二選一；檢查的規矩在它的〈內容的檢查〉。跟著多的：`control.parameter-default-invalid` 和 `zone-rule.value-invalid` 各多一種狀況（參數被拿去比服務、值裡有讀不成服務的字）；`ControlSummary` 多 `hasRuleChecks`，`listControls` 的 `hasChecks` 把兩種檢查都算進去；變更的 `impact` 多 `observedFindingCount`（只觀察轉成正式會登記幾筆發現）；「沒有改到任何東西」的比較也看 `ruleChecks`。

### 參數的方向

| `strictness` | 可以配的型別 | 這一層訂的值怎樣才不算比上面寬 | 兩層合起來算數的 |
|---|---|---|---|
| `min` | `integer`、`boolean` | 數字不比上面小。布林：上面是 `true` 就只能是 `true` | 比較大的那個。布林：有一層是 `true` 就是 `true` |
| `max` | `integer`、`boolean` | 數字不比上面大。布林：上面是 `false` 就只能是 `false` | 比較小的那個。布林：有一層是 `false` 就是 `false` |
| `subset` | `string-list` | 每一項都在上面的清單裡 | 兩邊都有的 |
| `superset` | `string-list`、`cidr-list` | 上面的每一項這一層都有。網段：上面的每個網段都落在這一層的某個網段裡 | 兩邊合起來。網段：合起來之後，落在別的網段裡的那幾個拿掉 |
| `within` | `cidr-list` | 每個網段都落在上面的某個網段裡 | 兩邊重疊的部分 |
| `site` | 四種都可以 | 不比 | 最近的那一層訂的 |

- 上面沒有給值時，這一層訂什麼都可以。和上面一樣的值不算寬。
- 空的清單是一個值，不是沒有值：`subset` 和 `within` 的空清單是「一個都不允許」，是最嚴的；`superset` 的空清單是最寬的。
- 兩個網段不是一個包住另一個，就是完全不相干，所以「重疊的部分」一定寫得成網段的清單。IPv4 和 IPv6 的網段互不包含。
- `site` 是各區域本來就不一樣的值，例如時間伺服器的位址。它不比較，所以是可以拿來放寬的口子：哪個參數是 `site` 寫在控制項的內容裡，改它要核准。
- 這張表在後端只有一個地方實作，是不碰資料庫的計算，在模組裡有單元測試；畫面不自己判斷寬嚴，一律由後端說。

規則的例子。每一列是「上面給的」和「這一層要訂的」，後端收不收，以及兩個合起來算數的是什麼。最後一欄在不收的那幾列也有意義：上層後來改嚴了，下層原本的值就是這種情況（CONTROL-Q17）。

| 型別 | 方向 | 上面給的 | 這一層要訂的 | 收不收 | 兩個合起來算數的 |
|---|---|---|---|---|---|
| integer | `min` | `12` | `14` | 收 | `14` |
| integer | `min` | `12` | `12` | 收 | `12` |
| integer | `min` | `12` | `8` | 不收 | `12` |
| integer | `min` | （沒有） | `8` | 收 | `8` |
| integer | `max` | `30` | `10` | 收 | `10` |
| integer | `max` | `30` | `60` | 不收 | `30` |
| boolean | `min` | `false` | `true` | 收 | `true` |
| boolean | `min` | `true` | `false` | 不收 | `true` |
| boolean | `max` | `true` | `false` | 收 | `false` |
| boolean | `max` | `false` | `true` | 不收 | `false` |
| string-list | `subset` | `ssh`、`https`、`snmp` | `ssh` | 收 | `ssh` |
| string-list | `subset` | `ssh`、`https` | `ssh`、`telnet` | 不收 | `ssh` |
| string-list | `subset` | `ssh`、`https` | 空的清單 | 收 | 空的清單 |
| string-list | `subset` | 空的清單 | `ssh` | 不收 | 空的清單 |
| string-list | `superset` | `telnet` | `telnet`、`ftp` | 收 | `telnet`、`ftp` |
| string-list | `superset` | `telnet`、`ftp` | `telnet` | 不收 | `telnet`、`ftp` |
| string-list | `superset` | `telnet` | `ftp` | 不收 | `telnet`、`ftp` |
| cidr-list | `within` | `192.0.2.0/24` | `192.0.2.0/26`、`192.0.2.128/26` | 收 | `192.0.2.0/26`、`192.0.2.128/26` |
| cidr-list | `within` | `192.0.2.0/24` | `192.0.2.0/24` | 收 | `192.0.2.0/24` |
| cidr-list | `within` | `192.0.2.0/24` | `198.51.100.0/24` | 不收 | 空的清單 |
| cidr-list | `within` | `192.0.2.0/25` | `192.0.2.0/26`、`192.0.2.128/26` | 不收 | `192.0.2.0/26` |
| cidr-list | `within` | `192.0.2.0/26` | `192.0.2.0/24` | 不收 | `192.0.2.0/26` |
| cidr-list | `within` | `2001:db8::/32` | `2001:db8:1::/48` | 收 | `2001:db8:1::/48` |
| cidr-list | `within` | `192.0.2.0/24` | `2001:db8::/48` | 不收 | 空的清單 |
| cidr-list | `superset` | `203.0.113.0/25` | `203.0.113.0/24` | 收 | `203.0.113.0/24` |
| cidr-list | `superset` | `203.0.113.0/25` | `203.0.113.0/25`、`198.51.100.0/24` | 收 | `203.0.113.0/25`、`198.51.100.0/24` |
| cidr-list | `superset` | `203.0.113.0/24` | `203.0.113.0/25` | 不收 | `203.0.113.0/24` |
| cidr-list | `site` | `192.0.2.10/32` | `198.51.100.10/32` | 收 | `198.51.100.10/32` |
| integer | `site` | `5` | `3` | 收 | `3` |

這 29 列用一支不進 repo 的小程式照上面那張表算過，每一列都對得起來。

### 區域規則：一個區域自己訂的

一個區域對一條控制項自己訂的事叫**區域規則**，一個區域對一條控制項最多一筆：

- `isBound`：這個區域自己把這條控制項綁上去。綁上去之後，它和它底下的每個區域都要守。
- `values`：這個區域替哪幾個參數訂了自己的值。沒有訂的參數就用上面給的。
- 兩樣都沒有的區域規則不存在：把一個區域的規則改成「不綁、也沒有值」，就是把那一筆拿掉。
- 區域可以替還沒有在它那裡生效的控制項先訂值；那些值要等控制項在那裡生效才有作用。
- 內建的「未分區」和其他區域一樣：它在最上層，沒有上層。停用的區域不能再訂新的區域規則，原本的留著。

控制項在哪裡生效，由兩件事決定：內容裡的 `isBoundEverywhere`（全部區域），和各區域的 `isBound`。**沒有任何寫法可以表示「這個區域不要上層傳下來的這一條」**：`isBound` 是 `false` 只表示這個區域自己沒有綁，上面綁的照樣算數。下層要排除一條繼承來的規則，只能走例外（`AGENTS.md` 底線 4）。在自己綁的那一層把它解開是可以的，那是那一層的人改自己訂的標準，一樣要核准，核准前看得到有幾個區域因此不再有這一條。

### 黃金規則：一個區域實際算數的

`listZoneGoldenRules` 回一個區域的黃金規則：每一條在那裡生效、沒有退役的控制項，照編號排。

- **生效**：內容的 `isBoundEverywhere` 是 `true`，或這個區域、它的任何一層上層的區域規則 `isBound` 是 `true`。
- **`origin`**：上面有綁（全部區域，或任何一層上層）就是 `inherited`；只有這個區域自己綁才是 `own`。`inherited` 的帶 `boundZoneId`：綁它的上層區域裡最上面的那一個；因為全部區域生效而來的沒有這個欄位。
- **一個參數算數的值**：從控制項的預設值開始，沿著最上層到這個區域的每一層，有訂值的就照〈參數的方向〉的最後一欄合進去。整條線都守規矩時，結果就是最近那一層訂的值。
- **`setBy`**：自己訂的值正好等於算數的值的那一層裡，最下面的那一層：`default` 是控制項的預設值，`zone` 是某個區域（`setByZoneId`）。沒有任何一層的值等於算數的值時是 `combined`：那是好幾層合出來的。
- **`valueAbove`**：這個區域上面（預設值和每一層上層）合起來給的值。這個區域要訂值，不能比它寬。上面沒有給就沒有這個欄位。
- **`isMissing`**：整條線上沒有任何一層給值。這條黃金規則在這個區域評估不了（CONTROL-S02）。
- **`hasOwnValue`、`isOwnValueEffective`**：這個區域自己有沒有訂值；它訂的值現在是不是還不比上面寬。

**上層後來改嚴了**（CONTROL-Q17）。下層原本訂的值是照當時上面的值核准的；上層改嚴之後，它可能變得比上面寬。這時候：

- 下層的區域規則不會被改寫，也不用先去改它才能核准上層的變更。
- 算數的值照上面的算法就是最嚴的那個：數字是上層的新值，清單是兩邊合出來的。
- 下層那個值的 `isEffective`（`listZoneRules`）和 `isOwnValueEffective`（`listZoneGoldenRules`）是 `false`。
- 核准上層的變更之前，變更的 `impact` 列得出有哪些區域的哪些參數會變成這樣。

同一個算法也處理另外三種情況，都不用改任何一列：

- **區域搬到別的上層**（ZONE-Q09）：下一次讀，生效的控制項和算數的值就照新的上層算。搬移有草稿了（FEAT-0037）。它請這裡實作 `core` 公開的介面 `ZoneMoveImpactSource`：拿搬之前和搬之後往上的兩條線，用算黃金規則的同一段各算一次，回六個數字（會生效的、不再生效的控制項；值會變的、會缺值的參數；自己訂的值會比上面寬的區域規則；會重評的設備），規則那一類的各帶一個指紋。在那一份的票 03 做，驗它的是 AC-0037-28 到 AC-0037-33、AC-0037-36。
- **改版拿掉了一個參數**：各區域原本替它訂的值留在表裡，但不算數、也不出現在回應裡；那個區域的規則下一次被改的時候才真的消失。
- **控制項退役**：它不再是任何區域的黃金規則；區域規則留著。

### 變更

**一次變更只管一個控制項**（CONTROL-Q13）。種類有兩種：

- `revision`：訂出什麼算數。可以帶控制項的內容（`definition`，整份）、幾個區域的區域規則（`zoneRules`，每個區域整份，最多 50 個區域），或兩樣都帶；一起核准、一起生效。沒有 `controlId`、有 `code` 的是新增一條控制項，一定要帶內容。
- `retirement`：讓一條控制項退役，要寫原因，不帶別的。

狀態和可以走的路（AUTHZ-22）：

```
draft ──送出──▶ proposed ──核准──▶ approved
  ▲                │
  └─────收回───────┤
                   └──退回──▶ rejected
```

- 草稿可以整份換掉、可以刪掉。等核准的可以收回成草稿。核准的和退回的不再變，也不能刪（CONTROL-Q20）。
- **只有作者**能換掉、刪掉、送出、收回。作者是建立時交易裡的那個人，由資料庫填，不從請求拿。
- **作者的資料範圍後來少了一個區域**，而草稿帶著那個區域的規則：他看不到那一筆了，所以不能換掉內容、也不能送出（403 `control-change.zone-scope-required`），只能把草稿刪掉重寫。刪草稿會連同他看不到的那幾筆一起刪。
- **核准和退回的人不能是作者**，而且要有 `compliance:approve`。兩種決定都要寫說明（`design/patterns.md`〈高影響操作〉）；沒寫由平台照契約回 400。
- **草稿只有作者看得到**（CONTROL-Q18）：別人拿它的識別碼來做任何事都是 404，和不存在一樣（API-24）。送出之後，有 `compliance:read` 的人都看得到。
- **照哪一版寫的**（`baseVersion`）：對現有的控制項起草時，body 帶編輯畫面打開時那條控制項的 `version`。和控制項現在的版本不一樣就回 409 `control-change.stale`，建立時、換掉時（有帶才比，並且換成帶來的那個）、送出時、核准時都比。控制項的 `version` 在它的每一次變更核准時加一，不管那次改的是內容還是哪個區域的規則。過時的草稿不用重寫：作者看過現在的內容之後，用 `replaceControlChange` 帶新的 `baseVersion` 存一次。
- **同一個控制項同時只有一個變更在等核准**：第二份送出時回 409 `control-change.pending-exists`。草稿不限。新增控制項的變更沒有控制項可以鎖，鎖的是編號：同一個編號第二份送出時回 409 `control.code-taken`，編號已經有控制項在用時也是。
- **同一套檢查，四個時間點**：建立、換掉、送出、核准時，內容都照當時生效的東西檢查一次（〈規則和錯誤碼〉的第二張表）。草稿存不進不合規則的內容：放寬在存的那一刻就被擋下。送出和核准時再檢查，是因為這段時間別的東西可能變了：區域搬家、區域停用。
- **區域規則和誰比**：和「這份變更核准之後」上面每一層合起來給的值比。同一份變更同時改了上層和下層，下層比的是變更裡上層的新值；變更改了預設值，每個帶在變更裡的區域比的是新的預設值。變更沒有帶到的區域不比：它們原本的值如果因此變得比上面寬，那是 `impact` 要列的。
- **什麼都沒改的變更**不能送出：內容和現在生效的一樣、每個區域的規則也和現在的一樣，回 422 `control-change.no-change`。內容「一樣」怎麼比，寫在 FEAT-0017 的草稿〈什麼算一樣〉，兩邊用同一段程式。

**核准時在同一筆交易做的事**：

1. 新增的：建立控制項（`active`、第 1 版）。改內容的：多一版，控制項換成新的內容。退役的：狀態改成 `retired`。
2. 變更帶的每個區域：把那個區域的區域規則換成變更裡寫的；「不綁、也沒有值」的就刪掉那一筆。
3. 控制項的 `version` 加一；兩個數量（有幾筆區域規則、其中幾筆是綁的）跟著改。
4. 變更改成 `approved`，記下誰決定的、什麼時候、產生的是第幾版。
5. 每一樣改到的東西各一筆稽核紀錄。

寫區域規則那一步受資料表的 row policy 管：核准的人的範圍裡沒有那個區域，資料庫不讓寫。所以程式先檢查「變更動到的每個區域都在核准的人的範圍內」，不在就回 403 `control-change.zone-scope-required`；資料庫是第二層。

**檢查的順序**。好幾個拒絕的理由同時成立時，回前面的那一個：

1. 平台先回的：401、403 `auth.forbidden`（沒有權限）、400（不合契約）、428（沒帶 `If-Match`）。
2. 404：變更不存在，或是別人的草稿；控制項不存在。
3. 403：不是作者（`control-change.not-author`）；是作者卻要決定（`control-change.own-proposal`）；有區域不在範圍內（`control-change.zone-scope-required`）。
4. 412：`If-Match` 不是現在的版本。
5. 409，依序：狀態不對（`not-draft`、`not-proposed`）、控制項已經退役（`control.retired`）、過時（`stale`）、已經有一份在等（`pending-exists`）、編號有人用了（`control.code-taken`）。
6. 422：內容不合規則、沒有改到東西。

「誰可以做」排在「東西現在是什麼狀態」前面：不能動它的人，不會從回應知道它的狀態。

**`impact`**：`getControlChange` 對草稿和等核准的變更多回一段「核准之後除了它自己說的還會怎樣」，照呼叫的人看得到的區域規則算：

- `overshadowedCount` 和 `overshadowed`：變更沒有帶到的區域裡，有幾個值現在還算數、核准之後會變得比上面寬。清單最多一百筆，每筆是區域和參數的名稱。
- `droppedValueCount`：變更拿掉的參數，各區域一共訂了幾個值。
- `zonesNewlyInForceCount`、`zonesNoLongerInForceCount`：核准之後多了幾個、少了幾個區域有這條黃金規則。只算啟用中的區域。
- `isPartial`：這條控制項有呼叫的人看不到的區域規則，所以上面的數字沒有把那些算進去。

### 誰看得到什麼

| 資料 | 誰看得到 | 做在哪裡 |
|---|---|---|
| 控制項的內容、每一版 | 有 `compliance:read` 的人 | 不受區域管轄（AUTHZ-14） |
| 區域規則（各區域綁不綁、訂的值） | 區域在自己範圍內的人；加上「是自己範圍內某個區域的上層」的那些區域的 | 資料表的 row policy 是標準的寫法（區域在範圍內）；上層的列由 `compliance.zone_rule_in_sight` 給 |
| 一個區域的黃金規則 | 區域在自己範圍內的人。只看得到名稱的上層區域也是 404 | 後端先看區域在不在範圍內，再讀那個區域往上整條線的區域規則 |
| 變更：還沒送出的 | 只有作者 | 模組的查詢 |
| 變更：送出之後，它的種類、狀態、內容 | 有 `compliance:read` 的人 | 不受區域管轄 |
| 變更帶的區域規則 | 區域在自己範圍內的人。其餘的只知道有幾個（`hiddenZoneRuleCount`） | 資料表的 row policy |
| 規則庫清單上的「幾個區域綁了它」（`boundZoneCount`） | 有 `compliance:read` 的人。這是全公司的數量，不照範圍 | 控制項上存的數量 |

- 「看得到上層訂的」只到區域規則為止：上層區域的資產、任務、網段，下層的人照樣看不到。
- 上層的人看得到下層的（資料範圍本來就含下層）；旁邊的區域互相看不到。
- 核准的人沒有「全部看得到」的特權：他看得到多少照他的資料範圍。看不全的變更他不能核准，也不能退回。
- `listZoneRules` 的每一筆帶 `isInScope`：`false` 表示那是上層區域訂的，呼叫的人看得到是因為它對他的區域也算數。

### 資料

都在 `compliance` schema。欄位的型別照 `docs/data-design.md`。

- **`compliance.control`**：`code`（全表唯一）、`status`（`active`、`retired`）、`active_version`、現在生效的內容（`name`、`rule_type`、`severity`、`description`、`remediation`、`asset_types`、`is_bound_everywhere`、`parameters`）、`effective_at`、`retired_at`、`zone_rule_count`、`bound_zone_count`，和 DC-32 的共同欄位。`version` 就是變更要對的那個版本。編號和名稱照 DC-40、DC-41 做成可以搜尋的欄位。不受區域管轄，沒有 row policy。
- **`compliance.control_version`**：`control_id`、`number`、那一版的內容（同上那幾欄）、`change_id`、`proposed_by`、`approved_by`、`effective_at`。同一個控制項的版次不重複。只增不改（DC-31）：模組的帳號對這張表只有新增和讀取。
- **`compliance.zone_rule`**：`control_id`、`zone_id`、`is_bound`、`parameter_values`（`jsonb`：參數的名稱對到值）、`change_id`（最後一次是哪份變更訂的）。同一個控制項、同一個區域只有一筆。row policy 是 FEAT-0002 的標準寫法。
- **`compliance.control_change`**：`kind`、`state`、`control_id`（新增的在核准之前是空的）、`code`（只有新增的有）、`base_version`、`definition`（`jsonb`，沒有帶內容就是空的）、`reason`、`zone_rule_count`、`created_by`（資料庫從交易的 `app.actor` 填）、`submitted_at`、`decided_by`、`decided_at`、`decision_comment`、`result_version`。沒有 row policy；「別人的草稿看不到」做在查詢。三條讓資料庫自己擋的：
  - `CHECK`：`decided_by` 不等於 `created_by`。
  - 只管 `proposed` 的唯一索引兩個：一個在 `control_id`，一個在 `code`。兩個請求同時送出時，後到的由它擋下，後端把它轉成 409。
- **`compliance.control_change_zone_rule`**：`change_id`、`zone_id`、`is_bound`、`parameter_values`。同一份變更、同一個區域只有一筆；草稿刪掉時跟著刪。row policy 是標準寫法。
- **`compliance.zone_rule_in_sight(控制項, 一組區域)`**：`SECURITY DEFINER` 的函數，回「區域在範圍內，或是範圍內某個區域的上層」的區域規則，兩個參數都可以不給。它自己從 `app.zones` 往上展開（讀 `core.pub_zone`），沒有範圍就是 0 筆；寫 `SET search_path`；只有 `compliance` 的帳號能執行（DC-17、DC-19）。
- 量過（`docs/measurements/2026-11-23-postgres18/README.md`〈區域規則：讀得到上層訂的，寫不到範圍外的〉，只到 SQL 這一層）：12,000 筆區域規則、400 個區域、三層時，一個區域往上整條線的規則、一個控制項在各區域的規則，兩種讀法都在 2 毫秒以內；旁邊的區域讀不到、範圍外的區域寫不進去、自己核准自己和第二份等核准的變更都被資料庫擋下。
- 不發事件、沒有 `pub_` view（〈Out of Scope〉）。

### 規則和錯誤碼

平台已經回的（401、403 `auth.forbidden`、400、404 `request.not-found`、412、428）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 控制項不存在 | 404 | `control.not-found` |
| 變更不存在，或是別人還沒送出的草稿 | 404 | `control-change.not-found` |
| 問黃金規則的區域不存在或不在範圍內 | 404 | `zone.not-found`（FEAT-0002） |
| 換掉、刪掉、送出、收回的人不是作者 | 403 | `control-change.not-author` |
| 核准或退回自己送出的變更 | 403 | `control-change.own-proposal` |
| 換掉、送出、核准或退回時，變更帶的區域有不在範圍內的 | 403 | `control-change.zone-scope-required` |
| 換掉、刪掉、送出的不是草稿 | 409 | `control-change.not-draft` |
| 收回、核准、退回的不是等核准的 | 409 | `control-change.not-proposed` |
| 控制項已經退役 | 409 | `control.retired` |
| 控制項的版本已經不是變更寫的時候的那一版 | 409 | `control-change.stale` |
| 這個控制項已經有一份變更在等核准 | 409 | `control-change.pending-exists` |
| 這份變更屬於一批（FEAT-0017 的草稿）：換掉、刪掉、送出、收回、核准、退回都要對那一批做。排在「是誰」後面、其他 409 前面 | 409 | `control-change.in-set` |
| 編號已經有控制項在用，或有另一份等核准的變更要用 | 409 | `control.code-taken` |
| 變更的內容不合規則（下一張表） | 422 | `control-change.content-invalid` |
| 送出的變更沒有改到任何東西 | 422 | `control-change.no-change` |

`control-change.content-invalid` 的 `errors` 裡，每一個不合的地方一筆。`pointer` 是變更內容裡的位置（`N`、`M` 是陣列裡的第幾個，從 0 開始）：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/controlId`、`/code`、`/baseVersion`、`/definition`、`/reason` | `control-change.part-required` | 這種變更一定要有的東西沒有：`revision` 的 `controlId` 和 `code` 兩個都沒有；有 `controlId` 卻沒有 `baseVersion`；新增的沒有 `definition`；`retirement` 沒有 `controlId` 或 `reason` |
| `/code`、`/baseVersion`、`/definition`、`/zoneRules` | `control-change.part-not-allowed` | 這種變更不能有的東西有了：`controlId` 和 `code` 都給；新增的給了 `baseVersion`；`retirement` 帶了 `code`、`definition` 或 `zoneRules` |
| `/controlId` | `control-change.control-not-found` | 沒有這條控制項 |
| `/definition/parameters/N/name` | `control.parameter-repeated` | 同一個名稱出現兩次 |
| `/definition/parameters/N/name` | `control.parameter-name-retired` | 這個名稱在這條控制項以前的版本用過、後來拿掉了 |
| `/definition/parameters/N/valueType` | `control.parameter-type-changed` | 這個名稱在現在生效的內容裡是另一種型別 |
| `/definition/parameters/N/strictness` | `control.parameter-strictness-mismatch` | 方向和型別配不起來（〈參數的方向〉第二欄） |
| `/definition/parameters/N/defaultValue` | `control.parameter-default-invalid` | 預設值不是剛好一個屬性、屬性和型別不合，或網段讀不成 |
| `/zoneRules/N/zoneId` | `zone-rule.zone-not-found` | 區域不存在，或不在作者的範圍內（兩種回的一樣，API-24） |
| `/zoneRules/N/zoneId` | `zone-rule.zone-retired` | 區域已經停用 |
| `/zoneRules/N/zoneId` | `zone-rule.zone-repeated` | 同一個區域在這份變更裡出現兩次 |
| `/zoneRules/N/values/M/name` | `zone-rule.parameter-unknown` | 控制項沒有這個參數。變更自己帶了內容就照變更的內容看，沒有就照現在生效的 |
| `/zoneRules/N/values/M/name` | `zone-rule.parameter-repeated` | 同一個參數在這個區域出現兩次 |
| `/zoneRules/N/values/M/value` | `zone-rule.value-invalid` | 值不是剛好一個屬性、屬性和參數的型別不合，或網段讀不成 |
| `/zoneRules/N/values/M/value` | `zone-rule.looser-than-above` | 比上面給的寬 |

- 一次把找得到的都列出來，不是遇到第一個就停。結構不對（前三列）時不往下檢查。
- 編號的格式、字數、超過 20 個參數、超過 50 個區域、不認得的類型或設備種類、核准或退回沒有寫說明，都由平台照契約回 400。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。

### 稽核和讀取紀錄

寫法照 FEAT-0003。

- 八個改變狀態的操作各記一筆，對象的種類是 `control-change`、對象是那份變更：建立和換掉記內容的改前和改後，其餘記狀態從什麼變成什麼；退回和核准帶決定的人寫的話。
- 變更本身不屬於任何區域，它的稽核紀錄不照區域管。所以這幾筆裡，控制項的內容照記，**區域規則只記是哪幾個區域，不記值**；值在核准時記在各區域規則自己的那一筆上，那一筆帶著區域。
- 核准另外替每一樣改到的東西各記一筆：控制項（種類 `control`：新增、內容的改前和改後、退役和原因）；每個區域規則（種類 `zone-rule`，帶那個區域：綁不綁和值的改前和改後）。這幾筆的「誰」是核准的人，內容裡帶變更的識別碼，從那裡找得到是誰送的。
- 被拒絕的請求不記稽核（平台另外記在 `smc.security`）。
- 值照 AUDIT-Q10 記；它是拓撲資料，稽核紀錄本來就只有看得到那個區域的人和有 `core:admin` 的人讀得到。
- 讀取紀錄由平台照契約的 `x-smc-read-audit` 記，功能不自己寫：`getControl`（種類 `control`）、`listControlVersions`（`control`，只有條件和筆數）、`listZoneRules`（`zone-rule`，每一筆和它的區域）、`listZoneGoldenRules`（`control`，每一條和問的那個區域）、`getControlChange`（`control-change`）。`listControls` 和 `listControlChanges` 的回應裡沒有任何值，不記。

### 畫面

都在 Console。元件照 `design/components/`（PageHeader、FilterBar、DataTable、Tabs、KeyValueList、Dialog、Banner、Tag、SeverityChip、Identifier、Timeline、EmptyState），清單照 `design/patterns.md`〈清單頁的骨架〉，核准和退回照〈高影響操作〉。prototype 畫過規則庫、規則編輯和區域頁（`design/prototype/GoldenRules.dc.html`、`RuleEditor.dc.html`、`Zones.dc.html`）。

`SPEC-GAP(FEAT-0011)`：**prototype 沒有畫到的有四塊**，先照下面的文字和設計系統做，截圖給使用者看過再定：參數的定義、各區域的值、變更的清單和變更頁、版本的比較。prototype 有、這一份沒有的三塊先不畫：檢查的內容（必須包含、不得包含）、試算、合規的數字。prototype 的「規則 ID 依規則類型自動產生」這一份改成自己填（CONTROL-Q03）。

| 畫面 | 誰 | 內容和操作 | 讀取的 API |
|---|---|---|---|
| 規則庫（`/controls`） | 有 `compliance:read` 的人 | 清單：編號、名稱、類型、嚴重度、適用範圍（「全部區域」或「幾個區域」）、第幾版、有沒有變更在等核准。篩選：類型、嚴重度、狀態、區域、有沒有在等核准；搜尋編號或名稱。右上「新增控制項」 | `listControls`、`listZones` |
| 控制項（`/controls/{id}`） | 同上 | 頁首：編號、名稱、狀態、第幾版；有變更在等核准時一條橫幅連過去。分頁：「內容」（每一欄和參數的表）、「區域」（哪些區域綁了它、各訂了什麼值、哪些值不再照原樣算數）、「版本」（每一版，挑兩版比）、「變更」（對這一條的每一份變更）。右上「修改」「退役」 | `getControl`、`listZoneRules`、`listControlVersions`、`listControlChanges` |
| 編輯（新增和修改共用） | 有 `compliance:write` 的人 | 三段：基本資料和參數的定義；適用範圍（「全部區域」和區域樹）；各區域的值。下方「存草稿」「送出」。不合規則的地方照 `errors` 的 `pointer` 標在那一欄 | `getControl`、`getControlChange`、`listZoneRules`、`listZones` |
| 變更（`/control-changes`） | 有 `compliance:read` 的人 | 三個分頁：「等我核准」（只有有 `compliance:approve` 的人有）、「我的」、「全部」。每一列：控制項、種類、狀態、誰送的、什麼時候 | `listControlChanges` |
| 變更頁（`/control-changes/{id}`） | 同上 | 狀態和經過（誰什麼時候送出、決定、說了什麼）；內容的改前改後；每個區域規則的改前改後；`impact`；原因。作者：「修改」「送出」「收回」「刪除」。核准的人：「核准」「退回」 | `getControlChange`、`getControl`、`listZoneRules` |
| 區域面板的「黃金規則」分頁（FEAT-0002 的區域頁） | 區域在範圍內、有 `compliance:read` 的人 | 三段：「本區域規則」「繼承的規則」（寫明從哪個區域或全部區域來）、「下層另外訂的」。每條展開看每個參數：算數的值、哪一層訂的、缺不缺、自己訂的值是不是還算數 | `listZoneGoldenRules`、`listZoneRules` |

- **誰看得到哪個按鈕**（AUTHZ-04，只是方便）：沒有那個權限的人看不到按鈕。有權限但這一次不能做的，按鈕留著、停用、旁邊寫原因：自己送出的變更上的「核准」「退回」寫「不能決定自己送出的變更」；變更裡有看不到的區域時寫「另外有 N 個區域的規則不在你的資料範圍內，不能決定」。
- **畫面不自己判斷寬嚴。** 各區域的值旁邊把上面每一層訂的值照樣列出來（`listZoneRules` 回的上層的列，加上控制項的預設值）；存的時候後端說哪一個比上面寬。那一欄顯示：「比上層訂的寬。要放寬請走例外申請。」例外還沒有做，這句話先沒有連結。
- **繼承的規則沒有停用的按鈕**，那一段的說明寫：上層傳下來的規則不能在這裡停用，要排除請走例外。
- **核准**是高影響操作：Dialog 三段是會發生什麼（哪條控制項變成第幾版、哪幾個區域的規則會變）、影響（`impact` 的四個數字；`isPartial` 時寫明「不含你看不到的區域」）、必填的說明；確認的按鈕寫「核准並生效」。**退回**的說明也必填。
- **版本的比較**在前端做：兩版的內容一欄一欄比，參數用名稱對。
- **過時的草稿**（409 `control-change.stale`）：畫面重新讀控制項，把現在的內容和草稿並排，作者確認後用新的 `baseVersion` 存一次。**被退回的變更**有「用這份內容開一份新的」。
- 區域的名稱都從 `listZones` 來：它本來就回範圍內的區域和它們每一層上層的名稱。
- 規則庫、變更的清單不跟頂部列的環境範圍；控制項的「區域」分頁跟（把那三個條件送給 `listZoneRules`）。

### 平台要先做的事

smc-backend 平台層的工作，不是 `/implement` 的票：

1. **一次回好幾個錯。** `Problems` 現在只收狀態碼和 `code`；要能帶 `errors`（每筆 `pointer` 和 `code`）。擋住票 01。
2. **POST 也認 `If-Match`。** 412 和 428 平台還沒做（FEAT-0002 列了）；做的時候要包含帶 `If-Match` 的 POST。擋住票 02。
3. **檢查 `SECURITY DEFINER` 函數的寫法**：有沒有 `SET search_path`、有沒有讀 `app.zones`、有沒有授權給別的帳號（DC-17、DC-19）。FEAT-0002 說要有一個檢查 row policy 寫法的工具；這一項加在同一個工具裡。擋住票 05。
4. 這一份用到的其他平台功能在別份規格：資料範圍、`Actor` 和 `core.pub_zone`（FEAT-0002）、稽核和讀取紀錄（FEAT-0003）、登入、角色和 Console 的外殼（FEAT-0004）。做出來之前對著介面寫。

`compliance` 模組後端已經有骨架。「規則核准人」這個角色和三個權限由 `core` 的 migration 放（票 01）。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，用假的使用者（給識別碼、角色和資料範圍），看回應和之後讀到的東西。
- **〈參數的方向〉那張表是例外**：它是不碰資料庫的計算，在模組裡寫單元測試（後端 `AGENTS.md` 允許），〈規則的例子〉的 29 列每一列一個案例，另外加整條線的幾種：三層都守規矩、上層後來改嚴、清單合出來的值誰都沒訂過、整條線都沒有值。HTTP 的測試每一種「型別配方向」只挑一列，驗的是「後端真的用了這個計算」。
- **每個操作至少三個測試**（AUTHZ-50）：401、403，第三個照資料的性質：控制項的內容是「別人的草稿讀不到」；區域規則和黃金規則是「旁邊區域的不在裡面、`totalSize` 也不算」。
- **職責分離和流程另外測**（AUTHZ-51）：自己核准自己、已經決定的再決定一次、狀態不對的每一條路。
- **被拒絕的操作不留副作用**（AUTHZ-52）：每一種 403、409、412、422 之後，變更、控制項、區域規則都和之前一樣。
- **資料庫這一層**用測試的輔助類別（照後端 `AGENTS.md` 放在測試的 `io.smc.compliance` package）：用模組的帳號直接查 `compliance.zone_rule` 只有範圍內的列；`compliance.zone_rule_in_sight` 多了上層的、沒有旁邊的、沒有範圍時是 0 筆；直接把 `decided_by` 寫成作者被 `CHECK` 拒絕；第二份 `proposed` 被唯一索引拒絕。
- **兩個請求同時到**：兩份變更同時送出、同一份變更同時核准兩次，各測一次，結果是一個成功、一個 409 或 412，沒有做兩次。
- **兩個存起來的數量對得起來**：一連串核准之後，控制項上的兩個數量等於表裡實際的筆數。
- **前端**用契約產生的 msw mock。`errors` 的每一種 `code` 各有一個「標在對的那一欄、顯示對的那句話」的測試；按鈕的三種狀況（沒有權限看不到、這一次不能做而停用、可以按）各測一次。
- **量一次，不當成門檻**：票 05 附「一次變更帶 50 個區域的規則」核准那一個請求多久；票 06 附 `listZoneGoldenRules` 在 300 條控制項、12,000 筆區域規則時多久。

## Out of Scope

- **檢查的內容、適用的平台。** FEAT-0013（EVAL-Q01）。這一份的控制項還不能拿去比對設備。
- **框架、條文、對應、缺口（CONTROL-C12、C13、C15）；`compliance:admin`。** FEAT-0012。
- **只觀察（CONTROL-C06）。** FEAT-0013。**試算（CONTROL-C05）。** FEAT-0014。**合規率（CONTROL-C14）。** FEAT-0015。**用檔案匯入規則（CONTROL-C07）。** FEAT-0017。
- **規則庫上「檢查了幾個、幾個不合格」（CONTROL-C01 的另一半）。** 等規則評估有結果。
- **`compliance.pub_control`、事件。** 第一個要用的元件的規格加。
- **退役之後發現、任務、例外怎麼辦（CONTROL-Q12 的後半）。** 那三個元件各自的規格。
- **例外。** 放寬被擋下時畫面只說「請走例外申請」，沒有地方可以申請；那是「例外申請與簽核」。
- **區域矩陣當成控制項的參數（CONTROL-Q02）。** 「區域矩陣與違規」。
- **內建的規則（CONTROL-Q11）。** 公司的規則在公司的環境輸入，不經過 repo。
- **讓退役的控制項恢復。** 要再用就新增一條，用新的編號。
- **兩個人核准、依嚴重度決定幾個人核准。** CONTROL-Q05 的選項 2。
- **同一個控制項同時好幾份變更在等核准。** CONTROL-Q13 的選項 2。
- **自動產生下一個編號。** CONTROL-Q03。
- **一份變更跨好幾條控制項。** CONTROL-Q13 的選項 3。
- **Portal。** 區域的負責人如果不是 Console 的使用者，要怎麼看到自己這一區的黃金規則，等 Portal 的規格。

## Further Notes

- **定案時加進 `GLOSSARY.md` 的詞**：控制項（control）、黃金規則（golden rule）、區域規則（zone rule）、參數（parameter）、方向（strictness）、變更（control change）、規則核准人（rule approver）、生效（in force）、綁（bind）。元件頁〈用詞〉已經有前兩個和「參數」「繼承」「更嚴格」。
- **狀態和轉換**照 AUTHZ-22 要寫在 `domains/compliance/`：定案時把〈變更〉的那張圖搬進元件頁的〈資料模型〉，並把那一段的表改成這一份〈資料〉寫的五張表和一個函數。
- **〈規則的例子〉是怎麼來的**：照〈參數的方向〉寫了一支小程式，表裡的每一列和整條線的幾個例子都跑過。程式沒有進 repo；後端要自己實作，並用同一張表當測試。
- **資料庫那一層驗過什麼**：`docs/measurements/2026-11-23-postgres18/d10-setup.sql`、`d10-run.sh` 和 `results/d10-run.txt`。沒有經過 Spring 和 JPA。
- **這一份新提的八題**（CONTROL-Q13 到 Q20）已經加進元件頁；`security/authorization.md` 的角色表引用了 CONTROL-Q14。
- **區域的搬移（ZONE-C03）等的就是這一份。** FEAT-0002 把搬移留到「規則有了再寫」，因為搬之前要顯示對規則的影響。這一份的算法答得出來：一個區域換了上層，哪幾條黃金規則多了、少了，哪幾個值會變得比上面寬。區域樹的下一份可以向 `compliance` 要這個答案；怎麼要（跨模組的函數或事件）在那一份定。
- **FEAT-0010 的總覽**之後會多合規的小工具（DASH-C13），那要規則評估的結果，不是這一份。
- **票的順序**：01、02、04、05、06 是後端，一張接一張；03、07 是前端，對著契約產生的 mock 可以和後端同時做；04 兩邊都有。
