# 04: 影響裡 `exception` 和 `workflow` 的那幾行

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 02；FEAT-0022 的票 01、03、05（政策、`connectivity.pub_violation` 和「符不符合」的計算、生效和涵蓋）；FEAT-0025 的票 03（套用和配對）；FEAT-0009 的票 01、03（指派規則、期限）。只動 smc-backend。

**What to build:** `exception` 和 `workflow` 各實作一個 `ZoneMoveImpactSource`：規格〈影響：誰算什麼〉那張表裡它們的十二行，規則那一類的各帶指紋；數量那一類的數到一萬就停。

## 不能動的

- 「一筆發現符不符合一張例外、一條規則」用 FEAT-0022、FEAT-0025 原本的那一段，不另外寫。
- 數量的筆數最多數到 10,001 筆就停，不數到底（量到：數到底最慢 9 秒）。
- 只讀；用系統身分、範圍明確給全部區域。
- 只回筆數和指紋。

## Backend

- [ ] AC-0037-38 `exception` 的九行，規格〈例子〉：每一行都是 1。
- [ ] AC-0037-39 哪些例外算：範圍是指名的發現、指名的資產、整條控制項的不算；訂在內網的不算；訂在新竹或新竹實驗室的不算；還沒生效的、已經結束的不算。
- [ ] AC-0037-40 一對區域的例外：一端是辦公室、蓋著一筆位置在新竹的違規，`exceptions-ceasing-to-cover` 和 `findings-losing-exception` 各多 1；一端是機房、搬了之後會符合一筆位置在新竹實驗室的違規，另外兩行各多 1。
- [ ] AC-0037-41 已解決但涵蓋還沒結束的發現算在 `findings-losing-exception`；`findings-gaining-exception` 只算還在的。
- [ ] AC-0037-42 降噪規則照它的條件：資產的類型、嚴重度上限、依據；重大的發現不算；已知被利用的弱點的發現不算（FEAT-0031）。停用的、到期的規則不算。
- [ ] AC-0037-43 數到一萬就停：一條會多配到一萬零五筆的規則，`findings-gaining-mute` 是 10000、`isCountCapped` 是 true；規則那幾行不設上限。
- [ ] AC-0037-44 `exception-policies-affected`：辦公室那一列。預設的四列不算；訂在新竹的不算。
- [ ] AC-0037-45 `workflow` 的三行，〈例子〉：`due-policies-affected` 3、`assignment-rules-affected` 2、`open-tasks-holding-assets` 1。全部區域的期限政策不算；關掉的指派規則、條件沒有區域的指派規則、條件是內網的指派規則不算。
- [ ] AC-0037-46 `open-tasks-holding-assets`：K1。已經結束的任務不算；區域是內網的不算；區域是新竹的不算；區域是辦公室但只有台北資產的不算。
- [ ] AC-0037-47 指紋：一張訂在機房的例外到期、同時另一張生效，`exceptions-coming-to-cover` 的筆數一樣、指紋不一樣；新竹多一筆被 E1 蓋住的發現，規則那幾行的指紋都不變；機房多一列期限政策，`due-policies-affected` 的指紋變了。
- [ ] AC-0037-48 兩個實作呼叫之後，各自的 schema 沒有任何一列被新增或修改；呼叫的人的資料範圍是空的時數字一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0037 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測並排：254 萬筆發現、596 張範圍是區域的例外、1,002 條降噪規則，搬一個區域、十一個、一百一十一個，`exception` 的那九行各多久。量測在 SQL 這一層是 39 毫秒、0.56 秒、0.49 秒（連 `core` 的那幾項）。
- 數量那四行的查詢的 `EXPLAIN`（一百一十一個區域的那一次）。
