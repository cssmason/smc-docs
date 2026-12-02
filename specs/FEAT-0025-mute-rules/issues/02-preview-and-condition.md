# 02: 預覽，和一筆發現符不符合

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01；FEAT-0005 的票 02（`core.pub_finding`）；FEAT-0007 的票 06（`core.pub_asset`）。只動 smc-backend。

**What to build:** 「一筆發現符不符合一條規則」的計算；`previewMuteRule`。

## 不能動的

- 預覽不留任何資料。
- 嚴重度最高的那一級永遠不符合，不管條件怎麼寫。
- 嚴重度的算法是 FEAT-0016 的那一個，不另外定。

## Backend

- [ ] AC-0025-12 四條規則（單元測試加 HTTP）：規格〈例子〉的八筆發現，四條規則的預覽：規則一蓋住 L1、L2；規則二 L1、L2、L3；規則三 F1、F5、M1、L1、L2；規則四 F1、F5、F3、M1、L1、L2、L3。`matchCount` 是那個筆數，`findings` 是那幾筆、最嚴重的在前。
- [ ] AC-0025-13 太嚴重的：規則四的 `tooSevereCount` 是 1（F2 是重大）；其餘三條是 0。重大的 F2 不在任何一條的 `findings` 裡。
- [ ] AC-0025-14 各嚴重度幾筆：規則四的 `severityCounts` 是高 3、中 1、低 3，照高、中、低排；是 0 的那一級不列。
- [ ] AC-0025-15 區域含下層：規則的區域是辦公室時蓋得到台北和新竹的；是台北時蓋不到新竹的 L3。
- [ ] AC-0025-16 資產的類型：規則三（交換器）不蓋 fw-01 的 F3；一筆沒有對到資產的發現不符合任何有 `assetTypes` 的規則，沒有這個條件的規則蓋得到它。
- [ ] AC-0025-17 嚴重度三種來源：`scoring` 算過的用它的（來源給低、算出來是高：低以下的規則不蓋）；沒有算過的用來源給的；都沒有的當成低。
- [ ] AC-0025-18 有例外的：L1 有一張生效中的例外時，規則一的預覽照樣把它算在 `matchCount` 裡，`exceptedCount` 是 1，那一筆的 `isExcepted` 是 true。已經解決的發現不算。超過一萬筆時 `matchCount` 是 10000、`isMatchCountCapped` 是 true。
- [ ] AC-0025-19 誰能做、記什麼：`previewMuteRule` 沒登入 401、沒有 `exception:write` 403；內容不合規則回 422（和建規則同一批檢查）。預覽前後 `exception` 的表逐列一樣、沒有稽核紀錄；回的每一筆發現各有一筆讀取紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0025 smc-backend` 的輸出。
