# FEAT-0022 例外：申請、簽核、生效（MVP-6 的第一份）

**草稿，還不能實作（2026-11-30）。** 這份規格從元件頁 `domains/exception/exceptions.md` 寫出來。元件頁有十題擋住規格，還沒有人決定；這裡先照每一題的建議寫，下面〈先假設的答案〉列出假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

MVP-6 分三份，這是第一份：

| | 這一份 | 第二份（還沒寫） | 第三份（還沒寫） |
|---|---|---|---|
| 元件頁的編號 | EXCEPT-C01 到 C08、C14；C12 只有「寫在畫面上」那一半 | EXCEPT-C09 到 C11、C12 的「算出來的和寫的一致」、C15、C16 | 降噪規則那一頁：MUTE-C01 到 C09 |
| 功能 | EXC-02、EXC-03、EXC-04；EXC-05 的期限上限；EXC-08 的紀錄 | EXC-05 的到期和續期；EXC-07；EXC-08 的「結果不改寫、旁邊標出來」 | EXC-01 |
| 內容 | 申請；五種類型、五種範圍；送出前看得到會蓋住什麼；照政策一關一關簽，不能簽自己的；生效時把蓋住的發現標成「有例外」，核准之後才符合的也接進來；每一步的紀錄 | 到期、續期、撤銷、問題修好了自動結束；快到期；任務怎麼跟著動；計入例外的合規率；結果、違規和任務上標「有例外」；小工具 | 依條件把發現藏起來：不用簽核，不改任何數字 |
| 擋住它的 | 元件頁的題目；發現和事件（FEAT-0005）、角色（FEAT-0004）、發現變成任務（FEAT-0016）、違規（FEAT-0020） | 這一份 | 這一份寫回發現的入口 |

這一份做完，MVP-6 的出場條件驗得到三條裡的這幾段：① 申請到核准、自己核准會被擋下（票 04 的 AC-0022-35、AC-0022-39，票 05 的 AC-0022-47）；② 五種範圍（票 03 的 AC-0022-23 到 AC-0022-27）；⑤ 申請、核准、修改都有紀錄（票 06 的 AC-0022-65、AC-0022-66）。①的到期、③、④是第二份。

這是 `exception` 模組的第一份規格。這一份疊在 smc-docs #69 上面。

**FEAT-0023 寫的時候把上面的「第二份」拆成兩份**：FEAT-0023 是例外怎麼結束（到期、撤銷、申請人自己結束、問題都修好了）、續期、快到期和總覽的小工具；任務怎麼跟著動、計入例外的合規率、結果和違規上標「有例外」是再下一份；降噪變成第四份。下面寫「第二份」的地方照這個分法看。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| EXCEPT-Q01 每一種類型對數字的影響 | 選項 1：誤判「不算這一筆」、補償控制「當作合格」、其餘三種「仍然不合格」；分數那一欄照同一題先放著。這一份只做兩件：把效果列在畫面上，生效時把「對合規率的效果」寫到發現上。拿它算數字是第二份（合規率）和 MVP-7（分數）。效果是內建的資料，先不能改 | `exception.kind_effect`；`ExceptionKind` |
| EXCEPT-Q02 範圍是當下那幾筆，還是之後符合的也算 | 選項 1：一筆發現、一台資產是指名的；一個區域、一對區域、整條控制項是條件，核准之後才符合的也蓋住，每一筆記下是後來才進來的。條件式的多一關 | 〈對什麼、蓋住什麼〉〈生效〉；選 2 時拿掉 `exception.coverage` 那個訂閱者 |
| EXCEPT-Q03 整個框架的範圍 | 選項 1：不做 | |
| EXCEPT-Q04 誰核准、幾關 | 選項 1，層級寫在政策裡：每一級嚴重度列出依序核准的群組。內建的預設沒有群組（一關，有核准權限的人都可以簽），因為群組是公司的 | 〈政策〉；政策是資料，改它不用改契約 |
| EXCEPT-Q05 期限的上限 | 選項 1。數字先填：重大 90 天、其餘 180 天；哪些區域要更短，由公司自己加區域的政策。申請的日期超過上限：沒有另外要求時核准後縮短到上限；要求了就多一關 | 預設的政策 |
| EXCEPT-Q06、Q07、Q11 到期、續期、提醒 | 第二份。這一份的政策已經有「最多續期幾次」那一欄，還沒有東西用它 | |
| EXCEPT-Q08 誰可以申請 | 選項 1：處理任務的人和資安人員都可以，在 Console | `security/authorization.md`〈內建的角色〉 |
| EXCEPT-Q09 核准的人的限制 | 選項 1 的三個條件，加這一份補的一條：同一次送出裡一個人只決定一關（EXCEPT-Q22） | 〈流程〉 |
| EXCEPT-Q10 附件 | 選項 2：不收檔案。可以附最多 10 個連結（`https`），指到放在別處的文件或單號。物件儲存和收檔案的規則都還沒有 | 選 1 時多三個操作和一張表，並先寫安全基線 |
| EXCEPT-Q12 核准時再驗證一次身分 | 選項 1：不做 | |
| EXCEPT-Q13 誤判之後規則要不要修 | 不在這一份。清單可以只看誤判的那一種 | |
| EXCEPT-Q14 一張例外能蓋幾條規則（新題目） | 選項 1：一張只對一條控制項，或只對區域矩陣 | `ExceptionSubjectInput`；選 2 時範圍要能列好幾條控制項 |
| EXCEPT-Q15 一對區域的例外要不要寫明服務（新題目） | 選項 1：可以寫；不寫就是那一對之間超出的全部 | `ExceptionScopeInput.services` |
| EXCEPT-Q16 誰核准、誰改政策（新題目） | 多一個內建的角色「例外核准人」，加掛在別的角色上；政策由平台管理者和規則核准人改 | `security/authorization.md`〈內建的角色〉 |
| EXCEPT-Q17 沒有資料範圍的人怎麼申請（新題目） | 選項 1：派給他群組的任務裡的發現，他可以指名申請 | 〈誰說得出什麼〉；選 2 時拿掉 `FindingAccessSource` |
| EXCEPT-Q18 對整條控制項的例外（新題目） | 選項 1：申請的人和核准的人都要有全部區域；有 `exception:read` 的人都看得到這張申請和它蓋住的總筆數，是哪幾筆仍然照資料範圍 | 〈誰看得到什麼〉 |
| EXCEPT-Q19 沒蓋到東西、蓋太多（新題目） | 送出時至少要蓋住一筆還在的發現；最多 5,000 筆 | 兩個檢查和一個設定值 |
| EXCEPT-Q20 一筆發現同時被兩張蓋住（新題目） | 選項 1：照效果比較強的那一張；一樣強照先核准的 | 〈生效〉 |
| EXCEPT-Q21 期限從哪一天算、最遠到哪裡（新題目） | 從核准那一天算；不管誰核准，申請的日期最遠到 730 天後 | 〈政策〉 |
| EXCEPT-Q22 一個人能不能簽同一張的兩關（新題目） | 選項 1：不能 | 〈流程〉 |
| TASK-Q01、TASK-Q17 處理任務的人看得到多少 | 他沒有資料範圍。在例外上他看得到的和在任務上一樣：發現的標題、設備、嚴重度 | |
| MODEL-Q12 給人講的編號 | `EX-` 加年份加流水號，和任務同一個寫法 | AC-0022-33 |
| MODEL-Q09 事件 | `exception` 自己先不發事件：還沒有人要收（通知是 P2）。`core` 多一個「處置變了」，因為寫處置的入口在這一份，第一批訂閱者在第二份 | `domains/core/events.md` |
| DASH-Q16 一天從哪裡切 | UTC 的日期。申請到哪一天、核准到哪一天都是日期，到那一天結束為止 | 那一題改了這裡跟著改 |
| AUDIT-Q03 哪些資料算敏感 | 例外的內容和它蓋住的發現都算：讀清單、讀一張、讀蓋住的發現、試算都記讀取 | 契約上標 `x-smc-read-audit` 的四個操作 |
| MATRIX-Q23 違規放哪裡 | 違規的發現在 `connectivity` 登記。例外接的是發現，所以控制項的和矩陣的都接得到 | |

### 和元件頁不一樣的地方

1. **一張例外只對一條規則、只有一種範圍。** 元件頁的 `scope_item` 一張可以有好幾列，每一列各寫對什麼、在哪裡。這一份：一張申請有一個依據（一條控制項，或區域矩陣）和一個範圍；指名的發現和資產各放一張小表。理由、補償、剩餘風險都是對一條規則寫的，核准的人看的也是「這條規則、這些地方」（EXCEPT-Q14）。
2. **效果寫在發現上，不給 `compliance` 讀 `exception` 的表。** 元件頁〈需要與提供〉讓合規率去讀 `exception.pub_coverage`。但 `exception` 要讀 `connectivity`（一對區域的例外），`connectivity` 要讀 `compliance`，再讓 `compliance` 讀 `exception` 就繞成一圈。所以例外生效時把「對合規率的效果」跟著處置寫到 `core.finding`；`compliance` 讀的是 `core.pub_finding`。
3. **核准之後才符合的發現，這一份就接。** 範圍是什麼意思要在同一份講完。到期、續期、撤銷、自動結束在第二份。
4. **沒有附件的表**（EXCEPT-Q10 的選項 2），多一欄 `references`。
5. **`approval_step` 多三欄**：第幾次送出、為什麼有這一關、申請人（給資料庫的 `CHECK` 用）。
6. **沒有 `owner_unit`。** 負責單位是資產上的欄位；一張例外可以蓋好幾台。要照單位統計時由第二份從蓋住的資產算。
7. **沒有 `pauses_due`、`renewal_of`、`renewal_count`。** 跟著第二份加。
8. **核准的權限多一個角色。** 元件頁只寫了四個權限；`security/authorization.md` 原本就寫「核准例外的角色等例外的規格加」。

### 慣例沒寫到、草稿先這樣寫的

- **日期。** `requestedUntil`、`approvedUntil`、`plannedFixDate` 是日期，不是時刻（`format: date`，和 FEAT-0013 的 `observeUntil` 同一種寫法）。一天照 DASH-Q16；「到那一天」是到那一天結束為止。
- **簽核的動作各有一個路徑**：`…/approval`、`…/return`、`…/rejection`、`…/escalation`，和 FEAT-0011 的寫法一樣，都帶 `If-Match`。改派是 `…/approval-steps/{level}/reassignment`。
- **試算用 POST**（`previewExceptionRequest`）：內容放不進 query。說明開頭寫明不建立資源（同 FEAT-0013 的 `tryControlCheck`）。
- **在請求裡用系統身分讀一次**：見〈誰說得出什麼〉。AUTHZ-17 寫的是背景工作；這裡是請求中的一小段，先由別的模組作保才讀。

## Problem Statement

規則只能更嚴格。真的做不到的時候（設備太舊、廠商沒有修補、要等歲修、判斷本身是錯的），現在的做法是在信件或會議裡說一聲，然後那一筆不合格就一直掛著：沒有人知道它是「同意先不處理」還是「沒人管」，同意到什麼時候、誰同意的、有沒有別的東西在擋。稽核問起來，要回頭翻信。

SMC 把這件事變成一張有範圍、有期限、由申請人以外的人核准的例外（`AGENTS.md` 底線 4）。這一份做的是它的前半：怎麼申請、誰來簽、簽完之後哪些發現算是「有例外蓋著」。

## Solution

- **申請。** 處理的人或資安人員從一筆發現、一張任務、一條控制項或一筆違規開始：選類型、寫理由、補償控制、剩餘風險、要到哪一天。可以先存草稿。
- **五種類型**：補償控制、風險接受、等待維護、無修補、誤判。每一種要多填的東西不同，對合規率的效果也不同，畫面上寫明。
- **範圍**：指名幾筆發現、指名幾台資產，或一個條件（一個區域、一對區域、整條控制項）。送出前看得到現在會蓋住幾筆、是哪些，要誰核准、最長到哪一天。
- **簽核照政策。** 政策依區域和嚴重度寫：最長幾天、哪些群組依序核准、往上送給誰。申請人不能簽自己的；同一個人不能簽兩關。核准的人可以核准、退回補件、駁回或往上送。
- **生效。** 最後一關核准的那一刻，蓋住的發現標成「有例外」，連到這一張；結果本身不改。條件式的範圍，之後才符合的發現也會被蓋住，而且每一筆都看得出是後來才進來的。
- **每一步都有紀錄**：誰在什麼時候送出、補件、核准、退回、往上送、改派，意見是什麼。

## User Stories

1. 身為處理任務的人，我想要從任務裡的發現申請例外：選類型、寫理由和補償、選要到哪一天。（EXCEPT-C01）
2. 身為申請的人，我想要先存草稿，資料齊了再送。（EXCEPT-C01）
3. 身為申請的人，我想要每一種類型告訴我要多填什麼、它會不會讓合規率變好看。（EXCEPT-C02、C12）
4. 身為申請的人，我想要選範圍：這幾筆發現、這幾台設備、這個區域、這一對區域，或整條控制項。（EXCEPT-C03）
5. 身為申請的人，我想要對一對區域申請時可以寫明只要哪幾個服務，這樣核准的不是「這兩區之間什麼都可以」。（EXCEPT-C03）
6. 身為申請的人和核准的人，我想要送出前和核准前都看得到這個範圍現在蓋住幾筆發現、是哪些。（EXCEPT-C04）
7. 身為申請的人，我想要送出前就知道要誰核准、最長可以到哪一天；我申請的日期超過上限時，畫面寫明會被縮短到哪一天，或要多一關。（EXCEPT-C05、C08）
8. 身為資安主管，我想要依區域和嚴重度訂政策：最長幾天、哪些群組依序核准、往上送給誰。（EXCEPT-C05、C08）
9. 身為資安主管，我想要申請人核准不了自己的申請，而且這不是靠畫面把按鈕藏起來。（EXCEPT-C06）
10. 身為核准的人，我想要看到等我審核的清單，等最久的在最上面。（EXCEPT-C05）
11. 身為核准的人，我想要核准、退回補件、駁回，或往上送；退回和駁回一定要寫原因。（EXCEPT-C07）
12. 身為申請的人，我想要被退回之後改完再送，或自己收回。（EXCEPT-C07）
13. 身為資安主管，我想要一關的群組沒有人能簽的時候，可以改派給別的群組，改派有紀錄。（EXCEPT-C07）
14. 身為資安人員，我想要條件式的例外核准之後又多蓋住幾筆時看得出來：多了幾筆、是哪些、什麼時候進來的。（EXCEPT-C03、C04）
15. 身為稽核人員，我想要每一張例外的每一步都有紀錄，讀過例外也有紀錄。（EXCEPT-C14）
16. 身為稽核人員，我想要例外不改寫發現和評估結果：發現還在、結果還是不合格，只是多了一個標記連到那一張例外。（EXCEPT-C14；C15 的畫面在第二份）

## Implementation Decisions

### 模組和契約

- 都在 `exception` 模組，契約的 tag 是 `exception`：這是它的第一批操作。這個 PR 加了十九個操作（共 219 個）。
- 新增四個權限：`exception:read`、`exception:write`、`exception:approve`、`exception:admin`，都在原本的四種動作裡。多一個內建的角色「例外核准人」（`exception-approver`）。哪個角色拿到哪個，已經加進 `security/authorization.md`。
- 種類代碼多兩個：`exception-request`（有自己的頁面）、`exception-policy`。
- `exception` 這一份依賴 `core` 和 `connectivity`。它不直接讀 `compliance`：控制項的編號和名稱用 FEAT-0016 的 `FindingSubjectSource` 問。`domains/modules.md` 那一列已經改。
- `core` 的事件多一個：`smc.core.finding-disposition-changed`（`domains/core/events.md`）。

### 操作

| 操作 | 方法和路徑 | 權限 | 另外的規則 | 讀取紀錄 |
|---|---|---|---|---|
| `listExceptionRequests` | `GET /api/v1/exception-requests` | `exception:read` | 〈誰看得到什麼〉；別人的草稿不在裡面 | 記，每一張 |
| `createExceptionRequest` | `POST /api/v1/exception-requests` | `exception:write` | 列的東西要是自己說得出的 | |
| `getExceptionRequest` | `GET …/{requestId}` | `exception:read` | 看不到的、別人的草稿是 404 | 記 |
| `replaceExceptionRequest` | `PUT …/{requestId}` | `exception:write` | 只有申請人；只有草稿和被退回的 | |
| `deleteExceptionRequest` | `DELETE …/{requestId}` | `exception:write` | 只有申請人；只有沒送出過的草稿 | |
| `submitExceptionRequest` | `POST …/{requestId}/submission` | `exception:write` | 只有申請人 | |
| `withdrawExceptionRequest` | `POST …/{requestId}/withdrawal` | `exception:write` | 只有申請人；在等或被退回的 | |
| `approveExceptionRequest` | `POST …/{requestId}/approval` | `exception:approve` | 〈流程〉的五個條件 | |
| `returnExceptionRequest` | `POST …/{requestId}/return` | `exception:approve` | 同上；一定要寫意見 | |
| `rejectExceptionRequest` | `POST …/{requestId}/rejection` | `exception:approve` | 同上；一定要寫意見 | |
| `escalateExceptionRequest` | `POST …/{requestId}/escalation` | `exception:approve` | 同上；一定要寫意見 | |
| `reassignExceptionApprovalStep` | `POST …/{requestId}/approval-steps/{level}/reassignment` | `exception:admin` | 那張例外要是自己看得到的 | |
| `listExceptionCoverage` | `GET …/{requestId}/coverage` | `exception:read` | 只列自己看得到的發現 | 記，每一筆發現 |
| `previewExceptionRequest` | `POST /api/v1/exception-request-previews` | `exception:write` | 不建立資源 | 記，回的每一筆發現 |
| `listExceptionKinds` | `GET /api/v1/exception-kinds` | `exception:read` | | 不記 |
| `listExceptionPolicies` | `GET /api/v1/exception-policies` | `exception:read` | 預設的、範圍內區域的、上層區域的 | 不記 |
| `createExceptionPolicy` | `POST /api/v1/exception-policies` | `exception:admin` | 那個區域要在範圍內 | |
| `replaceExceptionPolicy` | `PUT /api/v1/exception-policies/{policyId}` | `exception:admin` | 區域的政策要那個區域在範圍內 | |
| `deleteExceptionPolicy` | `DELETE /api/v1/exception-policies/{policyId}` | `exception:admin` | 同上；預設的不能刪 | |

- 十三個改變狀態的操作都留稽核紀錄。除了 `create` 的兩個，都帶 `If-Match`。
- `listExceptionRequests` 收 API-39 的三個條件（`withinZoneId`、環境、雲端供應商），跟頂部列的環境範圍。對整條控制項的例外沒有區域：帶了這三個條件的任何一個時，它們不在結果裡。

### 例子

驗收條件用這一組。區域和設備是 FEAT-0015、FEAT-0020 的同一組：對外服務區；內網 › 辦公室 › 台北、新竹；內網 › 機房。今天是 2026-12-01。

還在的發現：

| 發現 | 種類 | 依據 | 設備 | 區域 | 嚴重度 | 另外 |
|---|---|---|---|---|---|---|
| F1 | 合規 | 控制項 GR-CFG-001 | sw-02 | 台北 | 高 | |
| F2 | 合規 | 控制項 GR-ACL-001 | sw-03 | 新竹 | 重大 | |
| F3 | 合規 | 控制項 GR-FW-001 | fw-01 | 辦公室 | 高 | |
| V1 | 連線 | 區域矩陣 | fw-edge-01 | 機房 | 高 | 位置新竹 → 機房，超出 tcp/3389（`r-105`） |
| V2 | 連線 | 區域矩陣 | fw-edge-01 | 對外服務區 | 高 | 位置外面 → 對外服務區，超出 tcp/8443（`r-108`） |
| V3 | 連線 | 區域矩陣 | fw-edge-01 | 台北 | 高 | 位置外面 → 台北，超出 tcp/22（`r-109`） |

政策：

| 區域 | 嚴重度 | 最長 | 依序核准的群組 | 往上送給 |
|---|---|---|---|---|
| 預設 | 重大 | 90 天 | （沒有：一關，有核准權限的人都可以） | （沒有） |
| 預設 | 高、中、低 | 各 180 天 | （沒有） | （沒有） |
| 對外服務區 | 高 | 90 天 | `sec-managers` | `ciso-office` |
| 辦公室 | 重大 | 60 天 | `sec-managers`、`ciso-office` | `ciso-office` |

七張申請，照〈對什麼、蓋住什麼〉〈政策〉算出來的：

| 申請 | 類型 | 依據 | 範圍 | 申請到 | 歸在 | 蓋住 | 嚴重度 | 上限 | 關卡 |
|---|---|---|---|---|---|---|---|---|---|
| 甲 | 補償控制 | GR-CFG-001 | 發現 F1 | 2027-03-01 | 台北 | F1 | 高 | 180 天（到 2027-05-30） | 一關，沒有群組 |
| 乙 | 風險接受 | GR-ACL-001 | 區域：辦公室 | 2027-03-31 | 辦公室 | F2 | 重大 | 60 天（到 2027-01-30）：超過，會縮短 | `sec-managers`、`ciso-office`，再一關 `ciso-office`（條件式） |
| 丙 | 等待維護 | 區域矩陣 | 一對：新竹 → 機房，tcp/3389 | 2027-01-15 | 機房 | V1 | 高 | 180 天 | 一關沒有群組，再一關沒有群組（條件式） |
| 丁 | 誤判 | GR-FW-001 | 資產 fw-01 | 2027-05-30 | 辦公室 | F3 | 高 | 180 天 | 一關，沒有群組 |
| 戊 | 無修補 | GR-CFG-001 | 整條控制項 | 2027-05-30 | （沒有） | F1 | 高 | 180 天 | 一關沒有群組，再一關沒有群組（條件式） |
| 己 | 風險接受 | 區域矩陣 | 一對：外面 → 對外服務區 | 2027-02-01 | 對外服務區 | V2 | 高 | 90 天（到 2027-03-01） | `sec-managers`，再一關 `ciso-office`（條件式） |
| 庚 | 補償控制 | 區域矩陣 | 發現 V1、V3 | 2027-02-01 | 內網 | V1、V3 | 高 | 180 天 | 一關，沒有群組 |

- 乙申請時另外要求「超過上限」：關卡一樣是三關，最後一關的原因多一個「超過上限」，核准後到 2027-03-31。沒有要求、12 月 5 日核准：到 2027-02-03（核准那天起 60 天）。
- 丁在 12 月 10 日核准：到 2027-05-30。申請的日期比「核准那天起 180 天」（2027-06-08）早，照申請的。
- 之後 sw-01 也不合 GR-CFG-001，多一筆發現 F4（台北）：戊蓋住它（整條控制項），甲不蓋（甲只指名 F1）。對 GR-CFG-001 範圍是辦公室的例外會蓋住 F4，範圍是新竹的不會。
- 甲和戊都生效時，F1 同時被兩張蓋住：照甲（補償控制當作合格，比無修補的「仍然不合格」強），不管哪一張先核准。F4 只有戊。

一對區域的範圍蓋住哪幾筆違規：

| 來源 → 目的 | 服務 | 蓋住 |
|---|---|---|
| 新竹 → 機房 | tcp/3389 | V1 |
| 新竹 → 機房 | tcp/22 | （沒有：V1 超出的是 tcp/3389） |
| 新竹 → 機房 | （不寫） | V1 |
| 辦公室 → 內網 | tcp/3000-4000 | V1（新竹在辦公室底下、機房在內網底下，tcp/3389 在這一段裡面） |
| 台北 → 機房 | （不寫） | （沒有） |
| 外面 → 內網 | （不寫），或 tcp/22 | V3 |
| 外面 → 對外服務區 | tcp/8000-8442 和 tcp/8443 | V2 |
| 內網 → 外面 | （不寫） | （沒有） |

### 類型

內建的資料，由 migration 放；`listExceptionKinds` 原樣回。

| 類型 | 除了每一張都要的，還要填 | 對計入例外的合規率 | 對分數 |
|---|---|---|---|
| `compensating` 補償控制 | 至少一條補償控制；剩餘風險 | `compliant` 當作合格 | `residual` 照剩餘風險算 |
| `risk-accepted` 風險接受 | 剩餘風險 | `none` 仍然不合格 | `none` |
| `maintenance` 等待維護 | 預定修的那一天，不晚於申請到的那一天 | `none` | `none` |
| `no-fix` 無修補 | 剩餘風險 | `none` | `none` |
| `false-positive` 誤判 | （理由寫為什麼是錯的） | `excluded` 不算這一筆 | `excluded` |

- 每一張都要的：標題、類型、依據、範圍、理由、申請到哪一天。
- 政策寫「一定要有補償控制」時，誤判以外的每一種都要至少一條。
- 少了要填的東西，草稿存得起來，送出時才擋。
- 這一份沒有改效果的操作。效果會在生效時寫到發現上；讓它可以改，要一起做「改了之後把蓋住的發現重寫一遍」，等真的有人要改再做。
- 「對分數」那一欄由 FEAT-0031 的草稿第一次拿來算：生效時它和申請上的剩餘風險一起，跟著處置寫到發現上（寫處置的入口多收兩個值）。

### 對什麼、蓋住什麼

**依據**（`subject`）是一條控制項或區域矩陣。**範圍**（`scope`）說依據的發現裡蓋住哪些：

| 範圍 | 可以配的依據 | 蓋住的發現 | 指名還是條件 |
|---|---|---|---|
| `finding` | 兩種都可以 | 列出來的那幾筆（1 到 200 筆）。每一筆的依據都要是這張申請的依據 | 指名 |
| `asset` | 控制項 | 這條控制項在列出來的那幾台資產（1 到 200 台）上的發現 | 指名：一台設備對一條控制項最多一筆 |
| `zone` | 控制項 | 這條控制項在這個區域和它底下每個區域的發現 | 條件 |
| `zone-pair` | 區域矩陣 | 位置的來源在申請的來源裡面、位置的目的在申請的目的裡面的違規；寫了服務時，還要違規超出的服務全部落在寫的服務裡面 | 條件 |
| `control` | 控制項 | 這條控制項的每一筆發現 | 條件 |

- 配不起來的（矩陣配 `asset`、`zone`、`control`，控制項配 `zone-pair`）被拒絕。矩陣不給整張、不給一個區域：那等於「這裡的違規都不用管」，要的話請改矩陣。
- 「在裡面」：端點是一個區域時，位置是它或它底下的區域；端點是「外面」時，位置也要是「外面」。看的是違規的**位置**（FEAT-0020：規則實際碰到的地方），不是它違反的那一格訂在哪一層。
- 服務的寫法和矩陣的格子一樣（`NetworkServiceInput`），最多 20 段；整理和「落在裡面」用 `connectivity` 的同一段計算。違規是「全部的服務」（`isAnyService`）時，寫了服務的例外蓋不住它。
- 發現換了區域、換了資產（設備搬了、整併了），照新的值重新看它符不符合。
- 區域自己換了上層（FEAT-0037 的草稿）：發現的區域沒有變，但「在不在那個區域底下」變了。那一份的訂閱者 `exception.zone-moves` 把搬過去的區域裡的發現（和位置在那裡的違規）一批一批交給〈生效〉裡「核准之後才符合的」那一段重看：現在符合的補上、不再符合的結束、重新算處置。那一段不用改，但要能被它呼叫。那一份另外請這裡實作 `core` 公開的介面 `ZoneMoveImpactSource`（搬之前數：哪幾張例外不再蓋、開始蓋，各碰到幾筆；哪幾列政策不一樣）。在那一份的票 04、06 做，驗它們的是 AC-0037-38 到 AC-0037-44、AC-0037-66 到 AC-0037-71。
- 範圍不看發現是不是還在：已解決的發現又出現時，還在生效的例外照樣蓋住它。
- FEAT-0040 的草稿（設備規則的檢查）：那種控制項在一台設備上可以有好幾筆發現，一條不符合的規則一筆。`asset` 蓋的是這條控制項在那幾台設備上的每一筆，之後才多出來的也算；所以依據是這種控制項時，`asset` 是條件，不是指名，照條件式的規矩（多一關、後來才進來的每一筆記下來）。只想蓋住其中幾條規則，用 `finding`。

**歸在哪個區域**（`zoneId`，決定誰看得到、用哪一條政策）：

| 範圍 | 歸在 |
|---|---|
| `finding`、`asset` | 列出來的發現（資產）所在區域共同的最近上層。只有一筆時就是它的區域。沒有共同的上層（分在兩棵樹）被拒絕：請分成兩張 |
| `zone` | 那個區域 |
| `zone-pair` | 目的那一端的區域；目的是「外面」時是來源那一端。兩端都是「外面」被拒絕 |
| `control` | 沒有。不受區域管轄，另外的規則見〈誰看得到什麼〉 |

**嚴重度**是送出時蓋住的、還在的發現裡最嚴重的那一級。每一筆的嚴重度照 FEAT-0016 的算法：`scoring` 算過就用它的，沒有就用來源給的，都沒有當成低。

**送出時**至少要蓋住一筆還在的發現，最多 5,000 筆（設定值 `smc.exception.max-covered-findings`）。蓋不到東西的申請沒有嚴重度，也沒有東西可以審；蓋超過五千筆的不是例外，是規則該改了。生效之後條件式的範圍長超過這個數字不擋，但每一筆都記著是後來才進來的。

### 誰說得出什麼

申請列的東西要是申請的人看得到的；看不到的和不存在的回同一個錯（AUTHZ-13）。

| 列的是 | 要成立的 |
|---|---|
| 發現 | 它的區域在資料範圍內；或有模組替他作保（下面） |
| 資產、`zone` 的區域 | 在資料範圍內 |
| `zone-pair` | 決定歸屬的那一端在資料範圍內；另一端只要存在。另一端的名稱和代碼會顯示在申請上 |
| `control` | 資料範圍包含每一個最上層的區域（內建的「未分區」不算；它裡面的發現照樣被蓋住，只有看得到「未分區」的人列得出來） |

**處理任務的人沒有資料範圍**（TASK-Q01）。他說得出的發現，是派給他的群組、還沒結束的任務裡的那幾筆：和 FEAT-0016「看一張看得到的任務裡的發現」同一條規則。

- `exception` 不能讀 `workflow`（相依的方向是反的）。所以 `core` 公開的型別多一個介面（暫名 `FindingAccessSource`，和 `MetricSource`、`FindingSubjectSource` 同一種做法）：給一個人和他的群組、一批發現的識別碼，回「我替他作保的那幾筆和它們的區域」。`workflow` 實作一個。
- 問的時候不在 `exception` 的交易裡：一個交易只有一個模組的身分，`workflow` 要用自己的帳號讀自己的表。
- 作保的那幾筆不在他的 `app.zones` 裡，`core.pub_finding` 不會給他。`exception` 確認過之後，用系統身分、只給那幾筆所在的區域去讀它們的共同欄位。這是這個模組唯一一個在請求中換身分讀的地方；沒有被作保的發現一筆都不能從這條路讀到，有測試。
- 這條路只給 `finding` 的範圍。他申請不了資產、區域、一對區域和整條控制項的例外。
- 作保看的是申請和送出的那一刻。之後任務改派給別的群組，他已經送出的申請還是他的。

### 政策

一列政策是「一個區域（或預設）、一級嚴重度」：最長幾天（`maxDays`）、依序核准的群組（`approverGroupRefs`，最多三個）、往上送給誰（`escalationGroupRef`）、是不是一定要有補償控制、最多續期幾次。預設的四列由 migration 放，不能刪：重大 90 天，高、中、低各 180 天，都沒有群組、不強制補償控制、最多續期 2 次（續期在第二份才用到）。

**一張申請用哪一列**：從它歸屬的區域往上找，第一個對這一級嚴重度有訂的區域；都沒有就用預設的。對整條控制項的申請用預設的。

- **關卡**照找到的那一列。
- **上限的天數**是這一路上每一列（找到的那一列、它上面每個有訂的區域、預設）裡最短的。存一列的時候，天數比上面給的長會被擋下；上面後來改短了，下面那一列不改寫，算的時候照短的，`effectiveMaxDays` 寫出實際的天數。
- 例子：新竹的重大申請用辦公室那一列（60 天、兩關）。之後內網訂了重大 30 天：關卡還是辦公室的兩關，上限變成 30 天。

**關卡怎麼排**（送出時定下來，存在申請上）：

1. 政策列的每個群組一關，照順序。沒有列群組時是一關、不指定群組：有 `exception:approve`、區域在範圍內的人都可以簽。
2. 再加一關，如果下面任何一條成立；原因寫在那一關上：
   - `conditional-scope`：範圍是條件。
   - `beyond-limit`：申請的日期超過上限，而且申請人要求照申請的日期（`isBeyondLimitRequested`）。
3. 加的那一關給政策的「往上送給誰」；政策沒寫就不指定群組。因為一個人只能簽一關，不指定群組的兩關也一定是兩個人。

**期限**：

- 申請到哪一天（`requestedUntil`）要在今天之後，最遠到 730 天後（設定值 `smc.exception.max-days-ahead`）。
- 送出時把上限的天數存在申請上（`limitDays`），並記下申請的日期有沒有超過「今天加上限」（`isBeyondLimit`）。
- 核准到哪一天（`approvedUntil`）在最後一關核准時算：要求了超過上限、而且那一關是因為它加的，就是申請的日期；否則是「申請的日期」和「核准那一天加上限的天數」裡早的那一個。
- 政策之後改了，已經送出的申請關卡和天數不變；被退回、重新送出時照新的重排。

群組用身分提供者給的那個字認（FEAT-0004），SMC 驗不了它存不存在。打錯了，那一關就沒有人簽得了：清單上看得出等了幾天，由有 `exception:admin` 的人改派。

### 流程

| 從 | 動作 | 誰 | 到 |
|---|---|---|---|
| | `createExceptionRequest` | 有 `exception:write` 的人 | `draft` |
| `draft`、`returned` | `replaceExceptionRequest` | 申請人 | 不變 |
| `draft` | `deleteExceptionRequest` | 申請人 | 刪掉，不留 |
| `draft`、`returned` | `submitExceptionRequest` | 申請人 | `pending`，第一關打開 |
| `pending`、`returned` | `withdrawExceptionRequest` | 申請人 | `withdrawn` |
| `pending` | `approveExceptionRequest`，後面還有關 | 這一關的人 | `pending`，下一關打開 |
| `pending` | `approveExceptionRequest`，最後一關 | 這一關的人 | `active`（〈生效〉） |
| `pending` | `returnExceptionRequest` | 這一關的人 | `returned` |
| `pending` | `rejectExceptionRequest` | 這一關的人 | `rejected` |
| `pending` | `escalateExceptionRequest` | 這一關的人 | `pending`，下一關打開，或新加一關 |
| `active` | 到期、撤銷、問題都修好了 | 第二份 | `expired`、`revoked`、`closed` |

`rejected`、`withdrawn` 之後什麼都不能做；要再申請就開新的一張（畫面有「複製成新的申請」）。

**送出**做這幾件事，在同一個交易裡：

1. 照〈規則和錯誤碼〉把內容再檢查一次，包含只有送出才檢查的那幾條。
2. 重新算歸屬的區域、現在蓋住哪些、嚴重度。
3. 找政策，排關卡，存下上限的天數。這是第幾次送出（`round`）加一；前幾次的關卡留著，`steps` 只給最後一次的。
4. 第一次送出時給編號：`EX-`、送出那一刻的年份（UTC）、流水號至少四位，像 `EX-2026-0145`。流水號是一個不回頭的序號，不照年份歸零，中間可能跳號（和任務的 `TK-` 同一個做法）。
5. 第一關變成 `pending`，其餘是 `waiting`。

**這一關的人**要同時符合：

1. 有 `exception:approve`。
2. 這張例外歸屬的區域在他的資料範圍內；對整條控制項的，他的資料範圍要包含每一個最上層的區域（「未分區」不算）。
3. 不是申請人（AUTHZ-20）。
4. 這一次送出裡，沒有決定過前面任何一關。核准和往上送都算決定。
5. 這一關指定了群組時，他在那個群組裡（看這個請求的群組，`app.groups`）。

`canDecide` 和 `isAwaitingMe` 看的是第 2 到 5 條加上「狀態是 `pending`」；第 1 條畫面從「我是誰」知道。

**四個決定**：

- **核准**：這一關變成 `approved`。意見可以不寫。申請到的那一天不在今天之後時擋下（放太久了：請退回，讓申請人改日期）。
- **退回**：這一關變成 `returned`，申請變成 `returned`。申請人可以改內容再送出，關卡從頭來。
- **駁回**：這一關變成 `rejected`，申請變成 `rejected`。
- **往上送**：這一關變成 `escalated`。後面還有關時，下一關打開。它是最後一關時，加一關給政策的「往上送給誰」，原因是 `escalated`；政策沒寫往上送給誰就擋下。加出來的那一關不能再往上送。

**改派**（`reassignExceptionApprovalStep`）：把還沒決定的一關（`pending` 或 `waiting`）換成另一個群組，或拿掉群組。一定要寫為什麼。改派的人不用是這一關的人，但要看得到這張例外；他改派不等於他可以簽。

**檢查的順序**。好幾個拒絕的理由同時成立時，回前面的那一個（和 FEAT-0011 同一個排法：「誰可以做」在「東西現在是什麼狀態」前面）：

1. 平台先回的：401、403 `auth.forbidden`、400、428。
2. 404：例外不存在、看不到，或是別人的草稿。
3. 403：不是申請人；是申請人卻要決定；對整條控制項的而資料範圍不是全部；這一次送出裡決定過前面的關；不在這一關的群組裡。
4. 412。
5. 409：狀態不對；申請到的那一天已經過了；不能再往上送、沒有往上送的群組；要改派的那一關已經決定了。
6. 422：內容不合規則。

### 生效

最後一關核准時，在同一個交易裡：

1. 算 `approvedUntil`，狀態變成 `active`，記下 `decidedAt`。
2. 照範圍找出現在還在、符合的發現，各寫一列 `exception.coverage`：哪一張、哪一筆、什麼時候開始、`is_after_approval` 是 false。
3. 替這幾筆發現各算一次「照哪一張」（下面），透過 `core` 的入口寫回發現。
4. 歷程多一筆 `took-effect`，稽核紀錄一筆。

**一筆發現照哪一張**：蓋住它、而且生效中的例外裡，

1. 對合規率的效果最強的：`excluded` 最強，再來 `compliant`，再來 `none`；
2. 一樣強時，先核准的；
3. 還是一樣時，編號小的。

那筆發現的 `disposition` 是 `excepted`，`disposition_ref` 是那一張的識別碼，`rate_effect` 是那一張的類型對合規率的效果。沒有任何一張蓋住它時：原本是 `excepted` 的改回 `none`，兩欄清掉；原本是 `muted`（降噪）的不動。FEAT-0025 的草稿把這一段補完：沒有例外、有生效中的降噪規則蓋著時是 `muted`，都沒有才是 `none`。

**寫回發現**用 `core` 新的入口（FEAT-0005 留的位置）：一批「發現、處置、照哪一張、效果」。值沒有變的不寫；有變的 `version` 加一，各發一個 `smc.core.finding-disposition-changed`。這個入口只授權給 `exception` 的帳號，寫不到別的欄位。**它不動發現的狀態，也不動任何評估結果或違規**：發現還在，結果還是不合格。

**核准之後才符合的**。訂閱者 `exception.coverage` 訂發現的三個事件（登記、又出現、內容變了）。和 FEAT-0016 的訂閱者一樣，它不照事件的內容做事：收到就回頭讀 `core.pub_finding` 現在怎麼說（一對區域的再讀違規的位置），然後：

- 找出生效中、範圍符合這筆發現的每一張。還沒有 `coverage` 的補一列，`is_after_approval` 是 true；已經有的不動。
- 這筆發現原本被某一張蓋著、現在不符合了（換了區域或資產）：那一列記下結束的時間，不再算。
- 重新算這筆發現照哪一張，寫回。
- 一批事件處理完，每一張多蓋住或少蓋住的各記一筆歷程（`coverage-added`、`coverage-removed`，帶筆數）和一筆稽核紀錄。

同一個事件收到兩次、舊的事件晚到，結果一樣。它用系統身分，範圍明確給全部區域（AUTHZ-17）。發現解決了不用做事：那一列留著，`isOpen` 是 false；又出現時上面那一段會重新算。

**數字**：`coveredCount` 在生效之後是還沒結束的 `coverage` 有幾列（含已解決的發現）；生效之前是最後一次存或送出時算的。`afterApprovalCount` 是其中 `is_after_approval` 的。兩個都數全部，不照呼叫的人的資料範圍：歸屬的區域在他範圍內的人，本來就看得到底下每一筆；對整條控制項的是 EXCEPT-Q18。

**這一份不做的**：到期、撤銷、續期、問題都修好了自動結束。所以這一份做完時，生效的例外不會自己結束；第二份的工作第一次跑的時候，已經過期的會一次到期。兩份要一起上線。

### 誰看得到什麼

| 資料 | 誰看得到 | 做在哪裡 |
|---|---|---|
| 還沒送出過的草稿 | 只有申請人 | 模組的查詢 |
| 送出過的例外 | 三條路任何一條：歸屬的區域在資料範圍內；自己是申請人；它是對整條控制項的（沒有區域） | `exception.request` 的 row policy |
| 例外蓋住的發現（`listExceptionCoverage`） | 看得到這張例外，而且：那筆發現的區域在資料範圍內；或自己是申請人、那筆發現是他申請時指名的 | `exception.coverage` 帶發現的區域，標準的 row policy；申請人指名的那幾筆由模組另外讀 |
| 政策 | 預設的；資料範圍內區域的；那些區域的上層區域的 | 模組的查詢。這張表不加 row policy：找政策要往上讀到範圍外的上層 |
| 類型和效果 | 有 `exception:read` 的人 | |

- 對整條控制項的例外，有 `exception:read` 的人都看得到它的內容和 `coveredCount`；蓋住的是哪幾筆仍然照資料範圍（EXCEPT-Q18）。
- 申請人看得到自己的申請，不表示看得到那個區域別的東西。
- 例外上顯示依據的編號和名稱（`FindingSubjectSource`，不受區域管轄）、區域的名稱。一對區域的例外另一端的名稱也顯示，即使那個區域不在看的人的範圍內。
- 內建的角色：資安人員和任務處理人員有 `exception:read`、`exception:write`；唯讀有 `exception:read`；例外核准人有 `exception:read`、`exception:approve`；平台管理者和規則核准人有 `exception:read`、`exception:admin`。

### 資料

都在 `exception` schema。

- **`exception.request`**：`number`（送出前是空的，唯一）、`title`、`kind`、`state`、`subject_kind`、`subject_id`、`scope_kind`、`scope_zone_id`、一對區域的兩端（各兩欄：種類和區域）、`scope_services`（`jsonb`，整理過的）、`zone_id`（只有 `control` 的範圍是空的，有 `CHECK`）、`severity`、`reason`、`compensating_controls`（`jsonb`）、`residual_risk`、`planned_fix_date`、`requested_until`、`is_beyond_limit_requested`、`limit_days`、`is_beyond_limit`、`approved_until`、`references`（`jsonb`）、`requester`（資料庫從 `app.actor` 填，不取自請求）、`round`、`policy_id`、`submitted_at`、`decided_at`、`covered_count`、`after_approval_count`，和 DC-32 的共同欄位。日期是 `date` 兩欄，不用範圍型別（後端還沒有對應）。row policy 三條路，都用「只算一次」的寫法：`zone_id` 在 `app.zones` 裡；`requester` 是 `app.actor`；`zone_id` 是空的。
- **`exception.scope_finding`**、**`exception.scope_asset`**：指名的發現、資產。外鍵到申請，草稿刪掉時跟著刪。policy 只寫「它的申請看得到」。
- **`exception.approval_step`**：`request_id`、`round`、`level`、`group_ref`、`reasons`（`jsonb`）、`state`、`requester`（抄申請的）、`opened_at`、`decided_by`、`decided_at`、`comment`。`CHECK`：`decided_by` 不等於 `requester`。唯一：同一張、同一次送出、同一個 `decided_by` 只有一列。policy 只寫「它的申請看得到」。
- **`exception.coverage`**：`request_id`、`finding_id`、`zone_id`（發現的區域，跟著發現換）、`covered_at`、`is_after_approval`、`ended_at`。同一張、同一筆只有一列還沒結束的。標準的 row policy。索引：`(finding_id)` 只管還沒結束的；`(request_id, is_after_approval)`。
- **`exception.policy`**：`zone_id`（空的是預設）、`severity`、`max_days`、`approver_group_refs`（`jsonb`）、`escalation_group_ref`、`is_compensating_required`、`max_renewals`，和共同欄位。唯一：`(zone_id, severity)`，空值當成相等（`NULLS NOT DISTINCT`）。不加 row policy。
- **`exception.kind_effect`**：`kind`、`rate_effect`、`score_effect`。內建的五列。
- **`exception.request_event`**：`id`（流水號，DC-31）、`request_id`、`action`、`actor`、`level`、`count`、`comment`、`at`。只增不改。給畫面顯示歷程用，正式的稽核紀錄仍然在 `core.audit_event`。
- 編號用一個資料庫的序號。
- **量**：例外是人申請的，一年幾百到幾千張；`coverage` 一張最多五千列，條件式的會再長。最重的一步是生效時一次寫回五千筆發現（每一筆一個事件）。票 05 附這一步在本機量到的時間；它在核准的那個請求裡做，超過 5 秒要回來談改成背景做。

### 規則和錯誤碼

平台已經回的（401、403 `auth.forbidden`、400、404 `request.not-found`、412、428）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 例外不存在、看不到，或是別人的草稿 | 404 | `exception-request.not-found` |
| 換掉、刪掉、送出、收回的人不是申請人 | 403 | `exception-request.not-requester` |
| 決定自己的申請 | 403 | `exception-request.approver-is-requester` |
| 決定對整條控制項的申請，而資料範圍不是全部 | 403 | `exception-request.zone-scope-required` |
| 這一次送出裡決定過前面的關 | 403 | `exception-request.decided-earlier-step` |
| 不在這一關指定的群組裡 | 403 | `exception-request.not-in-step-group` |
| 換掉、送出的不是草稿也不是被退回的 | 409 | `exception-request.not-editable` |
| 刪掉的不是草稿 | 409 | `exception-request.not-draft` |
| 收回的不是在等也不是被退回的 | 409 | `exception-request.not-withdrawable` |
| 決定的不是在等的 | 409 | `exception-request.not-pending` |
| 核准時，申請到的那一天不在今天之後 | 409 | `exception-request.until-passed` |
| 往上送的這一關本身就是往上送加出來的 | 409 | `exception-request.already-escalated` |
| 往上送要加一關，而政策沒寫往上送給誰 | 409 | `exception-request.no-escalation-group` |
| 改派的那一關不存在、已經決定了，或申請不是在等 | 409 | `exception-request.step-not-open` |
| 申請的內容不合規則（下一張表） | 422 | `exception-request.content-invalid` |
| `listExceptionRequests` 的 `subjectKind` 和 `subjectId` 只給了一個 | 422 | `exception-request.query-invalid` |
| 政策不存在，或那個區域不在範圍內也不是範圍內區域的上層 | 404 | `exception-policy.not-found` |
| 換掉、刪掉看得到但區域不在範圍內的政策 | 403 | `exception-policy.zone-scope-required` |
| 那個區域、那一級嚴重度已經有政策 | 409 | `exception-policy.exists` |
| 刪預設的政策 | 409 | `exception-policy.is-default` |
| 政策的內容不合規則 | 422 | `exception-policy.content-invalid` |

`exception-request.content-invalid` 的 `errors`（`N`、`M` 從 0 開始）。存草稿、試算、送出都檢查的：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/subject` | `exception-request.subject-not-found` | 沒有這條控制項、這張矩陣 |
| `/scope/kind` | `exception-request.scope-not-for-subject` | 這種範圍配不了這種依據 |
| `/scope` | `exception-request.scope-fields-invalid` | 少了這種範圍要的欄位，或帶了別種範圍的欄位 |
| `/scope/findingIds/N` | `exception-request.finding-not-found` | 沒有這筆發現，或申請的人說不出它 |
| `/scope/findingIds/N` | `exception-request.finding-subject-mismatch` | 這筆發現的依據不是這張申請的依據 |
| `/scope/assetIds/N` | `exception-request.asset-not-found` | 沒有這台資產，或不在範圍內 |
| `/scope/findingIds/N`、`/scope/assetIds/N` | `exception-request.target-repeated` | 同一個出現兩次 |
| `/scope/findingIds`、`/scope/assetIds` | `exception-request.no-common-zone` | 列的東西沒有共同的上層區域 |
| `/scope/zoneId` | `exception-request.zone-not-found` | 沒有這個區域，或不在範圍內 |
| `/scope/source`、`/scope/destination` | `exception-request.endpoint-invalid` | `kind` 是 `zone` 卻沒有 `zoneId`，或是 `outside` 卻帶了 |
| 同上 | `exception-request.zone-not-found` | 沒有這個區域；或它是決定歸屬的那一端，不在範圍內 |
| `/scope` | `exception-request.outside-to-outside` | 兩端都是外面 |
| `/scope/services/M` | `exception-request.service-invalid` | 和矩陣的格子同一條規則（FEAT-0018） |
| `/scope` | `exception-request.zone-scope-required` | 整條控制項，而資料範圍不是全部 |
| `/plannedFixDate` | `exception-request.date-invalid` | 比申請到的那一天晚 |
| `/references/N/url` | `exception-request.url-invalid` | 不是 `https` 的網址，或網址裡帶了帳號密碼 |

只有送出才檢查的（試算把它們放在 `blockers`，不當成錯誤）：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/scope` | `exception-request.nothing-covered` | 沒有蓋住任何還在的發現 |
| `/scope` | `exception-request.too-many-findings` | 蓋住超過 5,000 筆 |
| `/requestedUntil` | `exception-request.until-in-past` | 不在今天之後 |
| `/requestedUntil` | `exception-request.until-too-far` | 超過 730 天後 |
| `/compensatingControls`、`/residualRisk`、`/plannedFixDate` | `exception-request.field-required` | 這種類型或政策要的沒有填 |
| `/plannedFixDate` | `exception-request.date-invalid` | 比今天早 |

`exception-policy.content-invalid` 的 `errors`：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/zoneId` | `exception-policy.zone-not-found` | 沒有這個區域，或不在範圍內 |
| `/maxDays` | `exception-policy.longer-than-above` | 比上面給的長 |
| `/approverGroupRefs/N` | `exception-policy.group-repeated` | 同一個群組出現兩次 |

- 一次把找得到的都列出來。依據有錯時不往下檢查範圍。
- 超過 200 筆發現、200 台資產、20 段服務、10 個連結、理由太長、退回或駁回沒有寫意見，都由平台照契約回 400。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。

### 稽核和讀取紀錄

寫法照 FEAT-0003。

- 例外的十個改變狀態的操作各記一筆，種類 `exception-request`，帶歸屬的區域（有的話），所以在那個區域的歷程看得到。建立和換掉記內容（類型、依據、範圍、申請到哪一天；理由和補償的文字不放，放長度）；其餘記狀態從什麼變成什麼；四個決定和改派帶第幾關和決定的人寫的話。
- 最後一關的核准另外記一筆生效：核准到哪一天、蓋住幾筆。
- 訂閱者多蓋住或少蓋住時，每一張記一筆：幾筆、哪幾筆的識別碼。「誰」是訂閱者的名稱（LOG-05）。
- 政策的三個操作各記一筆，種類 `exception-policy`，帶改前和改後。
- 讀取紀錄由平台照契約記：`listExceptionRequests`、`getExceptionRequest`（種類 `exception-request`）、`listExceptionCoverage` 和 `previewExceptionRequest`（種類 `finding`，回的每一筆）。
- 發現的標題、理由和意見的文字不進 log、不進事件（`AGENTS.md` 底線 6）。被拒絕的請求不記稽核。

### 畫面

都在 Console。元件照 `design/components/`，決定的 Dialog 照 `design/patterns.md`〈高影響操作〉。清單和審核照 `design/prototype/Exceptions.dc.html`。`SPEC-GAP(FEAT-0022)`：**申請的表單和政策的設定沒有設計稿**；先照下面的文字和設計系統做，截圖給使用者看過再定。

| 畫面 | 誰 | 內容和操作 | API |
|---|---|---|---|
| 例外（`/exceptions`） | 有 `exception:read` 的人 | 清單：編號、標題、類型、狀態、依據、範圍（「3 筆發現」「區域：辦公室」「新竹 → 機房」）、嚴重度、到哪一天、申請人、蓋住幾筆（條件式的另外標「核准後多 N 筆」）。在等的寫等了幾天、等哪個群組。上方三個切換：全部、我申請的、等我審核的。篩選：狀態、類型、嚴重度、區域 | `listExceptionRequests` |
| 申請（`/exceptions/new`，和草稿的 `/exceptions/{id}/edit`） | 有 `exception:write` 的人 | 左邊是表單：類型（每一種旁邊寫它要多填什麼、對合規率的效果）、依據、範圍、理由、補償控制、剩餘風險、預定修的那一天、申請到哪一天、連結。右邊是試算：蓋住幾筆和前 50 筆、嚴重度、要誰核准（每一關的群組和原因）、最長到哪一天；超過上限時寫「核准後會縮短到某一天」，旁邊一個勾選「要求照申請的日期（多一關）」。下方「存草稿」「送出」；`blockers` 有東西時「送出」停用，逐條寫原因 | `listExceptionKinds`、`previewExceptionRequest`、`createExceptionRequest`、`replaceExceptionRequest`、`submitExceptionRequest` |
| 例外頁（`/exceptions/{id}`） | 看得到它的人 | 頁首：編號、狀態、類型和它的效果。內容。範圍和蓋住的發現（可以只看核准之後才進來的、只看還在的）。關卡：每一關的群組、原因、狀態、誰在什麼時候決定、意見。歷程。申請人的按鈕：「修改」「送出」「收回」「刪除」「複製成新的申請」。這一關的人的按鈕：「核准」「退回補件」「駁回」「往上送」。有 `exception:admin` 的人在還沒決定的關上有「改派」 | `getExceptionRequest`、`listExceptionCoverage`，和各個動作 |
| 例外的政策（`/settings/exception-policies`） | 看：有 `exception:read`。改：有 `exception:admin` | 預設的四列，和各區域訂的。每一列：最長幾天（實際的天數比較短時兩個都寫）、依序核准的群組、往上送給誰、要不要補償控制、最多續期幾次。新增、修改、刪除 | `listExceptionPolicies` 和三個改的操作 |

- **從哪裡開始申請**：任務頁（FEAT-0016）上每一筆發現和勾選的幾筆有「申請例外」；控制項頁（FEAT-0011）有「對這條控制項申請例外」；違規頁（FEAT-0020）有「申請例外」，先填成一對區域（違規的位置和它超出的服務），可以改成只對這一筆。這些按鈕只是帶著參數開申請的畫面。
- **畫面不自己算**蓋住什麼、要誰核准、到哪一天：都是 `previewExceptionRequest` 回的。表單改了就重問（停手 500 毫秒之後）。
- **按鈕**（AUTHZ-04，只是方便）：沒有權限的看不到；有權限但這一次不能做的停用並寫原因。自己的申請上四個決定的按鈕寫「不能決定自己的申請」；決定過前面一關的寫「你已經決定過這張申請的第 N 關」；不在群組裡的寫「這一關要某個群組的人」。
- **核准**的 Dialog 三段：會發生什麼（還有下一關時寫下一關是誰；最後一關時寫核准到哪一天、為什麼是這一天、幾筆發現會標成有例外）；這種類型對合規率的效果；意見（選填）。最後一關的確認按鈕寫「核准並生效」。
- **退回、駁回、往上送**的 Dialog：意見必填；往上送寫明會交給哪個群組。
- 理由、補償控制、意見只當文字顯示。連結用 `rel="noopener noreferrer"` 開新分頁，顯示它的網域。
- 表單的內容不寫進瀏覽器的儲存（`AGENTS.md` 底線 6）：離開沒存的表單前先問。

### 請別的規格多做的事

1. **FEAT-0005（`core`）**：`core.finding` 多一欄 `rate_effect`（`compliant`、`excluded`、`none`，只有 `disposition` 是 `excepted` 時有值）；`core.pub_finding` 給 `disposition`、`disposition_ref`、`rate_effect`。寫處置的入口和 `smc.core.finding-disposition-changed`（〈生效〉）。公開的型別多一個介面 `FindingAccessSource`（〈誰說得出什麼〉）。這三件寫在這一份的票 02 和票 05，放在 `core` 的資料夾。
2. **FEAT-0016（`workflow`）**：實作 `FindingAccessSource`，規則就是「看一張看得到的任務裡的發現」（票 02）。任務頁多「申請例外」的按鈕（票 09）。
3. **FEAT-0020（`connectivity`）**：公開 `connectivity.pub_violation`：發現的識別碼、位置的來源和目的（各兩欄）、`is_any_service`、`excess_services`、狀態，授權給 `exception`；它自己寫出 `app.zones` 的條件（DC-19）。把服務的整理和「落在裡面」公開成模組對外的型別（FEAT-0018 票 02 的計算），`exception` 用它，不另外寫一份。寫在這一份的票 03，放在 `connectivity` 的資料夾。違規頁多「申請例外」的按鈕（票 09）。
4. **FEAT-0004**：內建的角色多一個「例外核准人」，其餘五個多 `exception` 的權限（`security/authorization.md` 在這個 PR 改了）。
5. **FEAT-0010**：「例外核准人」和「規則核准人」一樣沒有自己的總覽預設。
6. **FEAT-0011**：控制項頁多「對這條控制項申請例外」的按鈕（票 09）。
7. **第二份**：到期、續期、撤銷、自動結束都要呼叫〈生效〉的「一筆發現照哪一張」重新算；`workflow` 和 `compliance` 訂 `smc.core.finding-disposition-changed`。

### 平台要先做的事

1. **`exception` 的 pom 要宣告對 `connectivity` 的相依**，`package-info.java` 的 `allowedDependencies` 跟著加（harness 檔案，請使用者處理）。`exception` 模組後端已經有骨架；它的 schema 和帳號照 `dev/postgres/initdb/`。
2. FEAT-0011 列的兩件（一次回好幾個錯、POST 也認 `If-Match`）和 FEAT-0009 列的 `app.groups`，這一份一樣要用。
3. 契約產生的程式要認得 `format: date`（FEAT-0013 的 `observeUntil` 已經用到）：進來是 `LocalDate`，寫法不對回 400。契約探針還沒有這個案例的話加一個。
4. 測試裡的假使用者要給得了群組（FEAT-0004 已經要這一項）。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，用假的使用者，看回應和之後讀到的東西。
- **三段不碰資料庫的計算在模組裡寫單元測試**：範圍符不符合（〈例子〉一對區域那張表每一列，加每一種範圍配每一種依據）；用哪一列政策、上限幾天、關卡怎麼排（〈例子〉七張申請每一張，加上層後來改短）；一筆發現照哪一張（效果、先後、編號三層）。HTTP 的測試只挑幾列，驗「後端真的用了這段計算」。
- **每個操作至少三個測試**（AUTHZ-50）：401、403，第三個是看不到的例外 404（政策是範圍外的區域 404）。
- **職責分離和流程另外測**（AUTHZ-51）：申請人決定自己的（四個動作各一個）；一個人簽兩關；不在群組裡；已經決定的再決定；每一個狀態下不該能做的動作。
- **被拒絕的操作不留副作用**（AUTHZ-52）：每一個 403、409、422 之後，申請、關卡、發現的處置、歷程、稽核紀錄都和之前一樣。
- **資料庫這一層**用測試的輔助類別：`decided_by` 寫成申請人被 `CHECK` 拒絕；同一次送出同一個人第二列被唯一鍵拒絕；`exception` 的帳號寫不到 `core.finding` 這張表，只能透過入口，而且入口改不到狀態和標題；別的模組的帳號呼叫不了這個入口。
- **作保的那條路**：沒有資料範圍、在任務的群組裡的人申請得了任務裡的發現；任務裡沒有的發現、別的群組的任務的發現、已經結束的任務的發現都是 `finding-not-found`；這個人從任何一個讀的操作都讀不到沒有被作保的發現。
- **兩個請求同時到**：同一關同時核准兩次（一個成功、一個 412 或 409）；兩個人同時送出各自的申請（編號不重複）；核准的同時發現被解決。
- **訂閱者**：同一個事件送兩次、順序顛倒，結果一樣；一筆發現換了區域之後離開一張、進了另一張。
- **前端**用契約產生的 msw mock。表單照類型切換要填的欄位、試算的每一種狀態（蓋不到、超過上限、有 `blockers`）、每一個停用的按鈕和它的原因，各有測試；AC 涉及的錯誤和權限不足的畫面有截圖。

## Out of Scope

- **到期、續期、撤銷、問題都修好了自動結束、快到期（EXCEPT-C09 到 C11、C16）。** 第二份。這一份做完時例外不會自己結束：兩份要一起上線。
- **計入例外的合規率（EXCEPT-C12 的後一半）、分數（C13）。** 這一份只把效果寫到發現上。
- **結果、違規、任務上標「有例外」（EXCEPT-C15）；有例外的發現從任務的未完成裡拿掉、期限怎麼算（TASK-Q12）。** 第二份。這一份做完時，那幾個畫面看不出一筆發現有沒有例外；例外頁看得出來。
- **總覽的小工具、筆數的操作。** 第二份。
- **降噪規則。** 第三份。
- **通知（EXCEPT-C17）。** P2。
- **附件**（EXCEPT-Q10 的選項 1）。
- **改每一種類型的效果、自己加類型。**
- **整個框架的範圍**（EXCEPT-Q03）；**一張例外蓋好幾條規則**（EXCEPT-Q14 的選項 2、3）。
- **弱點的例外。** 弱點的發現是 MVP-7；依據多一種的時候，這一份的範圍和流程都不用改。FEAT-0031 的草稿加了這一種：依據多 `weakness`，範圍多「整個弱點」。
- **代理人、請假時自動轉簽。** 卡住的由有 `exception:admin` 的人改派。
- **核准時再驗證一次身分**（EXCEPT-Q12）。
- **證據改變時退回重審**（EXC-06，P2）。
- **Portal。**

## Further Notes

- **定案時加進 `GLOSSARY.md` 的詞**：例外（exception）、類型（exception kind）、補償控制（compensating control）、剩餘風險（residual risk）、範圍（scope）、依據（subject）、簽核（approval）、關（approval step）、往上送（escalate）、退回補件（return）、政策（exception policy）、處置（disposition）。元件頁〈用詞〉已經有大部分。
- **狀態和轉換**照 AUTHZ-22 寫在元件頁：定案時把〈流程〉那張表搬過去，並把元件頁〈資料模型〉改成這一份〈資料〉寫的。
- **例子怎麼來的**：照〈對什麼、蓋住什麼〉〈政策〉〈生效〉寫了一支小程式，例子的每一列都跑過。程式沒有進 repo；後端要自己實作，並用同樣的表當測試。
- **為什麼效果最強的那一張算數，不是先核准的。** 一筆發現被判成誤判，它就不該再算進不合格，不管之前有沒有人替它簽過風險接受。照先後的話，要先撤掉舊的那一張，新的才有用。
- **為什麼上限從核准那一天算。** 簽核可能花兩個星期。從送出那一天算，簽得慢的申請拿到的時間比較短，申請人會把日期往後填來補。
- **為什麼條件式的只多一關，不是期限更短。** 元件頁的建議兩個都寫了。期限已經有區域和嚴重度兩個維度，再加一個會讓「我可以申請多久」說不清楚；多一關加上「核准後多了幾筆」看得到，先這樣。要更短時在政策加一欄。
- **這一份新提的九題**（EXCEPT-Q14 到 Q22）已經加進元件頁。
- **票的順序**：01 到 06 是後端，一張接一張；07 到 09 是前端，對著契約產生的 mock 可以和後端同時做。
