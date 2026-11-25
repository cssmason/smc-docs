# harness-v1 的版本

harness-v1 建置與驗證（Phase 3，2026-10-11）時實際使用的版本。三個 repo 的 `harness-v1` tag 對應這份清單。

升級任何一項（OpenCode、模型、skill、執行環境、檢查工具）之後，都要重跑 `scripts/selftest.sh --agent` 和六個流程實測任務，結果不變才算完成。

## 平台

| 項目 | 版本 |
|---|---|
| macOS | 26.3.1（arm64） |
| git | 2.56.0 |
| Docker 執行環境 | Docker Desktop 4.52.0（CLI 29.0.1） |

## OpenCode 與模型

| 項目 | 版本或設定 |
|---|---|
| OpenCode | 2.0.26，指令名稱 `opencode` |
| provider | anthropic（API key；全域 policy 只允許 anthropic） |
| 預設模型（build、plan） | `anthropic/claude-opus-4-8`（不送 effort，API 預設 high） |
| implementer agent（code repo） | `anthropic/claude-sonnet-4-6#medium` |

## skills

| 項目 | 來源與版本 |
|---|---|
| skills CLI | `skills@1.7.1`，一律 `-a opencode` 安裝 |
| Matt 的 skills（每個 repo 8 個） | `mattpocock/skills` `6fd947921b935b7e1e69293a200400f0fdd5c15f` |
| git-commit | `github/awesome-copilot` `e24be77e6f203409cf99ab7d5a67e1540cb386d3` |
| agent-browser（skill） | `vercel-labs/agent-browser` `021d9255e543d2f1ab66b87f338d85c3d7a910be` |
| agent-browser（CLI，npm 全域） | 0.38.2 |

實際內容以各 repo 的 `skills-lock.json` 為準。

## 執行環境

| 項目 | 版本 |
|---|---|
| Node.js | 26.11.1 |
| pnpm | 12.10.1（版本寫在 smc-frontend 的 `packageManager`） |
| JDK | Temurin 21.0.12（第 1 次修訂、build 1；`java -version` 的完整版本號是四段數字，寫在這裡會被保留位址檢查當成 IP） |
| Maven | 3.9.16（smc-backend 的 wrapper，sha256 釘選） |

後端和前端的框架版本寫在各 repo 的 `pom.xml`、`package.json`（和 `pnpm-lock.yaml`）。

## 檢查工具

| 項目 | 版本 |
|---|---|
| Spectral CLI | 6.17.0。整棵相依樹（242 個套件）連同雜湊鎖在 `tools/spectral/package-lock.json`，`scripts/check.sh` 用 `npm ci --ignore-scripts` 安裝到 repo 以外的快取 |
| oasdiff | 1.33.0 |
