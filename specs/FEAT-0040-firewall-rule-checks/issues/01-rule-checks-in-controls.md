# 01: 設備規則的檢查是控制項內容的一部分

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0011 的票 01、02、04（控制項、變更、內容的檢查）；FEAT-0013 的票 03（行的檢查和它的代碼）。AC-0040-12 另外要 FEAT-0017 的票 01、02（一批變更、比哪幾個部分）：那兩張還沒做完時，這一條跟著它們做。只動 smc-backend。

**What to build:** 類型是 `fw` 的控制項可以帶 `ruleChecks`：對設備規則的欄位寫的檢查。它跟著變更起草、送出、核准，每一版都留著；寫錯的地方在送出之前就一個一個指出來；規則庫的清單看得出哪些控制項有這種檢查。規格〈檢查怎麼寫〉〈內容的檢查〉。

## 不能動的

- 契約：只實作 FEAT-0011 那幾個操作多出來的欄位和條件（`ruleChecks`、`hasRuleChecks`、`hasChecks`）；不改契約。
- 內容的檢查和 FEAT-0011、FEAT-0013 的是同一段程式：起草、修改、送出、核准時各檢查一次，一次把找得到的都列出來。
- 檢查是資料：不執行任何東西，沒有正規表示式（`security/threat-model.md` 的 T-15）。
- 服務的寫法用 FEAT-0018 認服務的那一段，網段用 `core` 的 `Cidr`：不另外寫解析。
- 這張票不比對規則（票 02）、不評估（票 03）。

## Backend

- [ ] AC-0040-01 跟著內容走：`createControlChange` 帶規格〈例子〉`GR-FW-104` 的內容，回的變更裡有同樣的 `ruleChecks`；沒給的 `appliesTo` 回 `enabled`，沒給的 `select`、`where` 回空的陣列。核准之後 `getControl` 的 `definition.ruleChecks` 是它、`definition.checks` 是空的陣列，`listControlVersions` 每一版有自己的那一份。把回應的 `definition` 原樣送回去當下一份變更：收得下，送出時是 `control-change.no-change`。
- [ ] AC-0040-02 例子的八條都收得下：規格〈例子〉的八條控制項各建一份變更、送出、核准，沒有一份是 422。
- [ ] AC-0040-03 類型和兩種並存：`ruleType` 是 `cfg` 或 `acl` 的內容帶了 `ruleChecks`：`control.rule-checks-rule-type`，`pointer` 是 `/definition/ruleChecks`。`checks` 和 `ruleChecks` 都不是空的：`control.check-kinds-mixed`。其中一個是空的陣列不算錯。把一條有行的檢查的 `fw` 控制項改成只有 `ruleChecks`，是一份收得下的修改。
- [ ] AC-0040-04 `where` 和開關：`absent` 帶了條件是 `control.check-where-not-allowed`（空的陣列不算）；`each` 沒有條件是 `control.check-where-required`；`present` 沒有條件不算錯。`whenTrue` 和 `whenFalse` 同時給是 `control.check-switch-invalid`。`pointer` 各指到那一條檢查的 `where` 或那一條檢查。
- [ ] AC-0040-05 欄位和運算：規格〈檢查怎麼寫〉那張表的二十個欄位，每一個用它可以用的每一種運算都收得下；各用一種不能用的（例如 `action` 用 `eq`、`isLogged` 用 `in`、`services` 用 `within`、`comment` 用 `only`、`daysSinceLastHit` 用 `eq`）是 `control.check-operator-mismatch`，`pointer` 指到那個條件的 `operator`。
- [ ] AC-0040-06 寫死的值：參數和值都給、都沒給；`action` 給的是參數；`action` 的字是 `permit`；是或否的欄位給整數；位址給字的清單；清單是空的；網段有主機的位元；服務寫 `ssh`、`any`、`tcp/0`、`tcp/70000`、`tcp/443-80`、`ip/256`。每一種都是 `control.check-operand-invalid`，`pointer` 指到那個條件或它的 `value`。`tcp/443`、`tcp/8000-8100`、`tcp`、`udp`、`icmp`、`ip/50` 收得下。
- [ ] AC-0040-07 參數：條件、`whenTrue`、`whenFalse` 指到內容裡沒有的參數是 `control.check-parameter-unknown`。型別不對是 `control.check-parameter-type-mismatch`：位址指到字的清單、`services` 指到網段的清單、`hitCount` 指到是非、`isLogged` 指到整數、`whenTrue` 指到整數。同一份變更拿掉一個檢查還在用的參數：`control.check-parameter-unknown`。
- [ ] AC-0040-08 拿去比服務的參數：被 `services` 的條件用到的參數，預設值裡有 `ssh`：`control.parameter-default-invalid`，`pointer` 是 `/definition/parameters/P/defaultValue`。同一份變更帶的區域規則替它訂 `ssh`：`zone-rule.value-invalid`，`pointer` 是 `/zoneRules/Z/values/M/value`。沒有被 `services` 用到的字的清單（拿去比註解的）訂 `ssh` 不算錯。這份變更沒有帶到的區域原本就訂著 `ssh`、這一版才把參數拿去比服務：收得下。
- [ ] AC-0040-09 一次列出全部：一份變更同時有上面五種不同的錯，回一個 422 `control-change.content-invalid`，`errors` 五筆都在，每一筆的 `pointer` 和 `code` 是各自的；什麼都沒有存。
- [ ] AC-0040-10 契約的上限由平台擋：二十一條檢查、`select` 六個條件、欄位寫 `priority`、運算寫 `ne`、`appliesTo` 寫 `both`、一條檢查多帶一個契約沒有的欄位：都是 400，不是 422。
- [ ] AC-0040-11 規則庫的清單：只有 `ruleChecks` 的控制項，`ControlSummary` 的 `hasRuleChecks` 是 true、`checkPlatforms` 是空的。`listControls?hasChecks=true` 列得到它和有行的檢查的控制項；`hasChecks=false` 只列兩種都沒有的。核准一版把 `ruleChecks` 拿掉之後，`hasRuleChecks` 是 false（`compliance.control.has_rule_checks` 在核准的那個交易跟著改，用測試的輔助類別查表）。
- [ ] AC-0040-12 FEAT-0017 認得這種檢查：匯入的清單裡一條現有的控制項只改了 `ruleChecks` 裡的一個值，它的成員 `changedParts` 是 `checks`。`select` 寫空的陣列和沒寫、`appliesTo` 寫 `enabled` 和沒寫，都算一樣：那一筆不成為成員。內容只有 `ruleChecks` 的成員 `hasChecks` 是 true；它在某個區域生效時 `evaluationOnApproval` 不是 `none`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0040 smc-backend` 的輸出。
