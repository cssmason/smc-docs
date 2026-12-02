# 02: 撤銷、申請人自己結束、問題都修好了

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 01。只動 smc-backend。

**What to build:** `revokeExceptionRequest`、`closeExceptionRequest`；到期的工作多看一件事：指名的例外蓋過的發現全部解決滿 7 天就結束。

## 不能動的

- 撤銷和自己結束只對生效中的例外；別的狀態回 409（AUTHZ-22）。
- 「誰可以做」排在「東西現在是什麼狀態」前面。
- 條件式的例外不會因為問題修好了而結束。
- 7 天是設定值，不寫死。

## Backend

- [ ] AC-0023-11 撤銷：資料範圍有辦公室的例外核准人撤銷乙，寫了原因：`revoked`、`endedAt` 有值；F2 的處置回到 `none`。歷程一筆 `revoked`，原因在裡面；稽核一筆，原因只有長度。
- [ ] AC-0023-12 撤銷的人：乙的關卡是 `sec-managers`、`ciso-office`，兩個群組都不在的例外核准人可以撤銷。申請人自己有核准的權限：可以撤銷自己的。資料範圍只有新竹的：404。對整條控制項的戊，資料範圍是內網的：403 `exception-request.zone-scope-required`。沒寫原因由平台回 400。
- [ ] AC-0023-13 自己結束：甲的申請人結束甲：`closed`、`closeReason` 是 `requester`；原因可以不寫，寫了在歷程裡。看得到甲的別的資安人員：403 `exception-request.not-requester`。
- [ ] AC-0023-14 只有生效中的：對 `draft`、`pending`、`returned`、`expired`、`revoked`、`closed` 的例外撤銷、自己結束：409 `exception-request.not-active`。沒帶 `If-Match` 428、版本不對 412。
- [ ] AC-0023-15 檢查的順序：不是申請人、而且例外已經到期：自己結束回 403（先看是誰，再看狀態）。看不到的例外：404。
- [ ] AC-0023-16 問題都修好了：丁（資產 fw-01）；F3 在 2027-01-02 解決。時鐘是 2027-01-08 時跑工作：丁還是 `active`。時鐘過了解決的時刻滿 7 天之後跑：`closed`、`closeReason` 是 `findings-resolved`；歷程一筆 `closed`，「誰」是工作的名稱。
- [ ] AC-0023-17 不抖：F3 解決 6 天又出現：丁沒有結束，F3 照樣被丁蓋著，`isAfterApproval` 還是 false。指名兩筆發現的例外只有一筆解決：不結束。兩筆都解決但其中一筆才 3 天：不結束；都滿 7 天：結束。
- [ ] AC-0023-18 條件式的不自動結束：整條控制項的、一個區域的、一對區域的例外各一張，蓋住的發現全部解決滿 7 天：三張都還是 `active`。
- [ ] AC-0023-19 設定值：`smc.exception.close-after-resolved-days` 是 0 時，發現解決之後下一次工作就結束。
- [ ] AC-0023-20 誰能做：`revokeExceptionRequest` 沒有 `exception:approve` 403（資安人員預設就是）；`closeExceptionRequest` 沒有 `exception:write` 403；都沒登入 401。
- [ ] AC-0023-21 拒絕之後沒有變：上面每一個 403、409 之後，例外、`coverage`、發現的處置、歷程、稽核紀錄都和之前一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0023 smc-backend` 的輸出。
