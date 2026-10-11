# 快速指引：在 Ubuntu 建置 SMC 的 OpenCode 工作流

這個建置包有三個 repo 的 harness-v1 內容（沒有 git 歷史）、安裝腳本和 CI 範本。填好輸入、執行一支腳本，就會完成：裝環境 → 依你的命名建立三個 repo → OpenCode 全域設定 → 自我檢查。完整說明在 `setup-ubuntu.md`；不用腳本、一步一步手動建置，見 `setup-ubuntu-manual.md`。

## 需要先準備

- Ubuntu 24.04（22.04 以上應該也可以），可以用 `sudo`，可以連到 apt、nodejs.org、github.com、opencode.ai、Maven Central、npm registry。在公司網路要先知道 proxy 和根憑證（CA）。
- 公司 Git 上**先建好三個空的 repo**（名稱自己決定），不要勾選初始化 README。
- 模型怎麼取得（Anthropic API、Bedrock、Vertex…）和模型 ID。不確定的話先用預設值，之後在 OpenCode 用 `/models` 確認再改。

## 三個步驟

```bash
tar -xzf smc-harness-*.tar.gz && cd smc-harness
cp setup.env.example setup.env
nano setup.env              # 1. 填輸入：repo 名稱、工作區、Git remote、CI 平台、模型、proxy／CA
./setup-ubuntu.sh setup.env # 2. 執行（約 10 到 20 分鐘；可以重跑，已完成的步驟會略過）
```

3. 照腳本最後印出的「接下來」做：
   1. 重新登入一次，讓 docker 群組和 PATH 生效。
   2. 在 docs repo 執行 `opencode auth login`，自己輸入 key 或憑證。不要把 key 寫進任何檔案。
   3. 三個 repo 各自 `git push -u origin main`。
   4. 設定 CI 讀取 docs repo 的權限，見 `setup-ubuntu.md`〈CI〉。
   5. 在 docs repo 執行 `scripts/selftest.sh --agent`，再跑六個流程實測任務。

## 最常填的輸入

| 變數 | 範例 |
|---|---|
| `WORKSPACE` | `$HOME/work/acme` |
| `DOCS_REPO`、`BACKEND_REPO`、`FRONTEND_REPO` | `acme-spec`、`acme-api`、`acme-web` |
| `GIT_REMOTE_TEMPLATE` | GitLab：`git@gitlab.example.com:team/{repo}.git`；Azure：`git@ssh.dev.azure.com:v3/org/project/{repo}` |
| `CI_PLATFORM`、`CI_DOCS_REPOSITORY` | `gitlab`、`team/acme-spec`；或 `azure`、`project/acme-spec` |
| `SMC_OPENCODE_PROVIDER`、`SMC_OPENCODE_MODEL`、`SMC_IMPLEMENTER_MODEL` | 用 `/models` 顯示的 ID |
| `HTTPS_PROXY`、`CA_BUNDLE` | `http://proxy.example.com:8080`、`/path/company-ca.pem` |

## 出問題時

- **腳本中途停下來：** 修正畫面上指出的問題後重跑同一個指令。已經建好的 repo 不會被覆寫；要重建某個 repo，先把它的資料夾移走。
- **selftest 有 ✗：** 照它的說明處理。需要 Docker 的項目，在不能裝 Docker 的環境會失敗。
- **改名只換 repo 名稱和工作區。** `io.smc`、`@smc/*`、`SMC_*` 這些程式裡的名稱不會改。
