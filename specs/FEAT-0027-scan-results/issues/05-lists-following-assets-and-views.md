# 05: 清單和明細、跟著資產、給別的模組的

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03、04；FEAT-0007 的票 06（資產的事件）；FEAT-0016 的票 01（替發現記一列）和票 03（依據的說明的介面）。只動 smc-backend。

**What to build:** `listVulnerabilityFindings`、`getVulnerabilityFinding`、`getWeakness`；訂資產的事件、每天對一遍；`vuln.pub_finding_detail`、`vuln.pub_weakness`；替 `weakness` 實作依據的說明。

## 不能動的

- 發現受區域管轄：範圍外的發現清單裡沒有、總筆數不算、直接讀是 404（API-24）。弱點本身不受區域管轄。
- 每一次讀發現都留讀取紀錄；弱點的細節不進 log。
- 清單的每一個條件都是再縮小（API-37）；清單照要看的區域數選查法（規格〈清單怎麼查〉）。
- 資產合併時發現是搬過去，不是關掉重開。
- 處理事件的程式明確帶全部區域的範圍（AUTHZ-17）；重複收到、順序顛倒結果都一樣。

## Backend

- [ ] AC-0027-53 清單：例子五批之後，`listVulnerabilityFindings` 不帶條件回還在的四筆（F2、F4、F5、F6），最嚴重的在前、同一級先看到的在前。每一筆有弱點（編號、名稱、種類、分類）、資產的名稱和類型、位置、嚴重度和 `severitySource`（`reported`）、`isAuthenticated`、`sourceCount`、`disposition`、三個時間。
- [ ] AC-0027-54 條件：`state` 給 `resolved` 是 F1、F3、F7，各有 `resolution` 和 `resolvedAt`；兩個都給是七筆。`severity`［`high`］是 F2、F5、F6；`category`［`misconfiguration`］只有 F4；`isAuthenticated` 給 false 只有 F4（它最後一次是從外面掃到的）。`dataSourceId`［乙］在乙的第一批之後是 F3、F7，五批之後是 0 筆（還在回報的才算）。`weaknessId` 給 CVE-2099-0002 的是 F2、F6；`assetId` 給 dc-01 的是 F5、F6。不存在的弱點、資產是 0 筆，不算錯。
- [ ] AC-0027-55 依區域：`zoneId`［機房］是 F5、F6；`withinZoneId`［內網］也是（機房在它底下）；`zoneEnvironment`、`zoneCloudProvider` 照 API-39。資料範圍只有機房的人不帶條件看到 F5、F6，`totalSize` 是 2；他帶 `assetId` 給 web-01 是 0 筆。
- [ ] AC-0027-56 排序和翻頁：`sort` 給 `-firstSeenAt` 是最新的在前（同一刻的照識別碼倒著排）；一頁 2 筆翻到底，不重複、不漏，兩種排序各一次。兩種查法都走到：把「幾個區域以內」的門檻（預設 100）調小，範圍多於它和少於它的人拿到的清單一樣。帶 `weaknessId` 時兩種排序也各對一次。
- [ ] AC-0027-57 明細：甲的第二批之後，`getVulnerabilityFinding` 對 F3（兩個來源都報過）：`sources` 兩筆，還在回報的乙在前，甲那一筆 `isReporting` 是 false；每一筆有來源的名稱、檢查編號、名稱、嚴重度、`isAuthenticated`、主機的鍵、`matchedBy`、最後一次掃的時間和收到的時間、說明和修法的文字。已解決的有 `resolution`；併掉的有 `duplicateOfId`。有例外蓋著的發現有 `disposition` 和 `dispositionRef`。
- [ ] AC-0027-58 一個弱點和它的發現（MVP-7 的出場條件 ①）：`getWeakness` 對 CVE-2099-0001 回編號、種類、名稱、分類、`firstSeenAt`；`listVulnerabilityFindings` 帶這個弱點、`state` 兩個都給：範圍是全部的人看到 F1、F5 兩筆，範圍只有機房的人只看到 F5。`getWeakness` 不管範圍都讀得到；不存在的是 404 `weakness.not-found`。
- [ ] AC-0027-59 誰能做、讀取紀錄：三個操作沒登入 401、沒有 `vuln:read`（任務處理人員）403。範圍只有機房的人讀 F2（web-01 的）：404 `vulnerability-finding.not-found`，沒有讀取紀錄。讀清單一次一筆讀取紀錄，對象是那一頁的發現、帶區域；讀明細一筆。`getWeakness` 沒有讀取紀錄。
- [ ] AC-0027-60 資產換區域：管理者把 dc-01 指定到台北：F5、F6 的 `zoneId` 是台北，`core` 的那一段跟著換、發 `finding-changed`；範圍只有機房的人下一個請求看不到它們，範圍有台北的人看得到。識別碼、`openedAt` 不變。同一個事件再送一次：沒有任何一列變了。
- [ ] AC-0027-61 資產合併，留下的那一台沒有同一個問題：只有位址的那台（F8 在它上面）併進 web-01：F8 的資產變成 web-01，識別碼和 `openedAt` 不變，`core` 發的是 `finding-changed`，不是解決加新開；主機的對應改記 web-01。
- [ ] AC-0027-62 資產合併，兩邊有同一個問題：兩台資產各有一筆「CVE-2099-0002 在 `tcp/443`」，一台併進另一台：留下的那一台的那一筆還在，`sources` 多了搬過來的來源；搬過來的那一筆 `resolved`、`resolution` 是 `duplicate`、`duplicateOfId` 指到留下的。
- [ ] AC-0027-63 資產退場和恢復：dc-01 退場：F5、F6 解決，`resolution` 是 `asset-retired`。之後甲又送來 dc-01 的結果：主機對不到（`asset-retired`），結果等著。dc-01 恢復：十分鐘內（測試調短）重對，F5、F6 重新打開，還是原來的識別碼。
- [ ] AC-0027-64 每天對一遍：直接把一筆發現的資產改成一台已經併入別台的（繞過事件）。對一遍之後它照合併的規則搬好；log 有一行 WARN，只有數字。兩邊一致時什麼都不寫。
- [ ] AC-0027-65 公開的 view：`workflow` 的帳號設了範圍，讀得到 `vuln.pub_finding_detail` 裡範圍內的發現（識別碼、弱點、資產、區域、位置、是不是登入掃到的、還在不在）；沒有設 `app.zones` 是 0 筆。`vuln.pub_weakness` 不用範圍，有識別碼、種類、編號、名稱、分類。別的模組的帳號碰不到 `vuln` 的表；`vuln` 的帳號登記不了 `compliance` 的發現。
- [ ] AC-0027-66 依據的說明：`workflow` 問 `weakness` 的依據，`vuln` 回編號和名稱；所以由 F5 開的任務，`getTask` 的 `finding.subject` 有 `code`（CVE-2099-0001）和 `name`、`isDescribed` 是 true、沒有 `description` 和 `remediation`。任務處理人員（沒有 `vuln:read`）讀得到這一段。
- [ ] AC-0027-67 任務跟得上：甲的第一批之後 `workflow` 替 F1 到 F6 各記一列（`listTrackedFindings` 帶 `findingKind` 是 `vulnerability` 有六筆），嚴重度的來源是 `reported`；F1 解決之後那一列不在了。由 F1、F5 開任務：同一個弱點、不同的區域，是兩張。
- [ ] AC-0027-68 要附的數字（不當門檻）：還在的發現 300 萬筆、1,000 個區域。清單第一頁（不帶條件、依一個有十萬筆發現的弱點、依一台資產；兩種排序），範圍 1、20、100、全部區域各多久；總筆數數到一萬各多久。一台有兩百筆發現的資產換區域多久。和量測〈弱點的發現〉在 SQL 這一層量到的並排（那裡每一格都在 13 毫秒以內）。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0027 smc-backend` 的輸出。
- AC-0027-68 的數字和量的方法。
