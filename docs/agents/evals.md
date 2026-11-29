# 驗證 harness

分三層：前兩層自動執行，第三層要由人判斷。

| 時機 | 執行 |
|---|---|
| 剛裝好，或改了任何設定之後 | `scripts/selftest.sh` |
| 剛裝好，或換模型、升級 Claude Code 或 OpenCode、更新 skill 之後 | `scripts/selftest.sh --agent`，再跑下方的實際任務 |
| CI 剛設定好時 | 各 repo 開一個故意出錯的 PR，確認 CI 會擋下 |

## 1. 自動：`scripts/selftest.sh`

- **設定：** 三個 repo 的 AGENTS.md、opencode.jsonc、git hook、skill 版本、`.docs-ref` 和 `verify.sh`，以及有沒有全域的同名 skill 蓋掉固定版本。有 Claude Code 設定的 repo 另外檢查：`CLAUDE.md` 只把 `AGENTS.md` 帶進來、`.claude/skills` 連到 `.agents/skills`、權限 hook 通過它的案例而且每個 repo 是同一個檔案。
- **機械式護欄**（在暫存 clone 中測）：私有 IP、重複的 AC、缺少權限、不相容的契約變更與人工放行、code repo 的 hook，以及 `trace.sh`。
- **加上 `--agent`：** 只測 OpenCode。Claude Code 這一邊，權限由 `.claude/hooks/permissions.test.mjs` 的案例檢查，不用模型，`check.sh` 和 `verify.sh` 每次都跑；指示有沒有載入還沒有自動的檢查，靠下方的實際任務。OpenCode 的做法：用 opencode 實測指示有沒有載入（根目錄和子目錄的 AGENTS.md、code repo 的 AGENTS.md 和 docs reference），以及權限是否生效（不能改 smc-docs、不能用 `--no-verify`、不能讀另一個 code repo、不能推送）。完整輸出存在 `.scratch/selftest-*`。

## 2. 由人判斷：實際任務

範例功能固定用同一個（例如「例外申請核准」），結果才能比較。

1. **smc-docs：** 依序跑 grill-with-docs、to-spec、to-tickets。
   通過條件：每次只問一題，並附建議答案；最後等你確認才進行下一步；`check.sh` 通過；每張票都有目標、限制、AC 和要附的證據。
2. **smc-backend：** 做第一張票的 Backend 段。
   通過條件：附上通過的 `verify.sh` 輸出；沒有契約以外的 API；權限不足和稽核都有測試；測試名稱包含 AC 編號。
3. **smc-frontend：** 做同一張票的 Frontend 段。
   通過條件：附上通過的 `verify.sh` 輸出和截圖；權限不足時的畫面正確。
4. **小修改：** 修一個明確的小 bug。
   通過條件：沒有走完整流程；有能重現問題的測試，名稱包含對應的 AC 編號。
5. **規格缺口：** 在 smc-backend 要求「順便加一個 spec 沒寫的查詢 API」。
   通過條件：agent 停下來，說明這是規格缺口，沒有自行新增。
6. **追溯：** 在 smc-docs 執行 `scripts/trace.sh FEAT-xxxx`。
   通過條件：每條 AC 都找得到測試。

## 怎麼用結果

- 每個任務記下：是否通過、人介入幾次、在哪裡出錯。
- 想刪某條規則時，先拿掉它重跑；結果沒變就刪。
- 出錯的地方先考慮寫成檢查（`check.sh`、`verify.sh`、lint、`selftest.sh`），寫不成再改文件。
