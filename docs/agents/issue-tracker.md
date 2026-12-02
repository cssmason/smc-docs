# Issue tracker：smc-docs 的 Markdown

spec 和票都在 `specs/FEAT-xxxx-<slug>/`：

- spec：`spec.md`。
- 票：`issues/NN-<slug>.md`，一張票一個檔，從 `01` 開始依阻擋順序編號，開頭有 `Status:` 和 `Blocked by:`。
- 新的 FEAT 編號取現有最大的加一；`0000` 和 `0001` 用過了，見 `specs/README.md`。

## Publish

- 在目前的分支建立上述檔案。核准就是 PR 合併進 main，不另外標狀態。
- spec 用到的契約、術語、ADR 和 `security/` 的變更，在 Publish spec 時就寫進對應的檔案，不拆成票。票只寫 code repo 要做的事，smc-docs 本身不開票。
- 這個功能有元件頁時（`domains/<模組>/<元件>.md`），spec 從它寫：User Stories 標出實現元件頁的哪幾件事（例如 `ZONE-C04`），元件頁的狀態改成「已轉規格」並填上 FEAT 編號。
- spec 的 Implementation Decisions 要寫到：契約變更、每個操作的權限、資料範圍（zone）和稽核事件；還有使用者身分和權限從哪裡來、資料存在哪裡、使用者在哪個畫面用什麼操作觸發這個功能、畫面需要哪些讀取 API。沒有畫面時要明寫，並在 grill 或 to-spec 時先問使用者。還沒有對應的基礎設施時，寫成 `SPEC-GAP` 並指出之後的方案。
- 每張票寫清楚三件事：要達成什麼、哪些不能動（範圍外的部分、不可改的介面）、怎樣算完成。完成條件就是 acceptance criteria，每條以 AC 編號開頭（規則見 AGENTS.md〈追溯〉），並註明要附的證據，例如測試或截圖。不寫實作步驟。
- 一張票同時涉及兩個 code repo 時，分成 Backend、Frontend 兩段。
- **`Blocked by:` 寫的票會被檢查**（`scripts/check-tickets.mjs`，`scripts/check.sh` 會跑）：寫到的規格、票和平台的前置工作要存在，票不能互相等成一圈，只動後端的票不能等只動前端的票（後端要的東西是後端的哪一張做的，就寫那一張）。寫法：
  - 同一份規格的票寫編號：`01、02`、`票 03`、`這一份的票 01 到 04`。別份的寫 `FEAT-0002 的票 01 和票 04`；整份都要時只寫 `FEAT-0007`，要的是畫面時寫 `FEAT-0010 的畫面`。寫得出是哪一張就寫到票，只寫到規格會被算成等它的每一張。
  - 一句（到 `；` 或 `。` 為止）只擋一部分時，用「另外等」「那一條等」「只擋 AC-xxxx-NN」這幾種說法；不用等的寫「可以同時做」「不用等」「好了之後再對真的」。等的是別張票的契約（`票 03 的契約`）不算等：契約在規格核定時就有了。
  - 平台的前置工作（規格〈平台要先做的事〉編了號的那幾項）寫編號：自己這一份的寫 `平台的前置工作第 1、2 項`，別份的寫 `FEAT-0011〈平台要先做的事〉第 1 項`，後面用括號說是哪一件。寫到的那一項要存在。它不是票、沒有輪次，`specs/ORDER.md` 另外列出每一項有哪幾張票在等。
  - 讀成什麼可以看：`node scripts/check-tickets.mjs --explain FEAT-0002/03`。
- **票改了之後重寫 `specs/ORDER.md`**：`node scripts/check-tickets.mjs --write`。那一頁列出每一張票在第幾輪可以做、等誰，還有最長的一串（全部做完至少要幾輪）、最多票在等的那幾張、票上寫到的平台前置工作各有誰在等，是算出來的，不手改。

## Fetch

讀對應的檔案。使用者通常會給 `FEAT-xxxx` 或 `FEAT-xxxx/NN`。
