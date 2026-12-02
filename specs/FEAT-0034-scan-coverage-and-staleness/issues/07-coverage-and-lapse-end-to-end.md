# 07: 涵蓋和太久沒確認從頭走到尾

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 這一份的票 01 到 05；FEAT-0033 的票 06（例子接在它的例子後面）；FEAT-0026 的票 01 到 05（那一份例子裡沒有被掃過的四台和它們的關鍵度）。只動 smc-backend。

**What to build:** 規格〈例子〉寫成一個測試，放在 `apps/all-in-one`：用契約的操作從 HTTP 打進去，時鐘和背景的工作由測試推。資料是 FEAT-0033 的例子在 1 月 21 日之後的樣子，加上 FEAT-0026 例子裡沒有被掃過的那四台。

## 不能動的

- 每一步用契約的操作做，不直接寫資料庫（建資料的那一段除外）；存的表用擁有者的身分讀來比。
- 期望的數字照規格〈例子〉寫死：這個測試看的是整條路接不接得上、數字對不對得回規格。
- 它不取代各模組自己的測試。
- 測試資料只用保留位址和 2099 年的編號。

## Backend

- [ ] AC-0034-84 開始的樣子（1 月 25 日）：九台在用的資產，每一台的類型、區域、關鍵度和規格的表一樣；`vuln.asset_scan` 有五列，時間和表一樣；九筆還在的發現的 `lastConfirmedAt` 和 `isStale` 和表一樣。
- [ ] AC-0034-85 管理者的涵蓋：`getScanCoverageRate` 是 9、2、1、3、4；`listScanCoverageRates` 三種分法的組、數字和順序和規格的表一樣；`sort=-uncoveredCount` 依類型時伺服器第一。
- [ ] AC-0034-86 清單和一台：`listAssetScanCoverage` 九台的順序；三個 `coverage`、`assetType=server`、`criticality=critical` 各回哪幾台；`countAssetScanCoverage` 的 7 和兩種分法；`getAssetScanCoverage` 讀 web-01 和 sw-02。都和規格寫的一樣。
- [ ] AC-0034-87 另一個人：只看得到對外服務區的人，涵蓋是 1、1、1、0、0，清單只有 web-01，讀 dc-01 的 `getAssetScanCoverage` 是 404。
- [ ] AC-0034-88 2 月 5 日和 2 月 15 日：甲登入掃了 dc-01、dc-02 之後（重算過）是 9、4、3、1、4，F5、F6 不再是很久沒確認；時鐘撥到 2 月 15 日、重算之後是 9、3、2、2、4，web-01 是 `stale`，F2、F4、F12 是很久沒確認。
- [ ] AC-0034-89 3 月 2 日：3 月 1 日那一趟沒有東西；3 月 2 日那一趟結束 F8（`not-confirmed`），那一趟的數字是找到 1、結束 1、還在 9；涵蓋是 9、2、2、3、4；筆數是 8、帶 `resolution=not-confirmed` 是 1；小工具「太久沒確認而結束的發現」是 1。
- [ ] AC-0034-90 3 月 5 日和 3 月 10 日：甲登入掃了 web-01 之後是 9、3、3、2、4；甲又報後來補進清冊的那一台之後 F8 重新打開（同一筆，`openedAt` 是 3 月 10 日），涵蓋是 9、2、1、3、4，筆數是 9、帶 `resolution=not-confirmed` 是 0。
- [ ] AC-0034-91 擋下和放行（最少筆數設成 2）：3 月 21 日那一趟是 `held`（找到 3、門檻 2），F9、F10、F11 都還在；3 月 22 日是同一趟；管理者放行之後三筆結束、還在的是 6 筆。時鐘再往後七天（測試把 E1 的期限排在這之後）：例外 E1 自己結束（`findings-resolved`）。之後乙又報 X-7：F10、F11 重新打開，帶 `isExcepted=true` 的清單沒有它們。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0034 smc-backend` 的輸出。
