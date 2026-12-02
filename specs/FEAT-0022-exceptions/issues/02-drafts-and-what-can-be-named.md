# 02: 草稿、範圍，和申請的人說得出什麼

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01；FEAT-0005 的票 02（`core.pub_finding`）；FEAT-0007 的票 06（`core.pub_asset`）；FEAT-0016 的票 03（任務裡的發現、`FindingSubjectSource`）。只動 smc-backend。

**What to build:** `createExceptionRequest`、`getExceptionRequest`、`replaceExceptionRequest`、`deleteExceptionRequest`；`exception.request`、`scope_finding`、`scope_asset`、`request_event` 四張表；範圍配依據、歸在哪個區域、申請的人說得出什麼的檢查。`core` 公開的介面 `FindingAccessSource` 和 `workflow` 的實作（放在各自的資料夾）。清單和其餘的讀法在票 06。

## 不能動的

- 申請人取自登入的身分（資料庫從 `app.actor` 填），不取自請求。
- 看不到的東西和不存在的回同一個錯（AUTHZ-13）。
- `exception` 不讀 `workflow` 的表。作保是 `workflow` 透過 `core` 的介面回答的，而且不在 `exception` 的交易裡問。
- 用系統身分讀發現的只有一個地方：被作保的那幾筆，只給它們所在的區域。
- 草稿可以缺這種類型要填的東西；那是送出時才擋的（票 04）。

## Backend

- [ ] AC-0022-11 存草稿：申請甲（補償控制、GR-CFG-001、發現 F1、申請到 2027-03-01）回 201：`state` 是 `draft`、沒有 `number`、`round` 是 0、`requester` 是呼叫的人、`zoneId` 是台北、`scope.isConditional` 是 false、`steps` 是空的、`coveredCount` 是 1、`subject` 帶編號 `GR-CFG-001` 和名稱。歷程一筆 `created`、稽核一筆。請求裡沒有地方可以指定申請人。
- [ ] AC-0022-12 歸在哪個區域：庚（V1、V3）歸在內網；乙（區域：辦公室）歸在辦公室；丙（新竹 → 機房）歸在機房；一對「機房 → 外面」歸在機房；戊（整條控制項）沒有 `zoneId`；資產 sw-01、sw-03 歸在辦公室。發現一筆在對外服務區、一筆在台北：422，`errors` 是 `/scope/findingIds` 的 `exception-request.no-common-zone`。
- [ ] AC-0022-13 範圍配依據：矩陣配 `asset`、`zone`、`control`，控制項配 `zone-pair`：`/scope/kind` 的 `exception-request.scope-not-for-subject`。`finding` 的範圍帶了 `zoneId`、`zone` 的範圍沒有 `zoneId`、`control` 的範圍帶了 `assetIds`：`/scope` 的 `exception-request.scope-fields-invalid`。不存在的控制項：`/subject` 的 `exception-request.subject-not-found`，而且不往下檢查範圍。
- [ ] AC-0022-14 指名的發現：F1 配依據是 GR-ACL-001 的申請：`/scope/findingIds/0` 的 `exception-request.finding-subject-mismatch`。同一筆列兩次：`/scope/findingIds/1` 的 `exception-request.target-repeated`。不存在的識別碼、資料範圍外的發現（範圍只有新竹的人列 F1）回的是同一個 `exception-request.finding-not-found`。一次有三個錯時三筆都在 `errors` 裡。
- [ ] AC-0022-15 區域、資產、一對區域要在範圍內：資料範圍只有新竹的人，`zone` 給辦公室、`asset` 給 sw-02：`exception-request.zone-not-found`、`exception-request.asset-not-found`。一對「新竹 → 機房」他申請不了（歸在機房：`/scope/destination` 的 `zone-not-found`）；「機房 → 新竹」可以（歸在新竹），回來的 `scope.source` 帶機房的名稱和代碼。兩端都是外面：`exception-request.outside-to-outside`。`kind` 是 `zone` 沒有 `zoneId`：`exception-request.endpoint-invalid`。
- [ ] AC-0022-16 整條控制項：資料範圍是內網的人申請戊：422 `/scope` 的 `exception-request.zone-scope-required`。資料範圍有對外服務區和內網的人可以：內建的「未分區」不算在「每一個最上層的區域」裡。
- [ ] AC-0022-17 服務：一對區域的範圍帶 tcp/3389，讀回來是整理過的一段；tcp/8000-8442 加 tcp/8443 讀回來合成 tcp/8000-8443；`tcp` 沒有埠：`/scope/services/0` 的 `exception-request.service-invalid`。
- [ ] AC-0022-18 連結和日期：`http://` 的連結、帶帳號密碼的網址：`/references/0/url` 的 `exception-request.url-invalid`。`plannedFixDate` 比 `requestedUntil` 晚：`/plannedFixDate` 的 `exception-request.date-invalid`。補償控制的類型沒有列補償控制，草稿照樣存得起來。日期寫成 `2027/03/01` 由平台回 400。
- [ ] AC-0022-19 換掉和刪掉：申請人換掉草稿的內容，範圍從發現改成區域，`zoneId` 跟著重算，原本指名的發現那幾列沒有留下；歷程多一筆 `changed`。別人（看得到這個區域的資安人員）讀、換掉、刪掉這張草稿都是 404 `exception-request.not-found`。刪掉之後 `getExceptionRequest` 是 404。沒帶 `If-Match` 428、版本不對 412。
- [ ] AC-0022-20 作保的路：沒有資料範圍、在 `net-ops` 的任務處理人員；F1 在一張派給 `net-ops`、還沒結束的任務裡。他申請甲回 201，回來的 `coveredCount` 是 1。F2 不在他任何任務裡：`finding-not-found`。那張任務改派給別的群組、或結束之後再申請 F1：`finding-not-found`。他申請 `asset`、`zone`、`control` 的範圍：`asset-not-found`、`zone-not-found`、`zone-scope-required`。
- [ ] AC-0022-21 作保的路讀不到別的：上一條的人把 F2 的識別碼混進 `findingIds` 時整個請求是 422，回應裡沒有 F2 的任何欄位。`workflow` 的實作被拿掉（沒有任何模組作保）時，他一筆都申請不了。他送出之後任務被改派，他仍然讀得到自己的申請。
- [ ] AC-0022-22 誰能做：`createExceptionRequest`、`replaceExceptionRequest`、`deleteExceptionRequest` 沒登入 401、沒有 `exception:write` 403（唯讀、只有例外核准人的人）。每一種 422 之後沒有多出草稿、歷程和稽核紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0022 smc-backend` 的輸出。
