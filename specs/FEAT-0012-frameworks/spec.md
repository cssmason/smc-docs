# FEAT-0012 框架、條文與對應（MVP-4 的第二份）

**草稿，還不能實作（2026-11-25）。** 這份規格從元件頁 `domains/compliance/controls.md` 寫出來，是那一頁的第二份；第一份是 FEAT-0011。元件頁的題目還沒有人決定，這裡先照建議寫，下面〈先假設的答案〉列出假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

**這一份只做「控制項對到哪一條條文」，不做合規率。** 合規率要有評估的結果，跟著規則評估的第二份。寫 FEAT-0011 時把元件頁剩下的都排給這一份；開始寫之後照相依重新排了一次：

| 元件頁的編號 | 做什麼 | 在哪一份 | 為什麼 |
|---|---|---|---|
| CONTROL-C12、C13、C15；C01 的框架篩選 | 框架、條文、對應、缺口 | 這一份 | 只靠規則庫，現在就能做 |
| CONTROL-C06 | 只觀察 | FEAT-0013（規則評估的第一份） | 它管的是結果算不算數，要先有結果 |
| CONTROL-C05、C07 | 試算、用檔案匯入一批規則 | 試算在 FEAT-0014（規則評估的第二份），匯入在 FEAT-0017 | 試算要評估器；匯入的檔案要帶檢查的內容，檢查怎麼寫在 FEAT-0013 才定 |
| CONTROL-C14 | 合規率和合規總覽 | FEAT-0015 | 要有結果，也要有這一份的對應 |

這一份做完，MVP-4 的第三個出場條件驗得到前半：一個控制項至少對到一個框架條文（票 02 的 AC-0012-14）。後半「依框架和區域看得到合規率」在 FEAT-0015。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| CONTROL-Q01 「黃金規則」和「控制項」 | 選項 1。外部標準或政策裡的那一條叫**條文**（requirement），不叫控制項 | 契約的名稱（`FrameworkRequirement`） |
| CONTROL-Q08 第一批內建哪個框架、條文放什麼 | 內建 ISO/IEC 27001:2022 附錄 A 的**編號**。**標題不內建**，和建議不一樣，見 CONTROL-Q21 | 〈內建的框架〉；票 01 的 AC-0012-02 |
| CONTROL-Q21 內建的框架放不放標題（新題目） | 選項 1：只放編號和四個分組，93 條的標題留空，由公司照自己買的那一份填 | 選 2 時多一支放標題的 migration，標題由人寫、由人審 |
| CONTROL-Q22 誰維護框架和對應（新題目） | 選項 1：有 `compliance:admin` 的人；平台管理者和規則核准人這兩個角色有 | `security/authorization.md`〈內建的角色〉 |
| CONTROL-Q23 改對應要不要核准（新題目） | 選項 1：不用，改了就生效，留稽核紀錄 | 選 2 時對應要走 FEAT-0011 的變更，`NewControlChange` 多一段 |
| CONTROL-Q24 框架和條文要不要照 OSCAL（新題目） | 選項 1：只借用分層（框架裡的條文可以分組、可以有上下層），不存也不交換 OSCAL 的格式 | `docs/standards-map.md` 那一列；選 2 時匯入匯出改用它的 catalog |
| CONTROL-S03 框架改版 | 新的版次是一個新的框架；舊的退役、留著 | `retireFramework` |

元件頁寫了、這一份沒有照做的一件事：

- **`compliance:admin` 不只管框架。** 元件頁的表把「建框架、改條文、改對應」放在同一列；這一份照做，但提醒一句：之後 `compliance` 模組別的設定（評估的排程、試算的上限）也會用這個權限，它不是「框架管理者」專用的。

慣例沒寫到、草稿先這樣寫的兩件事：

- **整批貼上。** 兩個匯入的操作收的是 JSON 的陣列，不是檔案：畫面把從試算表複製的列拆好再送。不走 FEAT-0006 的上傳（那是給資料來源的，有預覽和批次）。整批不是全收就是全不收，錯的列一次列出來（422 加 `errors`，同 FEAT-0011）。
- **依樹的順序分頁。** `listFrameworkRequirements` 照「一條條文，接著是它底下的」排；同一層照編號，編號裡的數字照數字的大小比（`A.8.2` 在 `A.8.10` 前面）。API-30 到 API-36 講的清單都是平的。

這一份疊在 smc-docs #59 上面。

## Problem Statement

稽核和主管問的不是「`GR-CFG-014` 合不合格」，是「我們對某個標準的某一條做到什麼程度」「公司的政策第幾條有沒有東西在管」。規則庫裡的控制項是公司自己訂的要求；它們各自在回應哪個標準、哪份政策的哪一條，現在只在訂的人腦袋裡，或在另一張試算表上。

沒有這層對應，就答不出兩個方向的問題：這一條條文有哪些控制項在管；這條控制項是為了哪一條條文。也看不出缺口：哪些條文沒有任何控制項，哪些控制項不屬於任何條文。

## Solution

- **框架。** 一套成組的要求叫框架：外部的標準、公司的政策，或自己訂的一套。框架底下是條文，條文可以有上下層。內建一個外部標準的編號；其餘的由管理的人建立，可以從試算表整批貼上。
- **對應。** 一條控制項可以對到好幾條條文，一條條文可以有好幾條控制項。從哪一邊都看得到另一邊。改對應立刻生效：它改的是報表怎麼歸類，不是控制項要求什麼。
- **缺口。** 沒有任何控制項的條文、沒有對到任何條文的控制項，各有一個篩選列得出來。
- **不放外部標準的原文。** 外部標準的條文只有編號，和公司自己寫的短標題。

## User Stories

1. 身為資安主管，我想要系統裡有我們要對的那個標準的每一條編號，這樣對應的時候不用自己一條一條建。（CONTROL-C12）
2. 身為資安主管，我想要把公司的政策建成一個框架，條文可以分層，可以從試算表整批貼進來，這樣幾百條不用一條一條打。（CONTROL-C12）
3. 身為資安主管，我想要把一條控制項對到一條或好幾條條文，也能整批貼上「哪條控制項對哪條條文」。（CONTROL-C13）
4. 身為稽核人員，我想要從一條條文看到有哪些控制項在管它，包含它底下每一條的。（CONTROL-C13）
5. 身為訂規則的人，我想要在控制項的頁面看到它對到哪些框架的哪幾條。（CONTROL-C13）
6. 身為資安主管，我想要列出沒有任何控制項的條文，這樣知道哪裡沒有東西在管。（CONTROL-C15）
7. 身為資安主管，我想要列出沒有對到任何條文的控制項，和「在這個框架裡沒有對到」的控制項。（CONTROL-C15）
8. 身為資安人員，我想要在規則庫用框架或條文篩選控制項。（CONTROL-C01 的一部分）
9. 身為資安主管，我想要標準改版時建一個新的框架、讓舊的退役，舊的對應還查得到。（CONTROL-S03）
10. 身為稽核人員，我想要框架、條文和對應的每一次修改都有紀錄：誰、什麼時候、改前和改後。

## Implementation Decisions

### 模組和契約

- 都在 `compliance` 模組，tag 是 `compliance`。契約是 `contracts/openapi/console-api.yaml`，這個 PR 加了十五個操作（共 125 個），並替 `listControls` 加四個條件、替 `Control` 和 `ControlSummary` 加 `requirementCount`。
- 新增一個權限 `compliance:admin`。哪個角色拿到它，已經加進 `security/authorization.md`。
- 種類代碼多兩個：`framework`（有自己的頁面）、`framework-requirement`。
- 框架、條文和對應都不受區域管轄：有 `compliance:read` 的人都看得到（AUTHZ-14）。這一份沒有任何資料表帶 `zone_id`。

### 操作

| 操作 | 方法和路徑 | 權限 | 稽核 |
|---|---|---|---|
| `listFrameworks` | `GET /api/v1/frameworks` | `compliance:read` | |
| `createFramework` | `POST /api/v1/frameworks` | `compliance:admin` | 記 |
| `getFramework` | `GET /api/v1/frameworks/{frameworkId}` | `compliance:read` | |
| `updateFramework` | `PATCH /api/v1/frameworks/{frameworkId}` | `compliance:admin` | 記改前和改後 |
| `retireFramework` | `POST /api/v1/frameworks/{frameworkId}/retirement` | `compliance:admin` | 記，帶原因 |
| `listFrameworkRequirements` | `GET /api/v1/frameworks/{frameworkId}/requirements` | `compliance:read` | |
| `createFrameworkRequirement` | `POST /api/v1/frameworks/{frameworkId}/requirements` | `compliance:admin` | 記 |
| `getFrameworkRequirement` | `GET /api/v1/frameworks/{frameworkId}/requirements/{requirementId}` | `compliance:read` | |
| `updateFrameworkRequirement` | `PATCH /api/v1/frameworks/{frameworkId}/requirements/{requirementId}` | `compliance:admin` | 記改前和改後 |
| `deleteFrameworkRequirement` | `DELETE /api/v1/frameworks/{frameworkId}/requirements/{requirementId}` | `compliance:admin` | 記 |
| `importFrameworkRequirements` | `POST /api/v1/frameworks/{frameworkId}/requirement-imports` | `compliance:admin` | 一批記一筆 |
| `importFrameworkMappings` | `POST /api/v1/frameworks/{frameworkId}/mapping-imports` | `compliance:admin` | 一批記一筆 |
| `listControlMappings` | `GET /api/v1/control-mappings` | `compliance:read` | |
| `createControlMapping` | `POST /api/v1/control-mappings` | `compliance:admin` | 記在控制項上 |
| `deleteControlMapping` | `DELETE /api/v1/control-mappings/{mappingId}` | `compliance:admin` | 記在控制項上 |

- 沒有任何操作留讀取紀錄：框架、條文和對應不是敏感資料（AUDIT-Q03 先假設的那幾類裡沒有它）。
- 兩個 PATCH 和兩個 DELETE 照 API-50 帶 `If-Match`。
- 對應做成一個有識別碼的資源（`POST` 建立、`DELETE` 拿掉），和 FEAT-0002 資料範圍的指派同一種寫法。
- 「一條條文的控制項」和「一條控制項的條文」是同一張清單 `listControlMappings`，從哪一邊問就帶哪一邊的條件；另外 `listControls` 可以用框架或條文篩。

### 框架

- **欄位**：`code`（全表唯一，建立後不改，小寫英數和連字號）、`name`、`edition`（版次，例如年份，可以沒有）、`kind`（`standard` 別人出版的標準、`internal` 公司的政策、`custom` 其他）、`status`（`active`、`retired`）、`isBuiltIn`。
- `kind` 只是標示和篩選用的，三種的行為一樣。唯一的差別在畫面：`standard` 的條文標題旁邊提醒「用自己的話寫，不要貼標準的原文」。
- **改版**：新的版次建一個新的框架；舊的用 `retireFramework` 退役，要寫原因。
- **退役之後**：它的條文和對應都留著、讀得到，但這個框架、它的條文、對到它的條文的對應都不能再改（409 `framework.retired`）；它不再算進「沒有對到任何條文的控制項」和控制項的 `requirementCount`；`listFrameworks` 沒給 `status` 時不列它。退役過的再退役一次，什麼都不變。沒有「恢復」。
- 清單上每個框架帶三個數：有幾條條文（`requirementCount`）、其中幾條有控制項（`coveredRequirementCount`）、一共幾條控制項對到它（`controlCount`）。後兩個只算生效中的控制項，查的時候算，不另外存。

### 內建的框架

`compliance` 的 migration 放一個框架和它的 97 筆條文：

- 框架：`code` 是 `iso-27001-2022`，`name` 是「ISO/IEC 27001:2022 附錄 A」，`edition` 是 `2022`，`kind` 是 `standard`，`isBuiltIn` 是 `true`。
- 最上層四筆分組，標題是我們自己的話：`A.5`「組織面」、`A.6`「人員面」、`A.7`「實體面」、`A.8`「技術面」。
- 分組底下是編號，**沒有標題**：`A.5.1` 到 `A.5.37`（37 筆）、`A.6.1` 到 `A.6.8`（8 筆）、`A.7.1` 到 `A.7.14`（14 筆）、`A.8.1` 到 `A.8.34`（34 筆），一共 93 筆。

標準的原文有版權，SMC 不放。93 條的標題如果由我們「用自己的話」各寫一句，寫出來的就是把附錄 A 的目錄換句話說一遍，所以這一份連標題都不內建（CONTROL-Q21）：公司照自己買的那一份，在畫面上填，或用整批貼上一次填完。內建的框架和別的框架一樣可以改、可以退役；`isBuiltIn` 只是標示。

### 條文

- **欄位**：`code`（同一個框架裡不重複，全形半形、大小寫不分）、`title`（可以沒有）、`note`（可以沒有，最多一千個字）、`parentId`（同一個框架裡的另一條，最上層的沒有）。
- 條文可以有上下層，最多五層。分組（例如 `A.8`）也是一條條文：控制項可以對到分組，那表示「對到這一組，但說不出是哪一條」。
- **順序**：`listFrameworkRequirements` 照樹的順序，一條條文之後接著是它底下的；同一層照編號排，編號拆成數字和非數字的段，數字的段照大小比。所以 `A.5`、`A.5.1`、`A.5.2`、`A.5.10`、`A.6`。
- `code` 可以改：手動建的時候會打錯，對應認的是識別碼，改了編號對應還在。
- 可以搬到別的條文底下（`parentId`），不能搬到自己底下的條文底下，搬完不能超過五層。
- **刪除**只能刪「沒有東西掛在上面」的：底下還有條文回 409 `framework-requirement.has-children`，有控制項對到它回 409 `framework-requirement.in-use`（對到它的控制項已經退役也算：那筆對應是紀錄）。
- 每一條帶 `depth`（最上層是 0）、`childCount`、`controlCount`（對到它或它底下任何一條的生效中的控制項，一條控制項只算一次）。

### 整批貼上

兩個操作，都是「不是全收就是全不收」，都只加不減：

- **`importFrameworkRequirements`**（一次最多 500 列，每列 `code`、`title`、`note`、`parentCode`）：框架還沒有的編號就新增；已經有的，有給的欄位才改（沒給 `title` 的列不會把原本的標題清掉）；沒有出現在這一批的條文不動。`parentCode` 可以是框架已經有的編號，也可以是同一批裡另一列的。新增的列沒給 `parentCode` 就放在最上層；已經有的沒給就留在原地。
- **`importFrameworkMappings`**（一次最多 1,000 列，每列 `controlCode`、`requirementCode`）：還沒有的對應就新增，已經有的不動，不會拿掉任何對應。同一對在一批裡出現兩次只算一次。
- 回應是三個數：新增幾筆、改了幾筆、沒有變的幾筆。
- 有任何一列不合規則，整批不收，回 422 `framework-import.content-invalid`，`errors` 裡每個不合的地方一筆（〈規則和錯誤碼〉的第二張表）。
- 稽核一批記一筆（AUDIT-Q14 的建議），記在框架上：新增和改了哪些編號、哪些對應。

### 對應

- 一筆對應是「一條控制項、一條條文」，同一對只有一筆（409 `control-mapping.exists`）。
- **改了就生效，不經過核准**（CONTROL-Q23）。它不是控制項內容的一部分：不產生新的版本，不動控制項的 `version`，所以不會讓 FEAT-0011 的草稿過時。
- 控制項已經退役，不能再加對應（409 `control.retired`）；原本的對應留著，`listControlMappings` 列得出來（`controlStatus` 是 `retired`），但各種數量都不算它。
- `listControlMappings` 照框架的代碼、條文的順序、控制項的編號排。三個條件：`controlId`（這條控制項的）、`frameworkId`（對到這個框架的）、`withinRequirementId`（對到這一條或它底下的）。
- `listControls` 多四個條件：`frameworkId`（對到這個框架某一條的）、`withinRequirementId`（對到這一條或它底下的）、`unmappedFrameworkId`（在這個框架裡一條都沒對到的）、`isUnmapped`（`true` 是沒有對到任何使用中框架的任何條文的）。
- `Control` 和 `ControlSummary` 多 `requirementCount`：對到幾條使用中框架的條文。

### 缺口

- **沒有任何控制項的條文**：`listFrameworkRequirements` 的 `hasControl=false`。算的是「自己和底下都沒有生效中的控制項」：底下有一條有，上面的分組就不算缺。
- **沒有對到任何條文的控制項**：`listControls` 的 `isUnmapped=true`；只問一個框架用 `unmappedFrameworkId`。
- 兩個都只是清單上的條件，數量就是清單的 `totalSize`，不另外做筆數的操作。

### 資料

都在 `compliance` schema，都沒有 row policy（不受區域管轄）。

- **`compliance.framework`**：`code`（全表唯一）、`name`、`edition`、`kind`、`status`、`is_built_in`、`retired_at`、`retire_reason`，和 DC-32 的共同欄位。
- **`compliance.framework_requirement`**：`framework_id`、`code`、搜尋用的正規化欄位（DC-40；同一個框架裡正規化之後不重複）、`title`、`note`、`parent_id`，和共同欄位。上層要在同一個框架，用複合外鍵（`framework_id`、`parent_id`）擋。
- **`compliance.control_mapping`**：`control_id`、`requirement_id`、`created_by`（資料庫從交易的 `app.actor` 填），和共同欄位；同一對只有一筆。
- 樹的順序和各種數量查的時候算（遞迴查詢）。這幾張表都小：條文幾百到幾千筆，對應幾百到幾千筆。
- 不發事件、沒有 `pub_` view。FEAT-0015 算合規率時在同一個模組裡直接讀。

### 規則和錯誤碼

平台已經回的（401、403、400、412、428）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 框架不存在 | 404 | `framework.not-found` |
| 條文不存在，或不在路徑寫的那個框架裡 | 404 | `framework-requirement.not-found` |
| 對應不存在 | 404 | `control-mapping.not-found` |
| 框架的代碼已經有人用（退役的也算） | 409 | `framework.code-taken` |
| 改一個退役的框架、它的條文，或對到它的對應 | 409 | `framework.retired` |
| 同一個框架裡已經有這個編號 | 409 | `framework-requirement.code-taken` |
| 刪一條底下還有條文的 | 409 | `framework-requirement.has-children` |
| 刪一條有控制項對到的 | 409 | `framework-requirement.in-use` |
| 這一對已經對上了 | 409 | `control-mapping.exists` |
| 替退役的控制項加對應 | 409 | `control.retired`（FEAT-0011） |
| 上層不在同一個框架、是自己或自己底下的、或放了會超過五層 | 422 | `framework-requirement.parent-invalid` |
| 建對應時控制項不存在 | 422 | `control-mapping.control-not-found` |
| 建對應時條文不存在 | 422 | `control-mapping.requirement-not-found` |
| 整批貼上的內容不合規則（下一張表） | 422 | `framework-import.content-invalid` |

`framework-import.content-invalid` 的 `errors`（`N` 是第幾列，從 0 開始）：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/requirements/N/code` | `framework-requirement.code-repeated` | 同一個編號在這一批出現兩次（全形半形、大小寫不分） |
| `/requirements/N/parentCode` | `framework-requirement.parent-not-found` | 框架和這一批裡都沒有這個編號 |
| `/requirements/N/parentCode` | `framework-requirement.parent-invalid` | 收了之後會繞成一圈，或超過五層 |
| `/mappings/N/controlCode` | `control-mapping.control-not-found` | 沒有這個編號的控制項 |
| `/mappings/N/controlCode` | `control.retired` | 這條控制項已經退役 |
| `/mappings/N/requirementCode` | `control-mapping.requirement-not-found` | 這個框架沒有這個編號的條文 |

- 超過列數的上限、欄位太長，由平台照契約回 400。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。

### 稽核

寫法照 FEAT-0003。

- 框架的建立、修改、退役各記一筆（種類 `framework`）；條文的新增、修改、刪除各記一筆（種類 `framework-requirement`，改前和改後）。
- **對應的新增和拿掉記在控制項上**（種類 `control`、對象是那條控制項），內容是哪個框架的哪一條。這樣控制項的歷程裡看得到它對過哪些條文；對應本身沒有自己的種類代碼。
- 兩個整批貼上各記一筆，記在框架上，帶新增和改了哪些。
- 被拒絕的不記。

### 畫面

都在 Console。元件照 `design/components/`（PageHeader、DataTable、FilterBar、Drawer、Dialog、Tag、EmptyState、Toast），清單照 `design/patterns.md`。

`SPEC-GAP(FEAT-0012)`：**這幾個畫面都沒有設計稿。** prototype 只在規則的清單上畫了「對到附錄 A 的哪幾條」的標籤，和合規總覽（那是 FEAT-0015）。先照下面的文字和設計系統做，截圖給使用者看過再定。

| 畫面 | 誰 | 內容和操作 | 讀取的 API |
|---|---|---|---|
| 框架（`/frameworks`） | 有 `compliance:read` 的人 | 清單：名稱、版次、種類、條文數、有控制項的條文數、對到的控制項數。預設不列退役的。右上「新增框架」 | `listFrameworks` |
| 框架頁（`/frameworks/{id}`） | 同上 | 頁首：名稱、版次、種類、三個數，和「N 條沒有控制項」（點下去就是那個篩選）。下面是條文的樹：編號、標題、控制項數；搜尋；篩選「沒有控制項的」。右上「新增條文」「整批貼上條文」「整批貼上對應」「修改」「退役」 | `getFramework`、`listFrameworkRequirements` |
| 條文的面板（框架頁上的 Drawer） | 同上 | 編號、標題、說明；對到它和它底下的控制項（點得進控制項的頁面）。「加控制項」「拿掉」「修改」「搬移」「刪除」 | `listControlMappings`、`listControls` |
| 控制項頁的「條文」分頁（FEAT-0011 的那一頁多一個分頁） | 同上 | 照框架分組列出它對到的條文。「加條文」（先選框架，再從樹上選）、「拿掉」 | `listControlMappings`、`listFrameworks`、`listFrameworkRequirements` |
| 規則庫（FEAT-0011 的那一頁） | 同上 | 多一欄「條文」（幾條）；多三個篩選：框架、「在這個框架裡沒有對到的」、「沒有對到任何條文」。清單上方「N 條控制項沒有對到任何條文」 | `listControls`、`listFrameworks` |

- 寫入的按鈕只有有 `compliance:admin` 的人看得到（AUTHZ-04，只是方便）。暫時不能做的留著、停用、寫原因：框架退役之後的每個寫入按鈕；有東西掛在上面的條文的「刪除」。
- **整批貼上**是一個 Dialog：一個大的文字框，貼上從試算表複製的列（欄位用 Tab 分開；也收逗號分開的）；第一列如果是欄位的名稱就照名稱對，不是就照固定的順序。先在畫面上列出拆出來幾列、前幾列長什麼樣子，按「匯入」才送。被拒絕時照 `errors` 的 `pointer` 把每個問題標回第幾列。成功時用 Toast 說新增、改了、沒變的各幾筆。
- **退役**照 `design/patterns.md`〈高影響操作〉：會發生什麼、影響（幾條條文、幾筆對應留著但不再算）、必填的原因。
- `standard` 的框架，條文的標題欄旁邊提醒：用自己的話寫短標題，不要貼標準的原文。沒有標題的條文只顯示編號。
- 這幾頁都不跟頂部列的環境範圍。

### 平台要先做的事

沒有新的。這一份用到的平台功能都在別份規格：`If-Match`（FEAT-0002）、稽核（FEAT-0003）、角色（FEAT-0004）、一次回好幾個錯（FEAT-0011〈平台要先做的事〉第 1 項）。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，用假的使用者，看回應和之後讀到的東西。
- **每個操作至少三個測試**（AUTHZ-50）：401、403，第三個照這一份的規則：讀的操作是「有 `compliance:read` 就讀得到，沒有資料範圍也一樣」；寫的操作是「資安人員（沒有 `compliance:admin`）改不了」。
- **被拒絕的操作不留副作用**（AUTHZ-52）：每一種 409、412、422 之後東西都沒有變；整批貼上有一列錯，一列都沒有進去。
- **樹的順序**用一組固定的編號測（`A.5`、`A.5.1`、`A.5.2`、`A.5.10`、`A.6`、`A.10`），分頁切在中間也是同一個順序。
- **數量對得起來**：同一批資料，框架的三個數、條文的 `controlCount`、控制項的 `requirementCount`，和用 `listControlMappings`、`listControls` 的條件數出來的一樣；退役的控制項和退役的框架都不算。
- **內建的框架**：migration 之後 97 筆，各在對的分組底下，93 筆沒有標題。
- **前端**用契約產生的 msw mock。整批貼上的拆解（Tab、逗號、有沒有標題列、空白列）在前端有單元測試。

## Out of Scope

- **合規率、合規總覽（CONTROL-C14）；總覽上合規的小工具（DASH-C13）。** FEAT-0015。
- **只觀察（CONTROL-C06）。** FEAT-0013。**試算（CONTROL-C05）。** FEAT-0014。**用檔案匯入一批規則（CONTROL-C07）。** FEAT-0017。
- **外部標準的原文和標題。** 不內建；公司自己填。
- **對應要核准、對應有版本。** CONTROL-Q23 的選項 2。
- **框架之間互相對應**（這個標準的這一條等於那個標準的那一條）。沒有人要。
- **讓退役的框架恢復；刪除框架。** 退役是留紀錄用的；真的建錯了，退役它再建一個。
- **匯入匯出 OSCAL。** CONTROL-Q24；匯出給稽核是 GRC-07（P2）。
- **適用性聲明**（附錄 A 每一條適不適用、理由、實施狀態）。那是 `governance` 模組的 GOV-08（P2），到時候讀這一份的框架。
- **整批拿掉對應、整批刪條文。** 一筆一筆做。
- **上傳檔案。** 整批的資料用貼的。

## Further Notes

- **定案時加進 `GLOSSARY.md` 的詞**：框架（framework）、條文（requirement）、對應（control mapping）、缺口。元件頁〈用詞〉已經有前兩個。
- **FEAT-0011 的開頭那張表**跟著這個 PR 改了：第二份原本寫「只觀察、檔案匯入、試算、框架、合規率」，現在照這一份開頭的表分。
- **這一份新提的四題**（CONTROL-Q21 到 Q24）已經加進元件頁。
- **票**在 `issues/`，四張，都是 `draft`：01 框架和條文、02 對應和缺口（後端）；03 框架的畫面、04 控制項的條文和規則庫的篩選（前端）。
- **FEAT-0015 的草稿在這一份的兩個畫面上加數字**：框架的清單和框架頁的每一條條文旁邊多合規率。這一份的驗收條件不變。
- `docs/standards-map.md` 的 OSCAL 那一列寫「做 compliance 時評估」。這一份的評估是 CONTROL-Q24 的建議：只借用分層。題目定了之後改那一列。
