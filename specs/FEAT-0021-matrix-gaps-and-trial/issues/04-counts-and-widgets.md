# 04: 筆數操作和小工具

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0020 的票 06；FEAT-0010 的票 03、06（小工具的版面、每天的快照）。只動 smc-backend。

**What to build:** `countMatrixViolations`、`countRuleComparisons`；兩種小工具（`matrix-violations`、`rules-undetermined`）；每天的快照由 `connectivity` 給這兩個數字。

## 不能動的

- 筆數操作收的條件和它的清單完全一樣，引用同一組共用的參數（`scripts/check.sh` 會比）。
- 數字是實際的筆數，不停在一萬。
- 每一筆只在一個分組裡，分組加起來等於總數。

## Backend

- [ ] AC-0021-30 違規的筆數：FEAT-0020〈例子〉比完，`countMatrixViolations` 不帶條件是 3；帶 `isSourceOutside=true` 是 2；每一種條件數出來的和 `listMatrixViolations` 帶同樣條件的 `totalSize` 一樣。
- [ ] AC-0021-31 違規的分組：`groupBy=zone` 回機房 1、對外服務區 1、台北 1（歸屬的區域自己的，不含下層）；`groupBy=basis` 和 `groupBy=state` 各自加起來等於總數；`groupLimit` 照慣例。
- [ ] AC-0021-32 規則的筆數：`countRuleComparisons` 帶 `outcome=undetermined` 是 2；`groupBy=outcome` 回合乎矩陣 4、違規 3、判斷不了 2、沒有政策管 1、不比 2；`groupBy=zone` 是設備的區域。和 `listRuleComparisons` 的 `totalSize` 一樣。
- [ ] AC-0021-33 超過一萬：一萬零一筆違規（假資料）時 `countMatrixViolations` 回 10,001，清單的 `totalSize` 是 10,000、`isTotalSizeCapped` 是 true。
- [ ] AC-0021-34 資料範圍：範圍只有機房的人，違規的筆數是 1；他看不到 `fw-edge-01` 所在的區域，規則的筆數是 0。`hasAny` 照 FEAT-0010 的規則。
- [ ] AC-0021-35 兩種小工具：`matrix-violations` 的數字等於 `countMatrixViolations` 不帶條件；`rules-undetermined` 等於 `countRuleComparisons` 帶 `outcome=undetermined`；都可以依 `zone` 分、都跟頂部列的環境範圍。可以加進自己的版面和角色的預設（FEAT-0010 的操作）。
- [ ] AC-0021-36 只觀察的時候也數：矩陣是只觀察、沒有任何發現的時候，`matrix-violations` 的數字是違規的筆數，不是 0。
- [ ] AC-0021-37 每天的快照：`connectivity` 交兩個數字，每個區域一列：違規照歸屬的區域、判斷不了的規則照設備的區域；和當下 `groupBy=zone` 的數字一樣。沒有的區域不交 0 的列。
- [ ] AC-0021-38 權限：兩個筆數操作沒登入 401、沒有 `connectivity:read` 403；數字不留讀取紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0021 smc-backend` 的輸出。
