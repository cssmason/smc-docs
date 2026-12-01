# 06: 排行和筆數從頭走到尾

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01 到 04；FEAT-0032 的票 07 以前的每一張（例子接在它後面）。只動 smc-backend。

**What to build:** 規格〈例子〉寫成一個測試，放在 `apps/all-in-one`：用契約的操作從 HTTP 打進去，時鐘和背景的工作由測試推。資料是 FEAT-0032 的例子在 1 月 20 日重算做完之後的樣子。

## 不能動的

- 每一步用契約的操作做，不直接寫資料庫（建資料的那一段除外）；存的那兩張表用擁有者的身分讀來比。
- 期望的數字照規格〈例子〉寫死：這個測試看的是整條路接不接得上、數字對不對得回規格。
- 它不取代各模組自己的測試。
- 測試資料只用保留位址和 2099 年的編號。

## Backend

- [ ] AC-0033-73 開始的樣子：十筆還在的弱點發現，每一筆的嚴重度和處置和規格的表一樣；`vuln.finding_detail` 的 `disposition` 也是。
- [ ] AC-0033-74 管理者的排行：六列，順序、`sortScore`、`severity`、`openFindingCount` 和規格的表一樣；`scan-b:X-7` 的 `isRated` 是 false、沒有 `score`；CVE-2099-0004 不在；`totalSize` 是 6。
- [ ] AC-0033-75 排行的條件：`sort=finding-count` 的順序；`isKnownExploited=true` 兩列；`minCvssBaseScore=9` 兩列；`severity=critical` 兩列；`withinZoneId` 是機房兩列、各 1 筆。都和規格寫的一樣。
- [ ] AC-0033-76 另外兩個人：資安人員是五列（沒有 CVE-2099-0003），筆數和管理者的一樣；第三個人是五列，CVE-2099-0002 和 CVE-2099-0001 各 1 筆。資安人員那一次沒有用到每個弱點的總數（`vuln.pub_weakness_open_count` 對他一列都不回）。
- [ ] AC-0033-77 發現的筆數：管理者照規格那張表的七列，每一個總數和分開看的數字；資安人員不帶條件是 9；第三個人是 6。
- [ ] AC-0033-78 小工具的三個數字，三個人各一組：10、3、2；9、3、2；6、2、2。
- [ ] AC-0033-79 這一天的快照：四個數字每個區域、每一級嚴重度的值和規格的表一樣；`weaknesses-known-exploited-total` 在區域是空的那一列。
- [ ] AC-0033-80 1 月 21 日：F13 解決之後，CVE-2099-0001 的 `openFindingCount` 是 2、不帶條件的筆數是 9、依區域分沒有辦公室。E4 結束之後，`isExcepted=true` 是 3，`isExcepted=false`、`isMuted=false` 是 5（重大 3、高 2），排行沒有變。存的兩張表和重新數的一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0033 smc-backend` 的輸出。
