# specs

每個功能一個資料夾：`FEAT-xxxx-<slug>/spec.md` 和實作票 `issues/NN-<slug>.md`。

`FEAT-0000`（暖身）和 `FEAT-0001`（後端的並排實驗）已經用過，只留在各自的分支，不會合併。第一個正式功能從 `FEAT-0002` 開始。

功能清單的編號（`AST-04` 這種，在 `product/features.md`）和這裡的 `FEAT` 編號是兩回事：前者是要做的功能，後者是一份規格。一份規格實現哪些功能，寫在它的元件頁（`domains/<模組>/`）。

`ORDER.md` 是每一張票的先後：第幾輪可以做、等誰，最長的一串有幾張，哪幾張最多票在等，哪幾項平台的前置工作要在第幾輪之前做好，每一張票算在哪一個里程碑，里程碑的每一條出場條件由哪幾條驗收條件驗。它由 `scripts/check-tickets.mjs` 從每一張票的 `Blocked by:` 和驗收條件上「（MVP-1 的出場條件 ①）」這種記號算出來，不手改；票改了之後執行 `node scripts/check-tickets.mjs --write`。

每一份規格〈規則和錯誤碼〉的表定它的錯誤碼：操作直接回的那一列有狀態碼，`errors` 裡的那一列有 `pointer`。全部的錯誤碼列在 `contracts/CODES.md`，由 `scripts/check-codes.mjs` 從契約、規格的表和票算出來；寫法和會被擋下的情況在 `docs/agents/issue-tracker.md`。
