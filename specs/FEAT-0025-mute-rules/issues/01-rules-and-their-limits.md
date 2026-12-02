# 01: 降噪規則和四條限制

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0022 的票 01、02（`exception` 的骨架、`FindingSubjectSource`）；FEAT-0004 的票 01（登入過的人）。只動 smc-backend。

**What to build:** `exception.mute_rule` 這張表；`listMuteRules`、`createMuteRule`、`getMuteRule`、`replaceMuteRule`；規則的內容怎麼檢查。套用（蓋住發現）在票 03：這一張存了規則，`isApplying` 是 true 就好。

## 不能動的

- 降噪沒有核准。取代它的是寫死的限制：理由、負責的人、到期日、蓋不住最嚴重的。
- 規則受區域管轄：範圍外的規則和不存在的一樣（AUTHZ-13）。
- 區域建了就不改；沒有刪除。
- 建的人取自登入的身分，不取自請求。

## Backend

- [ ] AC-0025-01 建規則：規則一（台北、嚴重度在低以下、理由、到期日 2027-03-01）回 201：`state` 是 `active`、`isEnabled` 是 true、`owner` 和 `createdBy` 是呼叫的人、`renewalCount` 0、`isApplying` 是 true、`zoneName` 是台北。稽核一筆（種類 `mute-rule`，帶內容和區域）。
- [ ] AC-0025-02 條件讀得回來：規則二（依據是 GR-CFG-003、中以下）的 `condition.subject` 帶編號和名稱；規則三的 `assetTypes` 是 [`switch`]；`findingKind` 給了就在。四條規則各建一次都存得起來。
- [ ] AC-0025-03 一定有理由和到期日：沒有 `reason`、沒有 `expiresOn`、`maxSeverity` 給 `critical`：平台回 400。到期日是今天：422，`/expiresOn` 的 `mute-rule.expiry-in-past`；366 天後：`mute-rule.expiry-too-far`；365 天後可以。`smc.exception.mute-max-days` 改成 90：91 天後被擋。
- [ ] AC-0025-04 區域要在範圍內：資料範圍只有新竹的人替台北建：422，`/zoneId` 的 `mute-rule.zone-not-found`；不存在的區域一樣。沒有資料範圍的任務處理人員（有 `exception:write`）替任何區域建都是這個錯。
- [ ] AC-0025-05 條件的檢查：不存在的控制項：`/condition/subject` 的 `mute-rule.subject-not-found`。種類是連線、依據是控制項：`/condition` 的 `mute-rule.kind-subject-mismatch`。資產的類型重複：`/condition/assetTypes/1` 的 `mute-rule.asset-type-repeated`。一次有三個錯時三筆都在 `errors` 裡。
- [ ] AC-0025-06 負責的人：`ownerSubject` 給一個登入過的人：`owner` 是他、`ownerName` 是他的名字。給沒有登入過的：`/ownerSubject` 的 `mute-rule.owner-not-found`。
- [ ] AC-0025-07 修改：`replaceMuteRule` 換名稱、條件、理由、負責的人；區域沒有地方可以改。稽核一筆有改前和改後，連同那一刻蓋住幾筆。沒帶 `If-Match` 428、版本不對 412。
- [ ] AC-0025-08 到期日不能往後：`replaceMuteRule` 把 2027-03-01 改成 2027-02-01 可以；改成 2027-03-02：422，`/expiresOn` 的 `mute-rule.expiry-extended`；不動可以。
- [ ] AC-0025-09 停用和啟用：`isEnabled` 給 false：`state` 是 `disabled`；再給 true：`active`。兩次各一筆稽核紀錄。
- [ ] AC-0025-10 清單：`listMuteRules` 生效中的在前、最快到期的在最上面，其餘照建立的時間新的在前；`state` 給好幾個、`zoneId`、`withinZoneId`、環境、雲端供應商各濾得出來。資料範圍只有台北的人看得到台北的規則，看不到辦公室的（清單沒有、讀是 404 `mute-rule.not-found`）；資料範圍是辦公室的人兩個都看得到。
- [ ] AC-0025-11 誰能做：`listMuteRules`、`getMuteRule` 沒登入 401、沒有 `exception:read` 403；`createMuteRule`、`replaceMuteRule` 沒有 `exception:write` 403（唯讀、只有例外核准人的人）。每一種 422 之後沒有多出規則和稽核紀錄。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0025 smc-backend` 的輸出。
