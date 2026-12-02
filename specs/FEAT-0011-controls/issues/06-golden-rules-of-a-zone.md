# 06: 黃金規則：每個區域實際算數的值

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 05。只動 smc-backend。

**What to build:** 問一個區域，回它要守的每一條控制項：自己綁的、上層傳下來的；每個參數現在算數的值是多少、是哪一層訂的、缺不缺。上層後來改嚴了，下層原本的值不會被改寫，但看得出它不再照原樣算數；核准那次改嚴之前，核准的人看得到會影響哪些區域。區域的上層換了、參數被拿掉、控制項退役，都不用改任何一列，下一次讀就是新的結果。規則評估（FEAT-0013）之後從這裡拿每個區域的規則和值。

## 不能動的

- 契約：實作 `listZoneGoldenRules`、`listControls` 的 `inForceInZoneId`、`getControlChange` 的 `impact`；不改契約。
- 算數的值每次讀的時候算，不另外存一份算好的。
- 算法照 `spec.md`〈黃金規則：一個區域實際算數的〉，用票 01 那個不碰資料庫的計算；〈規則的例子〉的 29 列是它的單元測試。
- 上層改嚴、區域換上層、參數被拿掉、控制項退役，都不改寫任何區域規則。
- 問的區域要在呼叫的人的範圍內；整條線上層的區域規則只從 `compliance.zone_rule_in_sight` 來。
- `impact` 照呼叫的人看得到的區域規則算；看不全時 `isPartial` 是 `true`，不想辦法讀範圍外的。
- 這張票給規則評估用的是模組裡的一個 public 方法（給一個區域，回它的黃金規則和值）；不開 `pub_` view、不發事件。

## Backend

- [ ] AC-0011-64 `listZoneGoldenRules` 生效的範圍：控制項綁在上層，下層的清單裡有它，`origin` 是 `inherited`、`boundZoneId` 是綁它的那個區域（上兩層都綁時是最上面的那個）；只綁在這個區域是 `own`、沒有 `boundZoneId`；`isBoundEverywhere` 的是 `inherited`、沒有 `boundZoneId`；只綁在旁邊的區域或下層的沒有它；退役的沒有。照編號排、可以分頁，`origin` 可以篩。
- [ ] AC-0011-65 區域要在範圍內：不在範圍內的、只看得到名稱的上層、不存在的，都回 404 `zone.not-found`。
- [ ] AC-0011-66 算數的值：整條線都守規矩時是最近那一層訂的；只有預設值時 `setBy` 是 `default`；區域訂的是 `zone` 加 `setByZoneId`；`valueAbove` 是上面合起來給的，上面沒有給就沒有這個欄位；`hasOwnValue`。整條線都沒有值時沒有 `value`、`isMissing` 是 `true`。
- [ ] AC-0011-67 繼承來的拿不掉：下層的區域規則 `isBound` 是 `false`、只訂了值，核准之後下層的黃金規則還是有這一條。上層在自己那一層把它解開並核准之後，下層才沒有。
- [ ] AC-0011-68 上層後來改嚴：下層的 14 核准之後，上層從 12 改成 16 並核准。下層的區域規則沒有被改到（`updatedAt` 和值都一樣）；下層黃金規則的值是 16、`setBy` 是 `zone`、`setByZoneId` 是上層、`hasOwnValue` 是 `true`、`isOwnValueEffective` 是 `false`；`listZoneRules` 下層那一筆的值 `isEffective` 是 `false`。清單的例子（上層 `ssh`、`https`，下層原本是 `https`、`snmp`）：算數的是 `https`，`setBy` 是 `combined`。
- [ ] AC-0011-69 `impact`：上一條的那次變更在核准之前，`getControlChange` 的 `overshadowedCount` 是 1，`overshadowed` 有下層那個區域和參數的名稱。把綁定從一個區域改成 `isBoundEverywhere`：`zonesNewlyInForceCount` 是原本沒有這一條的啟用中的區域數。解開綁定：`zonesNoLongerInForceCount`。拿掉一個有區域訂了值的參數：`droppedValueCount`。這條控制項有呼叫的人看不到的區域規則時 `isPartial` 是 `true`。核准的和退回的變更沒有 `impact`。
- [ ] AC-0011-70 拿掉的參數：核准一版拿掉參數 `p` 之後，各區域原本替 `p` 訂的值不出現在 `listZoneRules` 和 `listZoneGoldenRules`；那些區域規則的列沒有被改到。之後核准一次那個區域的區域規則，`p` 的值才從表裡消失（用測試的輔助類別看）。
- [ ] AC-0011-71 區域換了上層：搬移區域的操作還沒有，用測試的輔助類別直接改一個區域的上層。不做任何別的事，它的黃金規則就照新的上層：舊上層綁的沒有了、新上層綁的有了；自己的值比新的上面寬時 `isOwnValueEffective` 是 `false`。
- [ ] AC-0011-72 還沒生效就先訂的值：區域替一條沒有在它那裡生效的控制項訂了值，黃金規則裡沒有這一條、`listZoneRules` 有；之後上層綁了，黃金規則出現這一條，用的是那個值。
- [ ] AC-0011-73 `listControls?inForceInZoneId=`：綁在那個區域、它的上層、或全部區域的有；其餘沒有；區域不在範圍內時是空的。
- [ ] AC-0011-74 兩個數量：一連串核准（綁、解開、只訂值、拿掉整筆）之後，每條控制項上的兩個數量等於表裡實際的筆數；`boundZoneCount` 不照呼叫的人的範圍。
- [ ] AC-0011-75 `listZoneGoldenRules` 有 401 和 403；讀取紀錄帶那個區域和每一條控制項的識別碼。「算數的值」在模組裡有單元測試：〈規則的例子〉的 29 列每一列一個案例，另外有整條線的四種（三層都守規矩、上層後來改嚴、清單合出來的值誰都沒訂過、整條線都沒有值）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0011 smc-backend` 的輸出。
- 「算數的值」的計算在程式的哪裡；給規則評估用的那個方法叫什麼、回什麼。
- 一次量測，只附數字：300 條控制項、400 個區域、12,000 筆區域規則時，`listZoneGoldenRules` 第一頁花多久（從 HTTP 量，經過 JPA）；和 `docs/measurements/2026-11-23-postgres18/` 只到 SQL 的數字差多少。
