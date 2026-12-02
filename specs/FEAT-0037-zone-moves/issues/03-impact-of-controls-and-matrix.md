# 03: 影響裡 `compliance` 和 `connectivity` 的那幾行

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02；FEAT-0011 的票 05、06（只能更嚴格、一個區域的黃金規則）；FEAT-0013 的票 02（設備的設定）；FEAT-0018 的票 02（一對區域算數的是什麼）；FEAT-0019 的票 02（設備的規則）。只動 smc-backend。

**What to build:** `compliance` 和 `connectivity` 各實作一個 `ZoneMoveImpactSource`：規格〈影響：誰算什麼〉那張表裡它們的十行，規則那一類的各帶指紋。

## 不能動的

- 用模組原本的那一段計算：`compliance` 是算黃金規則的那一段，給搬之前和搬之後的兩條線各算一次再比；`connectivity` 是 `lookupZoneMatrix` 的那一段和「不能比上面寬」的那一段。不另外寫一份。
- 只讀，不寫任何一列；用系統身分、範圍明確給全部區域。
- 只回筆數和指紋：控制項的編號、參數的值、格子的內容不離開模組。
- 筆數是 0 的行也回。

## Backend

- [ ] AC-0037-28 `compliance` 的六行，規格〈例子〉：`controls-coming-into-force` 1、`controls-going-out-of-force` 2、`parameter-values-changing` 3、`parameters-becoming-missing` 1、`zone-rules-overshadowed` 1、`devices-to-evaluate` 2。
- [ ] AC-0037-29 生效和不再生效看的是「那裡至少一個區域」：GR-SNMP-005 算在不再生效（新竹），實驗室照舊生效。綁在新竹自己的控制項兩行都不算；全部區域生效的不算；退役的不算。
- [ ] AC-0037-30 參數：`site` 的值換了算；`min` 合出來的值變了算；搬之前搬之後一樣的不算；不再生效的控制項的參數不算在「值會變」裡；從有值到缺同時算在 `parameter-values-changing` 和 `parameters-becoming-missing`。
- [ ] AC-0037-31 `zone-rules-overshadowed`：新竹對 GR-PWD-004 訂的那一筆。搬之前就已經不照原樣算數的不算。反方向（把新竹從機房搬回辦公室）這一行是 0。
- [ ] AC-0037-32 和真的對得起來：把例子的搬移確認之後，`listZoneGoldenRules`（新竹、新竹實驗室）和搬之前比：多的少的控制項就是那兩行說的，值不一樣的參數就是那一行說的，`isOwnValueEffective` 變成 false 的就是那一行說的，`isMissing` 變成 true 的就是那一行說的。
- [ ] AC-0037-33 `devices-to-evaluate`：那裡有設定的設備；沒有設定的資產不算；一萬零五台時是 10000 和 `isCountCapped` true（用假的資料來源或直接插入）。
- [ ] AC-0037-34 `connectivity` 的四行，〈例子〉：`matrix-cells-coming-to-govern` 3、`matrix-cells-ceasing-to-govern` 2、`matrix-cells-overshadowed` 1、`devices-to-compare` 3。「辦公室 → 機房」兩行都算；「外面 → 內網」不算；舊版本的格子、還在等核准的變更裡的格子不算。
- [ ] AC-0037-35 和真的對得起來：確認之後 `listZoneMatrixCells` 裡「新竹 → 對外服務區」的 `isEffective` 是 false，搬之前是 true；`lookupZoneMatrix`（新竹 → 對外服務區）搬之前是限制 tcp/443、搬之後是封鎖。
- [ ] AC-0037-36 指紋：機房多綁一條控制項，`controls-coming-into-force` 的指紋變了；辦公室的 `minLength` 從 12 改成 13，`parameter-values-changing` 的筆數一樣、指紋變了；那裡多一台有設定的設備，沒有任何指紋變。矩陣多一格「機房 → 外面」，`matrix-cells-coming-to-govern` 的指紋變了；多一台有規則的設備不變。
- [ ] AC-0037-37 兩個實作呼叫之後，各自的 schema 沒有任何一列被新增或修改；呼叫的人的資料範圍是空的時數字一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0037 smc-backend` 的輸出。
- 要附的數字，不當門檻：1,000 個區域、300 條控制項、12,000 筆區域規則、3,000 格的資料上，搬一個區域、十一個、一百一十一個，兩個實作各多久。這一段沒有量過（是 Java 裡的計算）。
