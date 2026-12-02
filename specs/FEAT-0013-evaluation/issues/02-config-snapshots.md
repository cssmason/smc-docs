# 02: 設定快照：進來、存下來、對到資產

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 01；FEAT-0006 的票 01、03、04（資料來源、上傳和預覽、放行）；FEAT-0007 的票 03、06（未分區、找資產的兩個函數和資產的事件）；FEAT-0002 的票 01（row policy）。只動 smc-backend。

**What to build:** 網路設備的設定用上傳檔案的方式進到 SMC：一列一台設備，整份設定在一個格子裡。每一份在放進任何一張表之前就遮過；存成那台設備的快照，對到資產清冊裡的那一台，區域就是那台資產的區域。對不到的放在未分區，列給管理者。有讀取權限的人看得到每一台用的是哪一份設定、什麼時候取的、讀不讀得懂；整份（遮過的）文字只有管理者讀得到，而且每一次都留紀錄。這張票還不評估：那是票 04。

## 不能動的

- 契約：只實作 `listConfigSnapshots`、`getConfigSnapshotText`、`listUnmatchedConfigSnapshots`；不改契約。
- 沒遮過的文字只存在處理那個請求的記憶體裡。不進暫存、來源紀錄、被拒絕的資料、log、稽核紀錄、例外的訊息；`raw_hash` 算的是遮過的內容。
- 遮蔽和分區塊用票 01 的那一份。
- 整份文字只存在來源紀錄的 `raw` 裡，不另外開欄位再存一次。`raw` 只有連接器認得的那七欄：檔案裡多出來的欄位不留。
- `compliance.config_source_record` 受區域管轄：標準的 row policy，照 FEAT-0002 的寫法；對不到資產的列放在未分區，不是空的。背景的工作用系統身分，交易裡明確帶著全部區域（AUTHZ-17）。
- 不替對不到的設備建資產。
- harness 檔案不改。AC-0013-24 驗的是平台的行為，不過的時候停下來說明，不在這張票裡改 `libs/`。

## Backend

- [ ] AC-0013-10 連接器：`listConnectors` 有 `network-config`，列出七個可以對應的欄位，其中 `deviceName`、`platform`、`collectedAt`、`config` 是必要的。用它登錄一個上傳的來源；少對應一個必要的欄位回 `data-source.mapping-invalid`（FEAT-0006）。沒有對應 `recordKey` 時，來源紀錄的鍵是 `deviceName`。
- [ ] AC-0013-11 不留痕跡：上傳一個檔案，三台設備的設定裡各有一個獨一無二的假密碼：一個在認得的字後面、一個長得像雜湊、一個在金鑰的區塊裡；第四列的 `collectedAt` 不是時間，它的設定裡也有一個；檔案另外有一欄沒有對應到任何欄位，每一列在那一欄也各有一個。預覽、放行、寫入之後，這些字在 `core` 和 `compliance` 的每一張表、這張票和 FEAT-0006 每一個操作的回應（包含 `getIngestRunPreview` 和 `listIngestRejects`）、稽核紀錄、讀取紀錄和測試期間的 log 裡都找不到。
- [ ] AC-0013-12 被拒絕的資料：必要的欄位是空的（`missing-field`）；`collectedAt` 不是時間、或比現在晚超過一天，`managementAddress` 不是位址（`invalid-format`）；設定超過 100,000 行、或超過 5 MB（`over-limit`）。`detail` 寫的是哪個欄位、哪裡不對，沒有引用設定的內容。來源說的平台沒有人定義過的那一列**不**被拒絕。
- [ ] AC-0013-13 預覽：上傳之後批次是 `held`。`getIngestRunPreview` 的每一筆有名稱、來源說的平台、對到的平台代碼（對不到就沒有）、取得的時間、幾行、對到的資產（對不到就沒有），沒有設定的文字。同一批設定只把密碼換掉再傳一次：預覽說三台都「沒變」。
- [ ] AC-0013-14 寫進來源紀錄：放行之後，一個來源的一台設備一列。同一個鍵再來一次而且內容變了：還是那一列，`collectedAt` 和 `lineCount` 是新的，`receivedAt` 是新內容第一次到的時間；內容沒變的那一台 `receivedAt` 不動。上傳時說是完整清單、這次沒出現的那一台有 `sourceGoneAt`，仍然列得出來。
- [ ] AC-0013-15 對到資產：有序號就用序號找；沒有或找不到，用名稱找（先當完整的網域名稱、再當主機名稱）；再找不到，用管理位址找（來源的位址空間）。三種各有一個案例。對到的那一列，區域是那台資產的區域。三步都沒有結果的對不到；某一步有兩台符合、後面的步驟也沒有結果的也對不到。對不到的區域是未分區。找到的那一台已經併入別台時，用它併進去的那一台。
- [ ] AC-0013-16 重對：一份對不到的設定，它的資產之後才由另一個來源匯入。`smc.core.asset-created` 之後的那一次重對（測試裡直接觸發，不等十分鐘）把它對上：它出現在 `listConfigSnapshots`，不在 `listUnmatchedConfigSnapshots` 了。十分鐘內再來一百個同樣的事件，只多排一次重對。同一個來源再送一次同一份設定時，對不到的也會重對。
- [ ] AC-0013-17 目前的那一份：兩個來源各送同一台資產的設定，`listConfigSnapshots` 只列取得的時間比較晚的那一份。比較晚的那一份的來源在下一次完整清單裡不再回報它之後，換成另一份。兩份取得的時間一樣時，是比較晚收到的那一份。資料庫不讓一台資產有兩列「目前的」。
- [ ] AC-0013-18 `listConfigSnapshots`：照取得的時間由晚到早，可以分頁。只列呼叫者資料範圍內的設備，範圍是空的人拿到空的清單。`assetId`、`platform`、`readStatus`、`dataSourceId`、`zoneId`、`withinZoneId`、`zoneEnvironment`、`zoneCloudProvider` 各自有效，可以一起用。每一筆有三種結果的個數（這張票還沒有評估，都是 0）和 `sourceGoneAt`。留讀取紀錄：這一頁每一筆的識別碼和區域。
- [ ] AC-0013-19 讀不讀得懂：來源說的平台當成代碼對得到、或在某個平台的 `sourceNames` 裡（不分大小寫），而且分得出區塊：`readable`，`platform` 是那個平台的代碼。大括號對不起來：`unreadable`。對不到平台：`platform-unknown`，沒有 `platform`，`sourcePlatform` 是來源說的；這種設定只做遮蔽的前四步。
- [ ] AC-0013-20 `getConfigSnapshotText`：回遮過的文字，行數、縮排、註解和空行都和上傳的一樣。`fromLine` 和 `lineLimit` 取一段；有 `nextLine` 時照它接下去，一段一段接起來就是整份；最後一段沒有 `nextLine`。`lineLimit` 超過 2,000、`fromLine` 小於 1 回 400；`fromLine` 超過行數回空的一段。不在資料範圍內的、不是那台資產目前的那一份、還沒對到資產的，都回 404 `config-snapshot.not-found`。每取一段留一筆讀取紀錄，有識別碼和區域。
- [ ] AC-0013-21 `listUnmatchedConfigSnapshots`：列出對不到的，由晚收到的到早收到的，可以分頁、可以用 `dataSourceId` 篩；每一筆有名稱、序號、管理位址、來源說的平台、取得和收到的時間，區域是未分區。範圍裡沒有未分區的人拿到空的清單，不是 403。留讀取紀錄。
- [ ] AC-0013-22 平台改了之後：替一個平台加一個開頭，這個平台已經存的設定在背景重遮（測試裡跑到沒有東西在等）：`getConfigSnapshotText` 的那一行變成記號，行數沒變；別的平台的設定一個字都沒動。新定義一個平台，`sourceNames` 是原本沒有人認得的名稱：那幾份 `platform-unknown` 的設定變成 `readable`（或 `unreadable`），第一行有 `certificate` 的區塊這時才被遮掉。替既有的平台加一個 `sourceNames` 也一樣。
- [ ] AC-0013-23 權限：三個操作各有 401 和 403。有 `compliance:read`、沒有 `compliance:admin` 的人（資安人員、唯讀）看得到 `listConfigSnapshots`，`getConfigSnapshotText` 和 `listUnmatchedConfigSnapshots` 是 403。規則核准人在自己的資料範圍內讀得到整份設定，範圍外的是 404。這張票沒有新的稽核紀錄種類：上傳和放行照 FEAT-0006 記。
- [ ] AC-0013-24 上傳的暫存檔：從真的伺服器上傳一個檔案（成功的一次、整個檔案被拒絕的一次），請求結束之後，伺服器的暫存目錄裡沒有留下它。**這一條過不了時停下來說明**：那是平台的程式（規格〈平台要先做的事〉第 2 項）。
- [ ] AC-0013-25 資料庫擋得住：`compliance.config_source_record` 在資料庫層的測試。交易沒有設範圍：讀到 0 筆。範圍裡沒有那個區域：那個區域的列讀不到，也寫不進去、改不過去。帶著全部區域的背景工作寫得進去。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0013 smc-backend` 的輸出。
- AC-0013-11 的測試找了哪些表、哪些回應、哪些 log。
- 上傳的檔案在伺服器上經過哪些地方（記憶體、暫存檔），各在什麼時候清掉。
- 一次量測，只附數字：一個 10 MB 的檔案（大約五十台設備的設定）從上傳到可以預覽多久，放行到寫完多久。
