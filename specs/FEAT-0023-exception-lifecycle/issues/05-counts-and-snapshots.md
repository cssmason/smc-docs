# 05: 有幾張例外：筆數、快照、總覽的預設

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 04；FEAT-0010 的票 03、06（內建的預設版面、每天的快照和 `MetricSource`）。只動 smc-backend。

**What to build:** `countExceptionRequests`；`exception` 替每天的快照給三個數字；資安人員的預設版面多一格。

## 不能動的

- 筆數操作收的條件和清單完全一樣，用同一段查詢的條件：數字要等於清單的總筆數。
- 數的是呼叫的人看得到的。
- 因人而異的數字不存快照。
- 小工具的定義只在 `domains/widgets.md`。

## Backend

- [ ] AC-0023-42 筆數等於清單：`countExceptionRequests` 帶規格〈清單多的條件〉和 FEAT-0022 的每一個條件各一次，`total` 等於同樣條件的清單的 `totalSize`。例子：時鐘是 2026-12-10 時 `state=active` 是 5。
- [ ] AC-0023-43 分開看：`groupBy` 給 `state`、`exception-kind`、`severity`、`zone`，各回每一組的筆數、最多的在前，加起來等於 `total`。`zone` 是每個區域自己的、帶名稱；戊沒有區域，在一組沒有 `key` 的裡面。`groupLimit` 比組數小時 `groupCount` 還是全部的組數。
- [ ] AC-0023-44 看得到的才數：資料範圍只有新竹的人 `state=active` 數到的是歸在新竹的、自己申請的、對整條控制項的；別人的草稿不算。他什麼都看不到時 `total` 是 0、`hasAny` 是 false。
- [ ] AC-0023-45 環境範圍：帶 `withinZoneId`、環境或雲端供應商的任何一個時，對整條控制項的例外不算；`groupBy=zone` 時沒有那一組沒有 `key` 的。
- [ ] AC-0023-46 四種小工具的條件：`exceptions-active`、`exceptions-expiring`、`exceptions-pending`、`my-exceptions-awaiting` 照 `domains/widgets.md` 的條件送，數字各等於帶同樣條件的清單的總筆數。
- [ ] AC-0023-47 每天的快照：`exception` 實作 `MetricSource`，給三個數字每個區域的值：生效中（帶類型和嚴重度）、快到期（帶類型）、等核准（帶嚴重度）；對整條控制項的記在區域是空的那一列。存下來的數字等於那一刻用系統身分、全部區域數到的。`my-exceptions-awaiting` 不存。
- [ ] AC-0023-48 預設的版面：資安人員的預設多一格 `exceptions-expiring`，只加在沒有人改過的預設上；改過的不動。`my-exceptions-awaiting` 存進版面時，沒有 `exception:approve` 的人被擋下（照 FEAT-0010 對「看不到這一種」的做法）。
- [ ] AC-0023-49 誰能做、不記讀取：`countExceptionRequests` 沒登入 401、沒有 `exception:read` 403；不留讀取紀錄。`groupBy` 給不認得的值由平台回 400。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0023 smc-backend` 的輸出。
