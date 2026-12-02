# 05: 區域規則：綁在哪些區域、各區域的值、只能更嚴

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 04；平台的前置工作第 3 項（檢查 `SECURITY DEFINER` 函數的寫法）；FEAT-0002 的票 01（`core.pub_zone`、資料範圍）、票 04（資料範圍的指派，測試要收回一個人的範圍）。只動 smc-backend。

**What to build:** 一份變更除了內容，還可以帶幾個區域的區域規則：這個區域綁不綁這條控制項、替哪幾個參數訂了自己的值。新增控制項、選區域、填值可以一次送出、一次核准。區域訂的值比上面給的寬，在存的那一刻就被擋下。各區域的值照區域管：範圍內的人看得到自己的和上層訂的，看不到旁邊的；送出和核准的人要有變更動到的每個區域。這張票做完，MVP-4 的第二個出場條件驗得到。

## 不能動的

- 契約：實作 `listZoneRules`，並讓變更的幾個操作認得 `zoneRules`；不改契約。
- 寬嚴的判斷只有一個地方（票 01 那個不碰資料庫的計算），照 `spec.md`〈參數的方向〉；HTTP 這一層不另外寫一份。
- 區域規則和誰比：和「這份變更核准之後」上面每一層合起來給的值比（`spec.md`〈變更〉）。變更沒有帶到的區域不比、也不改。
- `compliance.zone_rule` 和 `compliance.control_change_zone_rule` 的 row policy 用 FEAT-0002 的標準寫法，不為了「看得到上層」改 policy。上層的列只從 `compliance.zone_rule_in_sight` 來；這個函數自己寫範圍的條件、寫 `SET search_path`、只授權給 `compliance` 的帳號。
- 資料範圍從這個請求的 `Actor` 讀。核准的人沒有額外的範圍；不用 `ActorContext.callAs` 把範圍放大來寫。
- 區域的上下層和狀態讀 `core.pub_zone`，不讀 `core` 的資料表。
- 沒有任何寫法可以讓下層不要上層傳下來的控制項。

## Backend

- [ ] AC-0011-51 資料庫這一層（測試的輔助類別、`compliance` 的模組帳號）：直接查 `compliance.zone_rule` 只有範圍內區域的列；`compliance.zone_rule_in_sight` 多了範圍內區域的上層的列、沒有旁邊區域的；沒有設範圍時兩種都是 0 筆；替範圍外的區域寫一筆被 policy 拒絕。`compliance.control_change_zone_rule` 也只有範圍內的。
- [ ] AC-0011-52 變更帶區域規則：`createControlChange` 帶兩個範圍內區域的 `zoneRules`，回 201；`zoneRuleCount` 是 2、`hiddenZoneRuleCount` 是 0，`zoneRules` 讀回來和送的一樣。區域不存在、或不在作者的範圍內，回 422（`/zoneRules/N/zoneId`、`zone-rule.zone-not-found`，兩種一樣）；停用的區域回 `zone-rule.zone-retired`；同一個區域出現兩次回 `zone-rule.zone-repeated`。
- [ ] AC-0011-53 值的規則：控制項沒有的參數回 422（`…/name`、`zone-rule.parameter-unknown`）：變更自己帶了內容就照那份內容看（新加的參數可以在同一份變更裡訂值），沒帶就照現在生效的。同一個參數出現兩次回 `zone-rule.parameter-repeated`。值不是剛好一個屬性、屬性和型別不合、網段讀不成，回 `zone-rule.value-invalid`。
- [ ] AC-0011-54 只能更嚴：十種「型別配方向」（`spec.md`〈參數的方向〉第二欄，`site` 以外的）各挑〈規則的例子〉的一列收的、一列不收的。不收的回 422，`pointer` 指到那個值、`code` 是 `zone-rule.looser-than-above`；和上面一樣的值收；`site` 的值不管上面是什麼都收。上面的值從預設值來、從上一層區域來、從上兩層來，各驗一次。（MVP-4 的出場條件 ②）
- [ ] AC-0011-55 和變更核准之後的上面比：同一份變更把上層訂成 12、下層訂成 14（`min`），收；上層 16、下層 14，不收，`pointer` 指到下層的那個值。變更把預設值改成 16、沒有帶到下層（下層原本是 14），收。
- [ ] AC-0011-56 核准：變更帶的每個區域，區域規則換成變更裡寫的（整份：沒寫到的參數就沒有值了）；「不綁、也沒有值」的那一筆被拿掉。控制項的 `version` 多一、`boundZoneCount` 是對的。一份新增控制項的變更同時帶內容和區域規則：核准之後控制項和區域規則一起出現；被退回的什麼都沒有。
- [ ] AC-0011-57 `listZoneRules`：照控制項的編號、再照區域排，可以分頁；`controlId`、`zoneId`、`isBound` 三個篩選；`withinZoneId`、`zoneEnvironment`、`zoneCloudProvider` 照 API-39。每一筆有 `controlCode`、`isInScope`、`changeId`。
- [ ] AC-0011-58 讀得到上層、讀不到旁邊：只有下層那個區域的人，`listZoneRules?controlId=` 回他那一區的（`isInScope` 是 `true`）和上層區域的（`false`），沒有旁邊區域的，`totalSize` 也不算；上層的人看得到下層的；沒有任何範圍的人是空的。
- [ ] AC-0011-59 換掉和送出要每個區域仍在範圍內：作者起草之後被收回其中一個區域的資料範圍，他的 `getControlChange` 的 `hiddenZoneRuleCount` 是 1；`replaceControlChange` 和 `submitControlChange` 都回 403 `control-change.zone-scope-required`，變更沒有變。他刪得掉這份草稿，刪了之後那個區域的那一筆也不在表裡了（用測試的輔助類別看）。
- [ ] AC-0011-60 核准和退回要每個區域在範圍內：核准的人少了變更裡的一個區域，核准和退回都回 403 `control-change.zone-scope-required`，什麼都沒有變；每個區域都有的人核准得了。只改內容的變更不看資料範圍。
- [ ] AC-0011-61 範圍外的人看變更：沒有那個區域的讀者，`getControlChange` 看得到內容，`zoneRules` 裡沒有那個區域，`hiddenZoneRuleCount` 是 1、`zoneRuleCount` 是全部的數量。`listControlChanges?zoneId=` 給一個範圍內的區域，回帶了它的變更；給範圍外的，回空的。
- [ ] AC-0011-62 沒有改到東西：帶的每個區域規則都和現在的一樣（值的清單順序不同也算一樣）、沒有帶內容，送出回 422 `control-change.no-change`。
- [ ] AC-0011-63 稽核和讀取紀錄：核准時每個改到的區域規則各交出一筆（種類 `zone-rule`，帶區域，綁不綁和值的改前改後）。建立和換掉一份帶區域規則的變更，交出的那一筆（種類 `control-change`）裡只有區域的識別碼，沒有值。`listZoneRules` 一頁有兩個區域的列時，讀取紀錄照 FEAT-0003 分成兩筆，各帶自己的區域。`listZoneRules` 有 401 和 403。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0011 smc-backend` 的輸出。
- 兩張表的 policy 和 `compliance.zone_rule_in_sight` 寫成什麼；檢查寫法的工具有沒有通過。
- AC-0011-54 用了〈規則的例子〉的哪幾列。
- 一次量測，只附數字：一份變更帶 50 個區域的規則，核准那一個請求花多久（從 HTTP 量，經過 JPA）。
