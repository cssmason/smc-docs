# 03: 檢查寫在控制項裡、只觀察、試一條檢查

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01、02；FEAT-0011 的票 01、02、04（變更的起草、核准、版本）。只動 smc-backend。

**What to build:** 控制項的內容多了「怎麼檢查」：每一種平台一組行的規則，寫的是設備上必須有什麼、不能有什麼、每一行都要符合什麼，門檻可以用控制項的參數。它跟著 FEAT-0011 的變更一起起草、核准、有版本。這張票做出比對的那一段程式（樣式、條件、規則、證據），和存的時候擋下寫錯的檢查；再加「只觀察」這個模式的欄位，和讓訂規則的人拿一台設備試一條檢查的操作。真的評估和結果在票 04，用的是這張票的同一段程式。

## 不能動的

- 契約：只實作 `tryControlCheck`，和 FEAT-0011 那幾個操作多出來的欄位和條件（`checks`、`mode`、`observeUntil`、`checkPlatforms`、`isObservationOverdue`；`listControls` 的 `mode`、`isObservationOverdue`、`hasChecks`）；不改契約。
- 檢查是資料：不用正規表示式套使用者寫的樣式、不執行任何使用者給的內容（`security/threat-model.md` 的 T-15）。比對一行花的時間只和那一行的長度成正比。
- 比對是不碰資料庫的計算，放在模組裡，有單元測試；`tryControlCheck` 和票 04 的評估呼叫的是同一段。
- 值讀不成那種比較要的樣子時，條件不成立；不能當成成立，也不能跳過那一行。
- 檢查的規則和 FEAT-0011 內容的其他規則是同一次檢查：一次回全部的錯（`errors`），起草、修改、送出、核准四個時候都檢查。
- 不改 FEAT-0011 已經有的行為：沒有帶 `checks`、`mode` 的變更照樣收，`mode` 是 `enforce`、`checks` 是空的。

## Backend

- [ ] AC-0013-26 檢查跟著內容走：`createControlChange` 帶規格〈檢查怎麼寫〉那段 JSON 的 `checks`，回的變更裡有同樣的內容（每一條規則沒給的 `within`、`having`、`lacking`、`where` 回空的陣列）。核准之後 `getControl` 的 `definition.checks` 是它，`listControlVersions` 的那一版也是；再核准一次改了檢查的變更，上一版的檢查還在上一版裡。沒有帶 `checks` 的內容，`checks` 是空的，`ControlSummary.checkPlatforms` 是空的；帶了的，`checkPlatforms` 是用到的平台代碼。
- [ ] AC-0013-27 存的時候擋下：規格那張表的每一列各一個案例，回 422 `control-change.content-invalid`，`errors` 的 `pointer` 和 `code` 和表上的一樣；包含同一個樣式裡兩個值同名的 `control.check-capture-repeated`、條件用了樣式沒有的名字的 `control.check-capture-unknown`。一次送三個不同的錯，三個都在 `errors` 裡，和 FEAT-0011 自己的錯（例如參數的預設值不合）一起回。`createControlChange`、`replaceControlChange` 當下擋；`submitControlChange` 和 `approveControlChange` 再檢查一次。
- [ ] AC-0013-28 中間變了的也擋得住：草稿存好之後，它用到的平台代碼其實從來不存在的情況在起草時就擋（`control.check-platform-unknown`）；一份送出的變更拿掉一個參數、但檢查還在用它：`control.check-parameter-unknown`；參數的型別和運算要的不一樣、`whenTrue` 指到不是是非的參數：`control.check-parameter-type-mismatch`。同一個平台出現在兩組裡：`control.check-platform-repeated`。
- [ ] AC-0013-29 契約的上限由平台擋：一組超過二十條規則、超過十組、`within` 超過三個、`where` 超過五個、樣式超過 200 個字元，回 400。樣式沒超過 200 個字元但超過 24 個字：422，`control.check-pattern-invalid`。
- [ ] AC-0013-30 樣式：規格那張表的十二列，一列一個案例。另外：字和字中間多幾個空白、行前面的縮排都不影響；`<rest>` 可以一個字都沒有；`netmask` 和 `wildcard` 各吃兩個字，遮罩不連續的對不上；`cidr` 和 `netmask` 讀到的位址有主機位元時讀成它所在的網段；IPv6 的位址和網段也讀得了；`secret` 對得上兩種記號，`default-secret` 只對得上 `[masked-default]`；`int` 超過十位數對不上。
- [ ] AC-0013-31 條件：十一種運算各有成立和不成立的案例。值讀不成要的樣子時一律不成立：`word` 的值是名稱、拿去比 `within` 和 `outside`；`word` 的值不是數字、拿去比 `gte`、`lte`、`eq`、`ne`。`within` 要整個落在清單合起來的範圍裡：值是 `192.0.2.0/24`、清單是 `192.0.2.0/25` 時不成立，反過來成立；清單是 `192.0.2.0/25` 和 `192.0.2.128/25` 時，`192.0.2.0/24` 成立（清單合起來看；FEAT-0040 的草稿加的）。`outside` 只要有共同的位址就不成立：這兩個不管誰是值、誰是清單都不成立，換成 `192.0.2.128/25` 對 `192.0.2.0/25` 才成立。寫死的值和參數的值走同一條路。
- [ ] AC-0013-32 行的規則：規格〈檢查怎麼寫〉例子那張表的十八列，用那台假的設備，一列一個案例，結果和證據指到的行號和表上的一樣。包含那一列「樣式寫成 `<s:ip>`」：結果是合格，測試的名稱寫明這是文件上記載的寫法陷阱。另外：`within` 兩層；`having` 和 `lacking`；`line` 只選區塊直接底下的行；區塊的第一行可以被上一層的 `line` 選到；`each` 一行都沒選到算符合；`whenFalse`。
- [ ] AC-0013-33 證據和每一條規則看了什麼：三種證據各有案例（`missing` 沒有行；`wrong-value` 和 `unexpected` 有行號和文字）；在區塊裡的有那個區塊第一行的行號和文字，最上層的沒有。「要的是什麼」那一句裡，參數換成實際的值。一個地方超過五行只列五行、另外有總數；超過二十個地方只留二十個、另外有總數；一行超過 300 個字元會被截斷並標出來。每一條規則回：有沒有檢查、看了幾個區塊、選到幾行、符不符合；設備上沒有那種區塊時是 0 個區塊、算符合。
- [ ] AC-0013-34 花的時間有上限：一行 400,000 個字的設定、一份 50,000 行的設定，各用二十條規則評，都在 5 秒內做完。
- [ ] AC-0013-35 只觀察的欄位：內容沒給 `mode` 就是 `enforce`。`mode` 是 `observe` 而沒有 `observeUntil`：`control.observe-until-required`。`observeUntil` 是今天、是 91 天後、或 `mode` 是 `enforce` 卻給了日期：`control.observe-until-invalid`；明天和 90 天後可以（照 UTC 的日期）。一份 `observeUntil` 是明天的變更，隔兩天才核准：核准時被擋下。核准之後 `ControlSummary` 和 `getControl` 有 `mode` 和 `observeUntil`；過了那一天 `isObservationOverdue` 是真的（測試裡換時鐘）。`listControls` 的 `mode`、`isObservationOverdue`、`hasChecks` 各自有效，可以和原本的條件一起用。把只觀察改成正式、延長觀察的日期，都是一次修改，各產生新的版本。
- [ ] AC-0013-36 `tryControlCheck`：給那台假的設備的快照、規格那段 JSON 的第一組規則和兩個參數的值，回不合格、三條規則各看了什麼、一筆證據（第 33 行的區塊、第 35 行）；把 `maxIdleMinutes` 改成 10 再試，多一筆證據。試完之後沒有任何東西被存下來：沒有結果、沒有發現、沒有稽核紀錄。規則用到、但沒給值的參數：`error`、`parameter-missing`，`missingParameters` 列出名字。快照的平台沒有定義：`error`、`platform-unknown`；分不出區塊：`config-unreadable`。規則不合規則：422 `control-check-trial.content-invalid`，`pointer` 從 `/rules` 開始。快照不在資料範圍內、不存在、還沒對到資產：404 `config-snapshot.not-found`。留讀取紀錄：那一份快照的識別碼和區域。401；唯讀的人 403。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0013 smc-backend` 的輸出。
- 比對的程式裡沒有用到正規表示式去套樣式或設定的內容：怎麼確認的。
- AC-0013-34 實際跑了多久。
