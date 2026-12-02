# FEAT-0017 用檔案匯入控制項：一批變更一起送出、一起核准（MVP-4 的第七份，控制項的第三份）

**草稿，還不能實作（2026-11-26）。** 這份規格從元件頁 `domains/compliance/controls.md` 寫出來，做它的 CONTROL-C07：用檔案一次匯入一批規則，一樣要核准。元件頁沒有寫「一批」怎麼送、怎麼核准；這裡把它列成新的題目（CONTROL-Q28），先照建議寫。下面〈先假設的答案〉列出每一題假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

FEAT-0011 做了規則庫：一次修改是一份**變更**，只管一條控制項，要另一個人核准才生效。FEAT-0013 讓控制項帶著檢查的內容。規則一多，這條路就不夠用了：

| | FEAT-0011（控制項的第一份） | 這一份 |
|---|---|---|
| 元件頁的編號 | CONTROL-C02 到 C04、C08 到 C11 | CONTROL-C07 |
| 一次改幾條控制項 | 一條 | 一批：最多 200 條 |
| 內容從哪裡來 | 在編輯畫面打 | 一個 JSON 檔，或從試算表貼上的列 |
| 怎麼核准 | 一份變更一個決定 | 一批一個決定：整批核准或整批退回，整批一起生效 |
| 帶不帶區域規則 | 帶 | 不帶，只有控制項的內容 |

MVP-4 的四個出場條件前六份已經都驗得到；這一份不對應出場條件，它讓公司現有的那一份基準進得來。

這一份疊在 smc-docs #64 上面。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| CONTROL-Q28 一批規則怎麼送審和核准（新題目） | 選項 1：一批一個決定。整批一起送出；核准的人整批核准或整批退回；核准時整批一起生效。批次裡的每一筆仍然是 FEAT-0011 的一份變更 | 選 2 時批次要記每一筆的決定，還要定「核准了一半」是什麼狀態；選 3 時沒有批次這個東西，只剩〈建立一批〉的檢查 |
| CONTROL-Q29 匯入的檔案用什麼格式（新題目） | 選項 1：JSON，內容的形狀和 API 一樣；另外可以從試算表貼上只有基本欄位的新控制項。後端不收檔案，只收契約的 JSON | 〈檔案和貼上的列〉；票 06。後端不用改 |
| CONTROL-Q30 匯入帶不帶各區域的綁定和值（新題目） | 選項 1：不帶。只有控制項的內容，含「全部區域生效」和參數的預設值 | 選 2、3 時 `NewControlChangeSetEntry` 多一段區域規則，送的人和核准的人都要有那些區域的資料範圍（CONTROL-Q15） |
| CONTROL-Q31 整批進來的新控制項要不要先只觀察（新題目） | 選項 1：建立一批時可以指定「新的控制項先只觀察到某一天」，畫面預設勾著 | `observeNewUntil`；選 2 時它變成必填，選 3 時拿掉 |
| CONTROL-Q32 誰可以整批讀出規則庫（新題目） | 選項 1：有 `compliance:read` 的人，每一頁留讀取紀錄 | `listControlDefinitions` 的 `x-smc-permission`；`security/authorization.md` |
| EVAL-Q25 一批變更要不要整批試算（新題目） | 選項 1：先不要。批次送出時不自動試算；批次裡任何一筆可以單獨試算 | 選 3 時多一種工作和一組合起來的數字，是另一份規格 |
| CONTROL-Q13 一次變更可以帶什麼 | 選項 1 不變：一份變更還是只管一條控制項。一批是好幾份變更合起來，不是一份變更跨好幾條（那是選項 3） | |
| CONTROL-Q05、Q14 誰核准 | 不變：送出的人以外的一個人，要有 `compliance:approve` | |
| CONTROL-Q15 核准的人要不要有區域的資料範圍 | 批次只改內容，所以不看資料範圍（FEAT-0011：只改內容的變更不看範圍） | CONTROL-Q30 選 2、3 時要看 |
| CONTROL-Q18 還沒送出的草稿誰看得到 | 不變：只有作者。批次的草稿和它的成員都是 | AC-0017-20 |
| CONTROL-Q20 被退回的能不能改了再送 | 不變：退回就定了。用同一份檔案再建一批 | |
| CONTROL-Q03 編號怎麼編 | 不變：自己填。檔案裡每一筆帶著編號，後端用它認是哪一條 | |
| CONTROL-Q25 只觀察由誰選、到期怎麼辦 | 不變。`observeNewUntil` 和 `observeUntil` 守同一個上限：明天到 90 天後 | AC-0017-11 |
| EVAL-Q22 送出變更時要不要自動試算 | 單獨一份照舊自動開；批次的成員不開（EVAL-Q25） | FEAT-0014 的 `submitControlChange` 不變，這一份的 `submitControlChangeSet` 不開 |
| AUDIT-Q14 大批的變更怎麼記 | 選項 1：對批次的每一個操作記一筆。核准時每一條控制項另外一筆，因為每一條都要查得到自己的歷程 | 〈稽核和讀取紀錄〉 |
| AUDIT-Q03 哪些資料算敏感 | 整份內容裡有參數的預設值，可能是網段：`listControlDefinitions` 記讀取 | |

### 和元件頁不一樣的地方

1. **後端不收檔案。** 元件頁寫「用檔案」。檔案由畫面讀、轉成契約的 JSON 再送，和 FEAT-0012 的整批貼上同一個做法。FEAT-0006 的上傳是給資料來源的：它有預覽、有被拒絕的列、一部分進得來；規則不能只進來一部分。
2. **多了讀出整個規則庫。** 元件頁只寫匯入。沒有它，JSON 檔就沒有來源：檢查的內容是在編輯畫面對著真的設定一條一條試出來的（FEAT-0013 的 `tryControlCheck`），沒有人會手寫。有了它，規則可以從測試的環境搬到正式的環境，也可以放進公司自己的版本控制。
3. **多了從試算表貼上。** 公司現有的基準多半是文件或試算表：有編號、名稱、嚴重度、說明，沒有檢查。這一種用貼的先進來（之後 FEAT-0012 才有控制項可以對到條文），檢查在編輯畫面一條一條補。
4. **不帶區域規則**（CONTROL-Q30）。哪個區域另外綁、各區域的值，照舊走 FEAT-0011 的變更。
5. **整批不試算**（EVAL-Q25）。改成「新的控制項先只觀察」：看到的是真的結果。

### 慣例沒寫到、草稿先這樣寫的

定案前要補進 `contracts/conventions.md`、`docs/data-design.md`：

- **匯出。** `contracts/conventions.md` 的待定事項有一條「批次操作與匯出的格式還沒定」。這一份的匯出不是後端給一個檔案：畫面一頁一頁讀 JSON（`listControlDefinitions`，照 API-30 分頁），自己組成檔案，檔名由畫面決定。所以 ASVS 5.4.1（檔名寫在 `Content-Disposition`）和 1.2.10（CSV 的公式）這一次都用不到。第一個由後端產生檔案的功能之前，那一條還是要定。
- **409 也帶 `errors`。** API-26 講的是一次有好幾個欄位不合規則。`control-change-set.entries-blocked` 是好幾個成員各有一個不能往下走的理由；`pointer` 指的是成員在清單裡的位置（`/entries/N`），照 FEAT-0011 的做法：`pointer` 的形狀就是建立時 body 的形狀，送出和核准時也照它。
- **`errors` 最多列 1,000 個**，照清單的順序取前面的。慣例沒有寫上限。
- **一個人最多幾筆。** 一個人同時最多 20 批草稿，超過回 409。慣例沒有這種寫法；一批最多兩百份內容，沒有上限的話一支寫錯的腳本就能把表塞滿。
- **成員的狀態用兩欄的外鍵跟著批次**（〈資料〉）。`docs/data-design.md` 沒有這種寫法；FEAT-0007 用同一招讓位址跟著資產的區域。
- **送出一批之前拿一把 advisory lock。** 編號要登記在平台的那張表（FEAT-0015 提過還沒有這張表）。

## Problem Statement

公司對網路設備和防火牆的要求，現在是一份文件或一張試算表，有幾十到幾百條。要讓 SMC 開始管，第一步是把它們放進規則庫。照 FEAT-0011，一條要開一份變更、送出、等另一個人核准：兩百條就是兩百次起草和兩百次核准，每一次核准都要寫說明。真的這樣做，核准會變成不看就按。

規則也不是寫一次就不動。檢查的內容要對著真的設定試，試的地方通常不是正式的環境；試好之後要整批搬過去。每年政策改版又是一批。這些都是「一批規則一起動」，而一批裡的每一條仍然要有人核准、仍然要留下誰送的、誰核准的、改了什麼。

一次進來一批沒在這個環境跑過的檢查，還有一個風險：核准的那一刻，一次多出幾千筆不合格、幾百張任務，而其中一半是檢查寫錯。

## Solution

- **一批變更。** 把一份清單（每一筆是編號和整份內容）建成一批：編號已經有控制項的是修改，沒有的是新增，和現在生效的一模一樣的不算。清單沒有提到的控制項不動。一批最多 200 筆。
- **不是全收就是全不收。** 清單裡有任何一筆不合規則，整批不建，每一個不合的地方一次列出來，指到是第幾筆的哪一欄。
- **一起送出、一起決定。** 批次先是只有作者看得到的草稿；送出之後，另一個人整批核准或整批退回。核准的那一刻整批一起生效，接著重新評估一次。批次裡的每一筆仍然是 FEAT-0011 的一份變更：看得到改前改後，控制項的每一版仍然指得到是哪一份變更訂的。
- **核准的人先看到會發生什麼。** 批次上有三個數：核准之後有幾條會正式評估（不合格的會登記成發現）、幾條只觀察、幾條不會評估任何設備。另外一個數：有幾條現在正式的，核准之後不再是。每一筆寫著它改了內容的哪幾個部分，批次上有每一個部分各有幾筆改到。
- **新的控制項可以先只觀察。** 建立一批時指定一個日期：這一批裡新的、有檢查的控制項，一律只觀察到那一天。
- **檔案和試算表。** 畫面讀 JSON 檔，或把從試算表貼上的列（只有基本欄位，只能是新的控制項）轉成同一種請求。格式不對在畫面就指出來。
- **讀出整個規則庫。** 一頁一頁讀出每一條生效中控制項的整份內容，畫面組成檔案。讀出來的檔案原樣匯得回去。

## User Stories

1. 身為訂規則的人，我想要把一個檔案裡的幾十條控制項一次放進來，這樣不用一條一條打。（CONTROL-C07）
2. 身為訂規則的人，我想要檔案有任何一筆不對時整批都不進來，而且一次告訴我每一個不對的地方在第幾筆的哪一欄，這樣我改完檔案再送一次就好。
3. 身為訂規則的人，我想要在送出之前看到這一批會新增幾條、修改幾條、幾條其實沒有變。
4. 身為訂規則的人，我想要把公司現有的基準（試算表裡的編號、名稱、嚴重度、說明）直接貼進來，檢查的內容之後再補。
5. 身為訂規則的人，我想要貼上的列不會動到已經有的控制項，因為它沒有帶參數和檢查。
6. 身為核准規則的人，我想要一批只決定一次、寫一次說明，並且看得到這一批的每一筆改了什麼。（CONTROL-C07 的「一樣要核准」）
7. 身為核准規則的人，我想要在核准之前知道：核准之後有幾條會馬上開始登記發現；有幾條原本在登記的會停下來；兩百筆裡哪幾筆動了檢查、模式或嚴重度。這樣我先看的是最要緊的那幾筆，不是從第一筆翻到最後一筆。
8. 身為資安主管，我想要一批規則整批一起生效，這樣說得出「現在生效的是哪一版基準」，不會有生效到一半的狀態。
9. 身為資安主管，我想要送出的人不能核准自己的批次，而且這件事不是靠畫面把按鈕藏起來。
10. 身為資安主管，我想要整批進來的新規則先只觀察一段時間，看過結果再轉正式，這樣不會一次多出一堆沒人看過的發現和任務。
11. 身為訂規則的人，我想要把在測試環境試好的規則整批搬到正式環境。
12. 身為訂規則的人，我想要把整個規則庫存成一個檔案，放進公司的版本控制；之後改檔案、再匯入，後端告訴我差在哪幾條。
13. 身為稽核人員，我想要每一批是誰建的、誰送的、誰核准的、帶了哪幾條都有紀錄；每一條控制項的每一版仍然查得到是哪一次核准的。
14. 身為稽核人員，我想要有人整批讀出規則庫時留下紀錄。

## Implementation Decisions

### 模組和契約

- 都在 `compliance` 模組，契約的 tag 是 `compliance`。這個 PR 加了十個操作（共 162 個）。
- 不新增權限：四種動作沒有動。`security/authorization.md` 的三列說明跟著加了一句。
- 種類代碼多一個：`control-change-set`（有自己的頁面）。
- 動到 FEAT-0011 做出來的地方：變更多一個「屬於哪一批」，六個操作多一種拒絕，清單多兩個條件（〈請別的規格多做的事〉）。動到 FEAT-0014 的：一次評估多寫明是哪一批。

### 操作

| 操作 | 方法和路徑 | 權限 | 另外的規則 | 讀取紀錄 |
|---|---|---|---|---|
| `listControlChangeSets` | `GET /api/v1/control-change-sets` | `compliance:read` | 別人的草稿不在裡面 | 不記 |
| `createControlChangeSet` | `POST /api/v1/control-change-sets` | `compliance:write` | 一個人最多 20 批草稿 | |
| `getControlChangeSet` | `GET /api/v1/control-change-sets/{changeSetId}` | `compliance:read` | 別人的草稿是 404 | 不記：沒有內容 |
| `deleteControlChangeSet` | `DELETE /api/v1/control-change-sets/{changeSetId}` | `compliance:write` | 只有作者；只有草稿 | |
| `listControlChangeSetEntries` | `GET /api/v1/control-change-sets/{changeSetId}/entries` | `compliance:read` | 別人的草稿是 404 | 不記：沒有內容 |
| `submitControlChangeSet` | `POST …/{changeSetId}/submission` | `compliance:write` | 只有作者 | |
| `withdrawControlChangeSet` | `POST …/{changeSetId}/withdrawal` | `compliance:write` | 只有作者 | |
| `approveControlChangeSet` | `POST …/{changeSetId}/approval` | `compliance:approve` | 不是作者 | |
| `rejectControlChangeSet` | `POST …/{changeSetId}/rejection` | `compliance:approve` | 不是作者 | |
| `listControlDefinitions` | `GET /api/v1/control-definitions` | `compliance:read` | 只有生效中的 | 記，這一頁的每一條 |

- 六個改變狀態的操作都留稽核紀錄（〈稽核和讀取紀錄〉）。
- `deleteControlChangeSet` 照 API-50 帶 `If-Match`；`approveControlChangeSet`、`rejectControlChangeSet` 也帶，和 FEAT-0011 的核准一樣：核准的是他讀到的那一版。
- 都不受區域管轄：批次只有控制項的內容，沒有任何區域的東西。所以沒有 API-39 的三個條件，也不跟頂部列的環境範圍。
- 一筆成員的整份內容不在這幾個操作裡：用 FEAT-0011 的 `getControlChange` 讀（那個操作本來就記讀取）。

### 例子

驗收條件用同一個例子。今天是 2026-11-26；平台有內建的 `generic-indented` 和 `generic-braced`。

**規則庫原本有三條：**

| 編號 | 狀態 | 第幾版 | 內容 |
|---|---|---|---|
| `GR-CFG-001` | 生效 | 1 | 和檔案 A 的第一筆一模一樣 |
| `GR-CFG-002` | 生效 | 1 | 和檔案 A 的第二筆差兩處：嚴重度是 `medium`；`maxIdleMinutes` 的預設值是 15 |
| `GR-ACL-009` | 退役 | 2 | |

**檔案 A**（`baseline-2026.json`）：

```json
{
  "format": "smc-controls",
  "version": 1,
  "controls": [
    { "code": "GR-CFG-001",
      "definition": {
        "name": "管理介面不開明文的遠端登入",
        "ruleType": "cfg", "severity": "high", "isBoundEverywhere": true,
        "remediation": "關掉 telnet，改用 SSH。",
        "checks": [
          { "platforms": ["generic-braced"],
            "rules": [{ "label": "沒有開 telnet", "within": ["system", "services"], "expect": "absent", "line": "telnet" }] }
        ] } },
    { "code": "GR-CFG-002",
      "definition": {
        "name": "閒置的管理連線會自動登出",
        "ruleType": "cfg", "severity": "high", "isBoundEverywhere": true,
        "parameters": [
          { "name": "maxIdleMinutes", "label": "閒置幾分鐘登出", "valueType": "integer", "strictness": "max",
            "defaultValue": { "integerValue": 10 } }
        ],
        "checks": [
          { "platforms": ["generic-indented"],
            "rules": [{ "label": "閒置時間有設，而且不超過上限",
                        "within": ["line vty <rest>"], "expect": "present", "line": "exec-timeout <minutes:int> <rest>",
                        "where": [{ "capture": "minutes", "operator": "lte", "parameter": "maxIdleMinutes" }] }] }
        ] } },
    { "code": "GR-CFG-003",
      "definition": {
        "name": "時間伺服器都在允許的網段裡",
        "ruleType": "cfg", "severity": "medium", "isBoundEverywhere": true,
        "parameters": [
          { "name": "timeServerNetworks", "label": "時間伺服器所在的網段", "valueType": "cidr-list", "strictness": "site",
            "defaultValue": { "cidrListValue": ["192.0.2.0/28"] } }
        ],
        "checks": [
          { "platforms": ["generic-indented"],
            "rules": [{ "label": "每一個時間伺服器都在允許的網段裡",
                        "expect": "each", "line": "ntp server <s:word> <rest>",
                        "where": [{ "capture": "s", "operator": "within", "parameter": "timeServerNetworks" }] }] }
        ],
        "mode": "observe", "observeUntil": "2026-12-26" } },
    { "code": "GR-FW-001",
      "definition": {
        "name": "對外的防火牆規則不允許任何來源",
        "ruleType": "fw", "severity": "critical", "isBoundEverywhere": true,
        "description": "檢查的內容之後在編輯畫面補。" } }
  ]
}
```

畫面把 `controls` 原樣放進請求的 `entries`，加上名稱和檔名。**建出來的一批：**

| 位置 | 編號 | 後端怎麼看 | 成員 | 改了哪些部分 | 核准之後 |
|---|---|---|---|---|---|
| 0 | `GR-CFG-001` | 和現在生效的一樣 | 不留，算進「沒有變的」 | | |
| 1 | `GR-CFG-002` | 現有的，內容不一樣 | `update` | `severity`、`parameters` | `enforce`：有檢查、全部區域生效、正式 |
| 2 | `GR-CFG-003` | 新的編號 | `create` | | `observe`：有檢查，只觀察到 12 月 26 日 |
| 3 | `GR-FW-001` | 新的編號 | `create` | | `none`：沒有檢查 |

批次的四個數：成員 3、新增 2、修改 1、沒有變的 1。「核准之後」的三個數：`enforce` 1、`observe` 1、`none` 1；`stopsEnforcingCount` 是 0（`GR-CFG-002` 現在是 `enforce`，核准之後也是；兩條新的現在是 `none`）。`changedPartCounts`：`severity` 1、`parameters` 1。

**請求多帶 `observeNewUntil` 是 12 月 10 日時**：`GR-CFG-003` 的成員是只觀察到 12 月 10 日（蓋掉檔案寫的 26 日）。`GR-FW-001` 沒有檢查，照檔案；`GR-CFG-002` 是現有的，照檔案。

**核准之後：** `GR-CFG-002` 是第 2 版（嚴重度 `high`、預設值 10）；`GR-CFG-003` 和 `GR-FW-001` 存在，各是第 1 版；`GR-CFG-001` 沒有動。多一筆評估，寫著是這一批。

**同一份檔案再送一次：** 四筆都和現在生效的一樣，回 422 `control-change-set.no-change`。

**檔案 B**（四筆都有問題），回 422 `control-change-set.content-invalid`，什麼都沒建：

| 位置 | 這一筆 | `errors` 裡的 `pointer` | `code` |
|---|---|---|---|
| 0 | 編號是 `GR-ACL-009`（已經退役） | `/entries/0/code` | `control.retired` |
| 1 | 新的 `GR-CFG-010`，檢查寫給 `vendor-x`，沒有這個平台 | `/entries/1/definition/checks/0/platforms/0` | `control.check-platform-unknown` |
| 2 | 編號又是 `GR-CFG-010` | `/entries/2/code` | `control-change-set.code-repeated` |
| 3 | `GR-CFG-002`，沒有帶檢查，`maxIdleMinutes` 的型別寫成 `string-list`（方向 `subset`） | `/entries/3/definition/parameters/0/valueType` | `control.parameter-type-changed` |

檔案 A 轉成的請求用契約的 `NewControlChangeSet` 驗過；四筆的檢查用 FEAT-0013 的參考實作驗過。

### 檔案和貼上的列

這一節是畫面的事。後端只認契約的 `NewControlChangeSet`。

**檔案**是一個 JSON 物件：

| 欄位 | 內容 |
|---|---|
| `format` | 固定是 `smc-controls` |
| `version` | 固定是 `1` |
| `exportedAt` | 讀出來的時間。只是給人看的，匯入時不管它 |
| `controls` | 陣列。每一筆是 `code` 和 `definition`，形狀就是契約的 `NewControlChangeSetEntry` |

- 畫面先檢查格式，再送：不是 JSON、`format` 或 `version` 不對、有不認得的最上層欄位、某一筆不合契約的 schema（少了必填的、多了不認得的、字數、列舉、編號的格式），都在畫面指出是第幾筆的哪一欄，不送請求。不認得的欄位是擋下來，不是略過：有人在檔案裡多寫了一段以為會生效的東西，要讓他知道沒有。
- 檢查用的是契約產生的 schema，不另外手寫一份（〈平台要先做的事〉）。這一層只是方便：後端照契約再擋一次，那時回的是平台的 400，不說是哪一欄。
- 同一個編號在檔案裡出現兩次，畫面先指出來。
- **超過 200 筆**的檔案，畫面照順序分成幾批，一批一批送，名稱後面加「（1/2）」「（2/2）」。每一批各自是一個批次、各自送出、各自核准。前面的建成了、後面的被拒絕時，畫面寫明哪幾批已經是草稿。
- **請求太大。** 平台一個請求最多收 2 MB（超過回 413）。內容很長的控制項，不到 200 筆就會超過：畫面送之前先算每一批的大小，超過 1.5 MB 就在那裡切開，和超過 200 筆是同一種分法。
- 之後契約的 `ControlDefinitionInput` 加了選填的欄位，舊的檔案照樣匯得進來。新版讀出來的檔案拿到舊版去，畫面會說有不認得的欄位。`version` 只有在檔案的外層改了才加。
- 檔案的內容不寫進瀏覽器的儲存（`AGENTS.md` 底線 6）。

**從試算表貼上**：一個文字框，貼上從試算表複製的列。

| 欄 | 對到 | 沒寫時 |
|---|---|---|
| 編號 | `code` | 必填 |
| 名稱 | `definition.name` | 必填 |
| 類型 | `ruleType`：`fw`、`acl`、`cfg`，或「防火牆規則」「交換器的 ACL」「設定基準」 | 必填 |
| 嚴重度 | `severity`：`critical`、`high`、`medium`、`low`，或「重大」「高」「中」「低」 | 必填 |
| 說明 | `description` | 沒有說明 |
| 怎麼修 | `remediation` | 沒有 |
| 適用的設備種類 | `assetTypes`，用分號或頓號分開 | 每一種 |
| 全部區域生效 | `isBoundEverywhere`：「是」「否」、`true`、`false` | 是 |

- 欄位用 Tab 分開（從試算表複製就是）；也收逗號分開、有引號的。第一列是欄位的名稱就照名稱對，不是就照上面的順序。空白的列略過。
- 送出之前先在畫面列出拆出來幾筆、每一筆每一欄讀成什麼，「全部區域生效」沒寫而當成「是」的看得出來。
- **貼上的只能是新的控制項**：請求一律帶 `isNewOnly`。貼上的列沒有參數和檢查；如果讓它改已經有的控制項，就是把那一條的參數和檢查清掉。
- 「全部區域生效」沒寫時當成「是」：公司的基準大多是全公司都要守的。寫錯的代價是之後補了檢查會多評一些設備，那時候看得到；當成「否」的代價是這一條哪裡都沒在管，而且沒有人會發現。

### 建立一批

`createControlChangeSet` 收名稱、選填的說明和來源的檔名、`isNewOnly`、`observeNewUntil`，和 1 到 200 筆 `entries`。依序：

1. **草稿的上限。** 作者已經有 20 批草稿時回 409 `control-change-set.too-many-drafts`。
2. **每一筆的編號是誰的。** 有下面的情況，這一筆記一個錯，不往下看：
   - 同一個編號在前面的筆出現過：`control-change-set.code-repeated`（記在後面那一筆）。
   - 編號是一條已經退役的控制項：`control.retired`。退役的編號不再用（FEAT-0011）。
   - 編號還沒有控制項，但有一份在等核准的變更要用它：`control.code-taken`。
   - `isNewOnly` 是真的，而編號已經有控制項：`control.code-taken`。
3. **是修改還是新增。** 編號有生效中的控制項，這一筆是對它的修改，`baseVersion` 是它這一刻的 `version`；沒有，這一筆是新增。
4. **沒有變的不留。** 修改的那幾筆，內容和現在生效的一樣（下面〈什麼算一樣〉），就不建成員，只算進 `unchangedCount`，也不再檢查。
5. **先只觀察。** 有 `observeNewUntil` 時，新增的、內容有檢查的每一筆，`mode` 改成 `observe`、`observeUntil` 改成那一天，不管清單原本怎麼寫。修改的、沒有檢查的不動。`observeNewUntil` 自己要在明天到 90 天後之間，不在的話記一個錯（`pointer` 是 `/observeNewUntil`，`code` 是 `control.observe-until-invalid`）。
6. **內容的檢查。** 剩下的每一筆照 FEAT-0011〈規則和錯誤碼〉第二張表裡 `/definition` 底下的每一條、FEAT-0013〈檢查怎麼寫〉那張表的每一條檢查：新增的照新增，修改的對著那條控制項現在生效的內容和以前的版本。`pointer` 是 `/entries/N` 接上原本的。和單獨一份變更是同一段程式。
7. **結果。** 有任何錯：422 `control-change-set.content-invalid`，`errors` 把每一筆的每一個錯都列出來（最多 1,000 個，照筆的順序），什麼都不建。沒有錯、但一個成員都沒有：422 `control-change-set.no-change`。否則建立批次和它的成員，都是草稿，回 201。

**什麼算一樣。** 先把沒寫的補成預設（沒寫的清單是空的，`mode` 沒寫是 `enforce`），再一個部分一個部分比：

| 部分 | 怎麼比 |
|---|---|
| `name`、`ruleType`、`severity`、`description`、`remediation`、`isBoundEverywhere` | 完全一樣。文字不去頭尾的空白 |
| `assetTypes` | 當成集合：順序和重複不算 |
| `parameters` | 照順序一個一個比：名稱、`label`、型別、方向、預設值。清單型的預設值當成集合 |
| `checks` | 照順序一組一組比。`platforms` 當成集合；`rules` 照順序，每一欄完全一樣；空的 `within`、`having`、`lacking`、`where` 等於沒寫 |
| `mode` | `mode` 和 `observeUntil` 都一樣 |

- 參數和規則的順序算數：畫面照這個順序顯示，證據用「第幾條規則」指。
- `changedParts` 就是這張表裡比出來不一樣的那幾個部分。FEAT-0011 的 `control-change.no-change` 用同一段比較。
- `listControlDefinitions` 回的內容，每個清單都在、`mode` 一定有；原樣送回來，照這張表每一筆都是一樣的。
- FEAT-0040 的草稿：`checks` 這個部分包含 `ruleChecks`（設備規則的檢查）。比的時候照順序一條一條、每一欄完全一樣；空的 `select`、`where` 等於沒寫，沒寫的 `appliesTo` 是 `enabled`。「內容有檢查」也包含這一種：`hasChecks`、`evaluationOnApproval`、「先只觀察」都把它算進去。

**不看資料範圍**：批次沒有任何區域的東西，一個區域都沒有的人也建得起來。

### 批次和它的成員

一批的**成員**就是 FEAT-0011 的變更（`revision`，只帶內容，不帶區域規則），多記三件事：屬於哪一批、在清單裡的位置、改了哪幾個部分。

- **位置**是那一筆在 `entries` 裡是第幾個，從 0 起算。沒有變而不留的那幾筆，位置就空著：`errors` 的 `pointer`、畫面的表、原本的檔案，三邊用的是同一個數。
- **成員的狀態就是批次的狀態**：草稿、等核准、已核准、已退回，四種都一樣。改的是批次，成員由資料庫跟著改（〈資料〉）。
- **成員不能單獨動。** 對成員叫 FEAT-0011 的 `replaceControlChange`、`deleteControlChange`、`submitControlChange`、`withdrawControlChange`、`approveControlChange`、`rejectControlChange`，回 409 `control-change.in-set`。它排在「是誰」後面、其他 409 前面：不是作者的人拿到的仍然是 403。
- **成員讀得到、試得了。** `getControlChange` 回整份內容、改前改後要用的東西和 `impact`，多一個 `changeSetId`。`startControlChangeTrial` 可以對單獨一筆成員開試算（草稿只有作者）。
- **成員在變更的清單裡。** `listControlChanges` 照舊列出它們，每一筆有 `changeSetId`；多兩個條件：`changeSetId`（只要這一批的）和 `isInChangeSet`（只要成員，或只要單獨的）。
- **草稿不能改。** 批次建好之後內容就定了。要改，刪掉這一批，改檔案，再建一批。
- **控制項上的「有變更在等核准」**（FEAT-0011 的 `hasPendingChange`、`pendingChangeId`）照舊：批次在等核准時，它指到那一筆成員。

`listControlChangeSetEntries` 照位置列出成員，每一筆有：位置、成員的識別碼、`action`（`create`、`update`）、控制項的識別碼（新增的在核准之前沒有）、編號、名稱、類型、嚴重度、模式、有沒有檢查、`changedParts`、`evaluationNow`、`evaluationOnApproval`。可以用 `action`、`changedPart`、`evaluationOnApproval` 篩。它不帶參數和檢查的內容。

### 核准之後會怎樣

批次還沒決定時，每個成員有 `evaluationOnApproval`（核准之後）和 `evaluationNow`（現在），批次有三個數（`effect`），加起來等於成員數：

| 值 | 意思 | 條件 |
|---|---|---|
| `none` | 核准之後不會評估任何設備 | 內容沒有檢查；或核准之後它不在任何區域生效 |
| `observe` | 會評估，只觀察 | 不是 `none`，而且 `mode` 是 `observe` |
| `enforce` | 會評估，不合格的登記成發現 | 不是 `none`，而且 `mode` 是 `enforce` |

- 「在任何區域生效」：內容的 `isBoundEverywhere` 是真的，或這條控制項有區域自己綁了它（FEAT-0011 存在控制項上的 `bound_zone_count` 大於 0）。新增的控制項還沒有區域規則，只看 `isBoundEverywhere`。
- **`evaluationNow`** 用同一張表，看的是那條控制項現在生效的內容；新增的控制項是 `none`。
- **`stopsEnforcingCount`**：現在是 `enforce`、核准之後不是的有幾筆。這幾條控制項核准之後不再登記發現；照 FEAT-0013，它們原本開著的發現在下一次評估時標成已解決，照 FEAT-0016，發現都解決的任務會自己結束。一批裡藏一筆「把正式的改成只觀察」或「把檢查拿掉」，後果比其他兩百筆加起來都大，所以單獨數。
- **`changedPartCounts`**：批次上另外有「每一個部分各有幾筆修改動到」，是建立時存下來的。它和上面的數是給核准的人排先後用的：先看動了 `checks`、`mode`、`isBoundEverywhere`、`severity` 的那幾筆。
- **讀的時候才算**（`changedPartCounts` 除外）。批次建好之後，有人另外核准了一份拿掉綁定的變更，再讀就不一樣了。
- 它回答的是「核准這一筆會不會開始產生結果和發現」，不是「會有幾筆不合格」。後面那個要試算（EVAL-Q25），或先只觀察。
- 已經決定的批次沒有這兩樣。

### 送出和收回

`submitControlChangeSet`（只有作者、只有草稿）：

1. 先拿 `compliance` 模組送出批次用的那一把 advisory lock，交易結束才放。兩批同時送出時一批等另一批；量過，沒有它的話重疊的兩批會互相等到資料庫中止其中一邊（〈資料〉）。單獨一份變更的送出不拿。
2. 每個成員再看一次，有下面的情況就記一個錯，`pointer` 是 `/entries/N`：
   - 控制項的 `version` 已經不是成員的 `baseVersion`：`control-change.stale`。
   - 這條控制項已經有另一份變更在等核准：`control-change.pending-exists`。
   - 新增的那個編號已經有控制項，或有另一份在等核准的變更要用：`control.code-taken`。
   - 控制項已經退役：`control.retired`。
   有任何一個：409 `control-change-set.entries-blocked`。
3. 內容照〈建立一批〉第 6 步再檢查一次（日期會過、平台是另外管的）。有錯：422 `control-change-set.content-invalid`。
4. 都沒有：批次改成等核准、記下時間，成員跟著。**不開試算。**

- 被擋下時批次和每個成員都還是草稿。過時的成員沒有辦法單獨修：刪掉這一批，用同一份檔案再建，新的一批照現在的版本寫。
- 第 2 步的檢查是為了在回應裡說得出是哪幾筆。真正擋住「同一條控制項兩份在等」的是 FEAT-0011 的兩個唯一索引：就算第 2 步漏了，改狀態的那一句也會整句失敗，後端把它轉成同一個 409。
- **批次在等核准時**，它裡面的每一條控制項都算「有一份在等」：對它們送出別的變更（單獨的，或另一批）會被擋下；起草不限。所以批次送出之後，它的成員不會再過時。

`withdrawControlChangeSet`（只有作者、只有等核准的）：批次改回草稿，成員跟著。成員已經開的試算留著。

`deleteControlChangeSet`（只有作者、只有草稿、帶 `If-Match`）：批次、它的每個成員和成員的試算一起刪掉。

### 核准和退回

`approveControlChangeSet`（有 `compliance:approve`、不是作者、帶 `If-Match` 和說明）。在同一筆交易裡：

1. 每個成員照〈送出和收回〉的第 2、3 步再看一次。有擋住的：409 或 422，什麼都不生效。
2. 批次改成已核准，記下誰、什麼時候、說了什麼；成員跟著。
3. 成員照編號的順序一筆一筆生效，做的是 FEAT-0011 核准一份變更時對控制項做的事：新增的建立控制項（生效中、第 1 版）；修改的多一版、換成新的內容；控制項的 `version` 加一。每個成員記下決定的人、時間、同一句說明，和它產生的是第幾版。
4. 開一筆評估（FEAT-0014 的「一次評估」）：起因是 `control`，寫著這一批（`changeSetId`），不寫哪一條控制項。要評的設備，每個成員照 FEAT-0014〈什麼時候重評〉「核准之後」那一列各自算，合起來，同一台只評一次。批次記下這一筆評估的識別碼。
5. 稽核紀錄。

- **一起生效或都不生效**：任何一步失敗，整筆交易還原。
- 核准之後，新的版本什麼時候有結果、只觀察的不登記發現，都照 FEAT-0013 和 FEAT-0014，這一份沒有另外的規則。
- 不看資料範圍。

`rejectControlChangeSet`（同樣的三個條件）：批次改成已退回，成員跟著，每個成員記下同一句說明。規則庫不變，不開評估。退回就定了；同一份檔案可以再建一批。

**檢查的順序**，好幾個拒絕的理由同時成立時回前面的那一個，和 FEAT-0011 一樣：

1. 平台先回的：401、403 `auth.forbidden`、400、428。
2. 404：批次不存在，或是別人的草稿。
3. 403：不是作者（`control-change-set.not-author`）；是作者卻要決定（`control-change-set.own-proposal`）。
4. 412：`If-Match` 不是現在的版本。
5. 409，依序：狀態不對（`not-draft`、`not-proposed`）、草稿太多、成員被擋住（`entries-blocked`）。
6. 422：內容不合規則、沒有改到東西。

### 讀出整個規則庫

`listControlDefinitions` 一頁一頁回生效中的控制項，照編號排，每一筆是控制項的識別碼、編號、第幾版和整份生效的內容。

- 退役的不在裡面：它們的編號不能再用，匯不回去。
- 可以用類型篩。沒有別的條件：這是「整個規則庫」，不是另一張清單。
- 內容的形狀是 `ControlDefinition`（回應的那一種）。它每一欄都收得進 `ControlDefinitionInput`，所以畫面可以原樣放進檔案、再原樣送回來。
- **它帶著參數的預設值**，可能是管理網段：每一頁留一筆讀取紀錄，寫著這一頁的每一條控制項。
- 不帶：各區域的綁定和值、對到哪些條文、版本的歷程、誰核准的。那些不是內容。

### 誰看得到什麼

| 資料 | 誰看得到 | 做在哪裡 |
|---|---|---|
| 批次：還沒送出的，和它的成員 | 只有作者。別人拿識別碼來是 404（API-24） | 模組的查詢 |
| 批次：送出之後，它的名稱、數字、狀態、誰決定的 | 有 `compliance:read` 的人 | 不受區域管轄（AUTHZ-14） |
| 成員的清單 | 看得到那一批的人 | 同上 |
| 一筆成員的整份內容 | 看得到那一批的人，用 `getControlChange` | FEAT-0011；記讀取 |
| 整個規則庫的內容 | 有 `compliance:read` 的人（CONTROL-Q32） | 記讀取 |

- 核准的人沒有另外的特權：他看得到的和有 `compliance:read` 的人一樣。
- 控制項的內容本來就是有 `compliance:read` 的人都看得到的（CONTROL-Q10）；這一份沒有讓誰多看到東西，只是一次看得到比較多。

### 資料

都在 `compliance` schema。

- **`compliance.control_change_set`**：`title`、`description`、`source_name`、`state`（和變更一樣的四種，`CHECK`）、`is_new_only`、`observe_new_until`、`entry_count`、`new_control_count`、`changed_control_count`、`unchanged_count`、`changed_part_counts`（`jsonb`：部分的名稱對到筆數）、`created_by`（資料庫從交易的 `app.actor` 填）、`submitted_at`、`decided_by`、`decided_at`、`decision_comment`、`evaluation_run_id`，和 DC-32 的共同欄位。不受區域管轄，沒有 row policy；「別人的草稿看不到」做在查詢。讓資料庫自己擋的兩條：
  - `CHECK`：`decided_by` 不等於 `created_by`。
  - `UNIQUE (id, state)`：給成員的外鍵用。
- **`compliance.control_change`**（FEAT-0011 的表）多三欄：`change_set_id`、`set_position`、`changed_parts`（文字的陣列）。
  - `CHECK`：`change_set_id` 和 `set_position` 要嘛都有、要嘛都沒有。同一批裡位置不重複。
  - **外鍵是兩欄**：`(change_set_id, state)` 對 `control_change_set (id, state)`，`ON UPDATE CASCADE`、`ON DELETE CASCADE`。批次的狀態一改，成員的 `state` 由資料庫跟著改；單獨把一個成員改成別的狀態會被拒絕。不屬於任何一批的變更 `change_set_id` 是空的，外鍵不管它。
  - FEAT-0011 的兩個唯一索引（同一條控制項、同一個新編號，各只能有一份 `proposed`）不用改：成員的 `state` 是真的欄位，照樣受它們管。
- **`compliance.evaluation_run`**（FEAT-0013 的表）多 `change_set_id`。
- 資料庫不擋的兩件事要靠程式和測試：成員被單獨刪掉、成員被移出批次。模組裡沒有做這兩件事的路。
- **給實作的一個提醒**：成員的 `state` 是資料庫改的，Hibernate 手上已經讀進來的成員不會知道。改批次狀態的那一段不要先把成員讀進來；改完要用成員就重新讀。

量過（`docs/measurements/2026-11-23-postgres18/README.md`〈一批變更：一起送出、一起決定〉，只到 SQL 這一層，5,000 條控制項、每份內容大約 3,400 個字元）：

| 量了什麼 | 結果 |
|---|---|
| 改批次那一列的狀態 | 180 個成員跟著；單獨改一個成員被外鍵拒絕 |
| 批次裡有一條控制項已經有變更在等，批次送出 | 被唯一索引拒絕，批次和成員都還是草稿 |
| 批次在等核准時，對它的控制項或它的新編號送出另一份 | 被唯一索引拒絕 |
| 作者核准自己的批次 | 被 `CHECK` 拒絕 |
| 兩批重疊、順序相反、同時送出，100 輪 | 不拿鎖：6 到 34 輪死結（一邊等一秒後被中止），其餘是一批成功、一批被拒絕。先拿 advisory lock：100 輪都是一批成功、一批被拒絕，最久等 3.4 毫秒。兩種都沒有兩批同時在等的 |
| 200 筆的一批：建立、送出、核准、退回、刪除 | 17、7、28、6、0.5 毫秒 |
| 成員的清單一頁、「核准之後」的三個數 | 0.7、3.9 毫秒 |

### 規則和錯誤碼

平台已經回的（401、403 `auth.forbidden`、400、404 `request.not-found`、412、428）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 批次不存在，或是別人還沒送出的草稿 | 404 | `control-change-set.not-found` |
| 刪掉、送出、收回的人不是作者 | 403 | `control-change-set.not-author` |
| 核准或退回自己送出的批次 | 403 | `control-change-set.own-proposal` |
| 刪掉、送出的不是草稿 | 409 | `control-change-set.not-draft` |
| 收回、核准、退回的不是等核准的 | 409 | `control-change-set.not-proposed` |
| 作者已經有 20 批草稿 | 409 | `control-change-set.too-many-drafts` |
| 送出或核准時，有成員現在不能等核准、不能生效 | 409 | `control-change-set.entries-blocked`，帶 `errors` |
| 清單或成員的內容不合規則 | 422 | `control-change-set.content-invalid`，帶 `errors` |
| 清單裡每一筆都和現在生效的一樣 | 422 | `control-change-set.no-change` |
| 對批次的成員叫單獨一份變更的六個操作 | 409 | `control-change.in-set` |

`errors` 裡的 `pointer` 和 `code`（`N` 是那一筆在清單裡的位置）：

| `pointer` | `code` | 什麼時候 |
|---|---|---|
| `/entries/N/code` | `control-change-set.code-repeated` | 建立：這個編號在前面的筆出現過 |
| `/entries/N/code` | `control.retired` | 建立：編號是一條退役的控制項 |
| `/entries/N/code` | `control.code-taken` | 建立：新的編號有一份在等核准的變更要用；或 `isNewOnly` 而編號已經有控制項 |
| `/observeNewUntil` | `control.observe-until-invalid` | 建立：不在明天到 90 天後之間 |
| `/entries/N/definition/…` | FEAT-0011 和 FEAT-0013 那兩張表的每一種 | 建立、送出、核准 |
| `/entries/N` | `control-change.stale` | 送出、核准：控制項已經不是成員寫的時候的那一版 |
| `/entries/N` | `control-change.pending-exists` | 送出、核准：這條控制項有另一份在等核准 |
| `/entries/N` | `control.code-taken` | 送出、核准：新的編號已經有人用，或有人在等 |
| `/entries/N` | `control.retired` | 送出、核准：控制項已經退役 |

- 一次把找得到的都列出來，最多 1,000 個，照位置的順序。一筆有編號的錯就不看它的內容。
- 0 筆、超過 200 筆、編號的格式、沒有名稱、每一筆內容不合契約的地方、核准或退回沒有寫說明，都由平台照契約回 400。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。

### 稽核和讀取紀錄

寫法照 FEAT-0003。

- 對批次的六個操作各記一筆，對象的種類是 `control-change-set`：
  - 建立：名稱、來源的檔名、`isNewOnly`、`observeNewUntil`、四個數，和每個成員的編號、動作、變更的識別碼。**不記內容**：內容在成員裡，而且建好之後不會變。
  - 送出、收回、刪除：狀態從什麼變成什麼。
  - 核准、退回：決定的人寫的話；核准另外帶那一筆評估的識別碼。
- 核准時每一條改到的控制項另外各記一筆，種類 `control`，和 FEAT-0011 核准一份變更時一樣：新增的帶內容，修改的帶改前和改後。「誰」是核准的人；內容裡帶成員和批次的識別碼。一批 200 筆就是 201 筆，照 FEAT-0003 在交易的最後才寫。
- 成員自己（種類 `control-change`）不另外記：它的每一次狀態改變就是批次的那一筆。
- 被拒絕的請求不記稽核。
- 讀取紀錄由平台照契約記：`listControlDefinitions`（種類 `control`，這一頁每一條的識別碼）。批次、批次的清單和成員的清單沒有任何值，不記；成員的整份內容走 `getControlChange`，它本來就記。
- 控制項的名稱、說明、樣式、預設值不進 log。

### 畫面

都在 Console。元件照 `design/components/`，清單照 `design/patterns.md`〈清單頁的骨架〉，核准和退回照〈高影響操作〉。`SPEC-GAP(FEAT-0017)`：**這幾個畫面都沒有設計稿**，prototype 沒有畫過匯入；先照下面的文字和設計系統做，截圖給使用者看過再定。

| 畫面 | 誰 | 內容和操作 | API |
|---|---|---|---|
| 規則庫（`/controls`，FEAT-0011 的畫面）右上多兩個按鈕 | 「匯入」：有 `compliance:write` 的人。「匯出」：有 `compliance:read` 的人 | | |
| 匯入（`/controls/import`） | 有 `compliance:write` 的人 | 兩個分頁：「檔案」「從試算表貼上」。下面是共同的：這一批的名稱（必填，預設是檔名加日期）、說明、「新的控制項先只觀察到」和日期（預設勾著、30 天後）。先列出讀到幾筆、每一筆的編號和名稱；按「建立草稿」才送 | `createControlChangeSet` |
| 批次頁（`/control-change-sets/{id}`） | 看得到這一批的人 | 頁首：名稱、狀態、來源的檔名、誰建的、什麼時候送出、誰決定的和他說的話、先只觀察到哪一天。四個數。「核准之後」的三個數，各一句話；`stopsEnforcingCount` 不是 0 時多一條警示。修改的那幾筆各動了哪些部分的筆數，點一個就是那個篩選。成員的表：第幾筆、編號、名稱、新增或修改、改了哪些部分、類型、嚴重度、模式、有沒有檢查、「現在 → 核准之後」；三個篩選。點一列開那份變更的頁。作者：「送出」「收回」「刪除」。核准的人：「核准這一批」「退回這一批」 | `getControlChangeSet`、`listControlChangeSetEntries` |
| 變更（`/control-changes`，FEAT-0011 的畫面）多一個分頁「批次」 | 有 `compliance:read` 的人 | 批次的清單：名稱、狀態、幾筆、誰、什麼時候；可以只看等核准的、只看我的。分頁上寫著有幾批在等核准。原本的三個分頁只列單獨的變更 | `listControlChangeSets`、`listControlChanges` |
| 變更頁（FEAT-0011 的畫面），開的是一筆成員時 | 看得到的人 | 最上面一條橫幅：「這份變更屬於批次『…』，和那一批一起送出、一起決定」，連過去。原本的「修改」「送出」「收回」「刪除」「核准」「退回」不顯示；「試算」還在 | `getControlChange` |
| 匯出（規則庫上的 Dialog） | 有 `compliance:read` 的人 | 說明：檔案裡是每一條生效中控制項的整份內容；參數的預設值可能包含網段，檔案離開 SMC 之後照公司的資料分級保管；這一次讀取會留紀錄。按下後顯示讀到第幾條，讀完才產生檔案，檔名是 `smc-controls-` 加日期 | `listControlDefinitions` |

- **錯誤的表。** 建立被拒絕（422）時，匯入頁把 `errors` 列成表：第幾筆、編號、哪一欄（從 `pointer` 讀出來）、為什麼（照 `code` 的中文訊息）。檔案的檢查和後端的檢查用同一張表顯示，使用者不用分是誰說的。
- **「第幾筆」從 1 起算**，是位置加一（`/entries/0` 是第 1 筆）。檔案的檢查、後端回的錯、成員的表，畫面上用的是同一個數；分成好幾批時，它仍然是在原本檔案裡的第幾筆。
- **送出被擋下**（409 `entries-blocked`）時，批次頁把每一個錯對回成員的那一列，寫明原因，並說明：這一批改不了，刪掉之後用同一份檔案再匯一次，新的一批會照現在的規則庫寫。
- **核准**是高影響操作。Dialog 三段：會發生什麼（新增幾條、修改幾條，整批一起生效）；影響（三個數：「N 條核准之後就會正式評估，不合格的會登記成發現」「N 條只觀察」「N 條不會評估任何設備：沒有檢查，或沒有在任何區域生效」；`stopsEnforcingCount` 不是 0 時用警示的樣子多一句：「N 條現在正式的控制項，核准之後不再登記發現；它們原本的發現會被解決，任務會跟著結束」，連到那幾筆；修改的各動了哪些部分的筆數；並寫明這不是試算，要知道會有幾台不合格，可以對單獨一筆試算）；必填的說明。確認的按鈕寫「核准並生效」。**退回**的說明也必填。
- **誰看得到哪個按鈕**（AUTHZ-04，只是方便）：沒有那個權限的人看不到。有權限但這一次不能做的，按鈕留著、停用、旁邊寫原因：自己送出的批次上的「核准這一批」「退回這一批」寫「不能決定自己送出的批次」。
- 核准之後，批次頁連到那一次評估；FEAT-0014 的評估清單上，那一筆寫著批次的名稱。
- 匯入頁讀到的檔案、匯出時組到一半的內容，都只在記憶體裡，不寫進瀏覽器的儲存。
- 控制項的名稱、說明照文字顯示，不當成 HTML 或 Markdown。

### 請別的規格多做的事

1. **FEAT-0011**：`control_change` 多三欄和那個兩欄的外鍵；六個操作多一種拒絕（`control-change.in-set`）；`listControlChanges` 多兩個條件，變更的畫面原本的三個分頁改成只列單獨的；`ControlChange` 和 `ControlChangeSummary` 多 `changeSetId`；「沒有改到東西」的比法照這一份的〈什麼算一樣〉。契約在這個 PR 一起改了。
2. **FEAT-0014**：「一次評估」多 `changeSetId`，評估的清單顯示批次的名稱；`submitControlChange` 自動開試算不變，批次的送出不開（那一份的〈試算〉在這個 PR 補了一句）。
3. **FEAT-0013**：規則裡空的 `where`、`within`、`having`、`lacking` 等於沒寫（`absent` 的規則帶空的 `where` 不算錯）。參考實作本來就是這樣，那一份的規格沒有寫出來。
4. **FEAT-0012**：整批貼上對應（`importFrameworkMappings`）要控制項先存在。公司第一次上線的順序是：貼上控制項、核准、再貼上對應。那一份不用改。

### 平台要先做的事

smc-backend 和 smc-frontend 平台層的工作，不是 `/implement` 的票：

1. **前端要能拿契約的 schema 驗一份 JSON。** `packages/api` 現在產生的是查詢的 hook 和 mock。匯入頁要在送出之前指出「第幾筆的哪一欄不合契約」，需要契約的 schema 本身（orval 的 zod 輸出，或另外輸出 JSON Schema 加一個驗證器）。這是 `packages/api` 的設定。擋住票 06。
2. **advisory lock 的編號要有地方登記**（FEAT-0015 提過）。這一份多一把。擋住票 03。
3. **一次回好幾個錯（FEAT-0011 的第 1 項）要能用在 409**，不只 422。擋住票 03。
4. 這一份用到的其他平台功能在別份規格：`If-Match` 和 POST 也認它（FEAT-0002、FEAT-0011）、稽核和讀取紀錄（FEAT-0003）、登入和角色（FEAT-0004）。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，用假的使用者，看回應和之後讀到的東西。
- **〈什麼算一樣〉是不碰資料庫的計算**，在模組裡寫單元測試：那張表的每一列，一樣的寫法和不一樣的寫法各幾個。HTTP 的測試只驗「後端真的用了它」。
- **內容的檢查不重寫**：它和單獨一份變更是同一段程式，FEAT-0011 和 FEAT-0013 的測試已經涵蓋每一種。這一份只驗每一種都會帶著 `/entries/N` 出現（AC-0017-06 是一個帶參數的測試）。
- **每個操作至少三個測試**（AUTHZ-50）：401、403，第三個是「別人的草稿讀不到、動不了」。
- **職責分離和流程另外測**（AUTHZ-51）：自己核准自己、已經決定的再決定、狀態不對的每一條路、對成員叫單獨的操作。
- **被拒絕的操作不留副作用**（AUTHZ-52）：每一種 403、409、412、422 之後，批次、成員、控制項都和之前一樣。
- **資料庫這一層**用測試的輔助類別（放在測試的 `io.smc.compliance` package）：單獨改一個成員的 `state` 被外鍵拒絕；改批次的 `state`，成員跟著；直接把 `decided_by` 寫成作者被 `CHECK` 拒絕。
- **兩個請求同時到**：兩批重疊的同時送出、同一批同時核准兩次，各測一次，重複五十次。
- **來回**是這一份最要緊的一個測試：讀出來的原樣送回去，每一筆都是沒有變（AC-0017-50）；送進空的規則庫、核准、再讀出來，和原本的一樣（AC-0017-51）。
- **時間**：只觀察的日期照 UTC 的日期算，測試用可以撥的時鐘（FEAT-0013 已經需要）。
- **前端**用契約產生的 msw mock。檔案的檢查、貼上的拆解（Tab、逗號、引號、有沒有標題列、空白列、中文的類型和嚴重度）在前端有單元測試。`errors` 的每一種 `code` 有中文訊息。
- **量一次，不當成門檻**：票 04 附 200 筆的一批核准那一個請求多久（經過 JPA，含稽核紀錄）；票 01 附 200 筆、每筆十組檢查的清單建立多久。

## Out of Scope

- **各區域的綁定和值**（CONTROL-Q30）。照舊走 FEAT-0011 的變更。整批替很多區域填值是另一種需要（一張「區域、控制項、參數、值」的表），元件頁沒有列；有了這一份的批次，它可以是批次的另一種來源。
- **整批的試算**（EVAL-Q25）。
- **用檔案讓控制項退役。** 檔案沒有提到的控制項不動；沒有「檔案裡沒有的就退役」。退役一條一條做。
- **改草稿裡的某一筆、從一批裡拿掉幾筆。** 刪掉重建。
- **一批裡每一筆各自決定**（CONTROL-Q28 的選項 2）。
- **YAML、試算表檔**（CONTROL-Q29）。
- **後端收檔案、後端給檔案。** 都由畫面轉。
- **用腳本呼叫 API 匯入。** SMC 現在只有人登入的 session，沒有給程式用的身分；有了之後這幾個操作不用改。
- **對到哪些條文跟著檔案走。** 那是 FEAT-0012 的整批貼上。
- **匯入框架的內容**（CONTROL-Q24）。
- **從畫面上勾選好幾條控制項、一次改同一個欄位。** 它可以用同一種批次，等有需要再做。
- **Portal。**

## Further Notes

- **定案時加進 `GLOSSARY.md` 的詞**：變更批次（change set）、成員（entry）、先只觀察（observe first）。
- **狀態和轉換**照 AUTHZ-22 要寫在 `domains/compliance/`：批次的四個狀態和變更的一樣，定案時在元件頁〈資料模型〉補一句「成員的狀態跟著批次」。
- **為什麼成員是真的變更，不是另一張表。** 這樣每一條控制項的歷程只有一種：哪一版是哪一份變更訂的、誰送的、誰核准的，不管它是單獨進來還是整批進來。FEAT-0011 的兩個唯一索引也因此同時管到兩種，不用另外寫「批次和單獨的變更有沒有撞到」。
- **核准的人看得完嗎。** 一批一個決定省掉的是兩百次按鈕，不是兩百次看。這一份給核准的人三樣東西排先後：每一筆改了哪些部分、每個部分各幾筆、現在和核准之後各是什麼；危險的那一種（原本正式、之後不是）另外數出來。它們都是照內容算的事實，沒有「這一筆看起來有風險」那種猜的。檢查的內容改得對不對，還是要打開那一筆看。
- **為什麼不存不合規則的草稿。** 另一種做法是清單一律建成草稿、每一筆帶著它的錯，錯修完才能送。那樣變更的表裡會有不合規則的內容，而 FEAT-0011 保證的是存得進去的草稿都合規則（FEAT-0014 的試算靠這一點）。
- **例子怎麼驗的**：檔案 A 轉成的請求用契約的 `NewControlChangeSet` 驗過；`listControlDefinitions` 會回的形狀（每個清單都在、`mode` 一定有）也用同一個 schema 驗過收得進來；四筆的檢查用 FEAT-0013 的參考實作驗過。驗的程式沒有進 repo。
- **資料庫那一層驗過什麼**：`docs/measurements/2026-11-23-postgres18/d14-setup.sql`、`d14-run.sh` 和 `results/d14-run.txt`。沒有經過 Spring 和 JPA。
- **這一份新提的六題**（CONTROL-Q28 到 Q32、EVAL-Q25）已經加進元件頁。
- **公司第一次用的順序**（照這一份和前幾份）：把現有的基準從試算表貼進來，一批核准；在 FEAT-0012 貼上對到哪些條文；在編輯畫面替每一條補檢查、對著真的設定試，先只觀察；看過結果再轉正式。
- **票的順序**：01 到 05 是後端，01、02、03、04 一張接一張，05 只要 FEAT-0011 的票 01；06、07 是前端，對著契約產生的 mock 可以和後端同時做。
