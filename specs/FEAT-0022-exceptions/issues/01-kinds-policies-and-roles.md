# 01: 類型、政策、權限和角色

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0004 的票 03（角色和權限）；FEAT-0002 的票 01（區域樹）；平台的前置工作第 1 項（`exception` 的 pom 宣告對 `connectivity` 的相依）；FEAT-0011〈平台要先做的事〉第 1、2 項（一次回好幾個錯、POST 也認 `If-Match`）；FEAT-0009〈平台要先做的事〉第 1 項（`app.groups`）。只動 smc-backend。

**What to build:** `exception` 模組的第一批：四個權限和第六個內建的角色；內建的五種類型和 `listExceptionKinds`；`exception.policy` 這張表、預設的四列、`listExceptionPolicies` 和三個改政策的操作；「一張申請用哪一列政策、上限幾天」的計算。

## 不能動的

- 動作只有四種（AUTHZ-02）：誰簽哪一關是政策裡的群組，不是新的權限。
- 類型和它們的效果是內建的資料，這一份沒有改它們的操作。
- 政策的表不加 row policy：找政策要往上讀到範圍外的上層；誰看得到哪幾列由查詢自己寫條件。
- SMC 驗不了群組存不存在：群組只當一個字存起來。

## Backend

- [ ] AC-0022-01 權限和角色：migration 之後，資安人員和任務處理人員多 `exception:read`、`exception:write`；唯讀多 `exception:read`；平台管理者和規則核准人多 `exception:read`、`exception:admin`；多一個內建的角色 `exception-approver`，帶 `core:read`、`report:read`、`report:write`、`exception:read`、`exception:approve`。只有這個角色的人看到空的總覽（FEAT-0010）。
- [ ] AC-0022-02 類型：`listExceptionKinds` 回五種，照規格〈類型〉那張表：代碼、名稱、說明、`requiredFields`、`rateEffect`、`scoreEffect`。`compensating` 的 `requiredFields` 是 `compensatingControls` 和 `residualRisk`；`maintenance` 是 `plannedFixDate`；`false-positive` 是空的。只有 `false-positive` 是 `excluded`，只有 `compensating` 是 `compliant`。
- [ ] AC-0022-03 預設的政策：migration 之後 `listExceptionPolicies` 回四列 `isDefault` 是 true 的：重大 90 天，高、中、低各 180 天；`approverGroupRefs` 是空的、沒有 `escalationGroupRef`、`isCompensatingRequired` 是 false、`maxRenewals` 是 2；`effectiveMaxDays` 等於 `maxDays`。
- [ ] AC-0022-04 新增區域的政策（`createExceptionPolicy`）：辦公室、重大、60 天、兩個群組、往上送給 `ciso-office`，回 201，讀得回來，`zoneName` 是辦公室；記一筆稽核紀錄（種類 `exception-policy`，帶內容）。同一個區域同一級再建一次回 409 `exception-policy.exists`。
- [ ] AC-0022-05 只能更短：辦公室重大是 60 天時，台北重大訂 90 天回 422 `exception-policy.content-invalid`，`errors` 是 `/maxDays` 的 `exception-policy.longer-than-above`；訂 60 天、45 天可以。預設重大是 90 天時，內網重大訂 120 天被擋。群組重複回 `/approverGroupRefs/1` 的 `exception-policy.group-repeated`。
- [ ] AC-0022-06 上面後來改短：辦公室重大 60 天之後，內網重大訂 30 天（可以）。辦公室那一列 `maxDays` 還是 60、`effectiveMaxDays` 是 30。預設重大改成 20 天之後，內網那一列 `effectiveMaxDays` 是 20。
- [ ] AC-0022-07 換掉和刪掉：`replaceExceptionPolicy` 換內容，區域和嚴重度不變；稽核紀錄有改前和改後；沒帶 `If-Match` 428、版本不對 412。`deleteExceptionPolicy` 之後那個區域回到上層的；刪預設的回 409 `exception-policy.is-default`。
- [ ] AC-0022-08 政策照資料範圍：資料範圍只有台北的人，`listExceptionPolicies` 看到預設的四列、台北的、辦公室和內網的（上層），看不到機房和對外服務區的。他有 `exception:admin` 時：改台北的可以；改辦公室的回 403 `exception-policy.zone-scope-required`；改機房的回 404 `exception-policy.not-found`；替機房新增回 422 `/zoneId` 的 `exception-policy.zone-not-found`；改預設的可以。
- [ ] AC-0022-09 誰能做：`listExceptionKinds`、`listExceptionPolicies` 沒登入 401、沒有 `exception:read` 403；三個改政策的沒有 `exception:admin` 403（資安人員、例外核准人都是）。`listExceptionPolicies` 帶 `zoneId`、`isDefault` 各濾得出來；順序是預設的在前、再照區域的名稱，同一個區域裡重大的在前。
- [ ] AC-0022-10 用哪一列（單元測試）：規格〈例子〉的政策下，台北的高用預設（180 天、一關沒有群組）；新竹的重大用辦公室那一列（60 天、兩個群組）；對外服務區的高用它自己的（90 天）；機房的重大、對外服務區的重大用預設（90 天）；沒有區域的用預設。內網重大訂 30 天之後，新竹的重大：關卡是辦公室的兩個群組，上限 30 天。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0022 smc-backend` 的輸出。
