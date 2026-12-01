# 04: 一批裡沒出現的問題，和怎麼算修好了

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03。只動 smc-backend。

**What to build:** 一批寫完之後的那一步：這一批出現的每一台主機，這個來源原本在它上面還在回報、這一批沒有出現的結果怎麼算；發現什麼時候解決、解決的原因；預覽的 `goneCount`、`resolvedFindingCount` 和保護門檻。

## 不能動的

- 一批就是它裡面出現的每一台主機的完整清單；沒出現的主機一筆都不動。
- 登入掃到的問題，這次不是登入掃的就不能算沒看到。
- 有任何一列被拒絕的那一台，這一次不算完整。
- 只要有一個來源還在回報，發現就還在。
- 這一步在批次的最後；做到一半重啟，重做的結果一樣。

## Backend

- [ ] AC-0027-38 來源對一筆結果的說法（單元測試）：規格〈一批裡沒出現的問題〉那張表的四列各一個；「登入掃到的」看的是最後一次回報它的那一次掃描。加上三種不該動的：主機這一批沒出現、主機有一列被拒絕、結果這一批有出現。再加一種：出現的那一列少了一個公開編號，少掉的那個不再回報（`not-seen`），不看掃法。
- [ ] AC-0027-39 沒看到就解決：甲的第二批（只有 web-01，登入掃的，C-100 只剩 CVE-2099-0002，沒有 C-400）放行之後，F1 是 `resolved`，`resolution` 是 `not-seen`，有 `resolvedAt`；`core` 發 `finding-resolved`。F2 還在。
- [ ] AC-0027-40 另一個來源還在報就還在：同一批之後 F3 還是 `open`，`sourceCount` 是 1；`sources` 裡甲那一筆 `isReporting` 是 false、`goneReason` 是 `not-seen`，乙那一筆是 true；`reported_severity` 是乙給的高。
- [ ] AC-0027-41 沒出現的主機不動：同一批之後 F5、F6（dc-01）沒有任何欄位變了；dc-02 的 `last_scanned_at` 還是 12 月 1 日。
- [ ] AC-0027-42 掃法不一樣不算沒看到：甲的第三批（web-01 這次不是登入掃的，只有 C-200）放行之後，F2 還是 `open`，甲那一筆 `isReporting` 是 true、`isScanKindMismatch` 是 true；F4 的 `isAuthenticated` 變成 false（這次是從外面掃到的）。接著分兩種各測一次：下一批 web-01 是登入掃的、仍然沒有 CVE-2099-0002：F2 解決（`not-seen`）；下一批是登入掃的、又有它：F2 還在，`isScanKindMismatch` 回到 false。
- [ ] AC-0027-43 從外面掃到的，登入掃沒看到也算：F7（乙從外面掃到的）在乙的下一批沒有出現：解決（`not-seen`）。一筆從外面掃到的結果，同一個來源下一批是登入掃的、沒有它：不再回報。
- [ ] AC-0027-44 掃描器說修好了：乙的第二批裡 X-4 的狀態是 `fixed`：乙對 F3 不再回報，原因 `fixed-by-scanner`；甲早就沒報了，所以 F3 解決，`resolution` 是 `fixed-by-scanner`。一筆登入掃到的結果，這一批不是登入掃的、但那一列說 `fixed`：照樣不再回報。從來沒見過的結果第一次出現就是 `fixed`：不存成來源紀錄、不登記，預覽算在 `nonFindingCount`。
- [ ] AC-0027-45 例子走到底：五批照順序放行之後，還在的是 F2、F4、F5、F6，其餘的狀態和原因和規格的表一樣。
- [ ] AC-0027-46 解決之後又出現：F1 解決之後，甲下一批又報 CVE-2099-0001 在 web-01 的 `libexample`：還是 F1（識別碼不變），`state` 是 `open`、`openedAt` 是這一次、`firstSeenAt` 不變、沒有 `resolution`；`core` 發 `finding-reopened`。
- [ ] AC-0027-47 主機不完整就不算：web-01 的檔案裡有一列被拒絕（嚴重度寫了不認得的字；檔案夠大，被拒絕的在門檻內），其餘的列裡沒有 C-400：這一批不把 C-400 那一筆算成沒看到；批次的結果是 `partial`。被拒絕的那一列沒有 `hostKey`：這一批的每一台主機都不算完整。
- [ ] AC-0027-48 只有資訊性結果的主機：web-01 這一批只有一列資訊性的、是登入掃的：它算掃過了，這個來源在它上面的結果全部不再回報。
- [ ] AC-0027-49 主機對到別台之後：票 02 的 `h-9` 從資產 A 改對到資產 B：A 上面只有這個來源報的那幾筆發現解決，`resolution` 是 `host-rematched`；另一個來源還在報的那一筆還在，`sources` 裡這個來源那一筆的 `goneReason` 是 `host-rematched`。同樣的結果在 B 上面是新的發現。
- [ ] AC-0027-50 預覽和門檻：甲的第二批的預覽：`changedCount` 1（C-100 少了一個編號）、`unchangedCount` 1（C-200）、`goneCount` 1（C-400）、`resolvedFindingCount` 1（F1）、`openedFindingCount` 0；擋下的原因有 `preview`、`too-many-gone`（web-01 上這個來源原本回報三筆，一筆不再回報，超過兩成）和 `too-few`（兩列，上一批七列）。乙的第二批：`goneCount` 2（說修好了的那一列也算）、`resolvedFindingCount` 2。門檻的分母是這一批出現的主機上的結果（web-01 的三筆），不是整個來源的五筆：照整個來源算剛好兩成，不會多這個原因。放行之後照預覽做；取消就什麼都不變。
- [ ] AC-0027-51 完整清單沒有作用：上傳時說「這是完整清單」（`isFullList`），檔案裡沒有 dc-01：F5、F6、dc-01 的 `last_scanned_at` 和它的每一筆來源紀錄都沒變；預覽的 `goneCount` 不算它們。對不到資產的那一台沒出現：它還在 `listUnmatchedScanHosts` 裡。
- [ ] AC-0027-52 要附的數字（不當門檻）：一批 10 萬列（兩萬台主機、平均一台五列），從放行到做完多久，其中存來源紀錄、對資產、登記、標成不再回報和解決各多久；同一批原樣再傳一次（什麼都沒變）多久。發現的總量 300 萬筆時再量一次。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0027 smc-backend` 的輸出。
- AC-0027-52 的數字和量的方法。
