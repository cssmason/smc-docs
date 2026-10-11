# Ubuntu 建置手冊

在公司的 Ubuntu 上重現 macOS 驗證過的 OpenCode 工作流（harness-v1）。harness 都在 repo 裡（D-35），所以 Ubuntu 上不用重建，只要：裝環境、依公司的命名建立 repo、套用 OpenCode 的全域設定、跑檢查。

- 快速版：建置包裡的 `QUICKSTART.md`。
- 不用腳本、從零開始手動建置（建置包帶不進公司、但可以連 GitHub 時）：`setup-ubuntu-manual.md`。
- 建置包也放在 smc-docs 的 GitHub Release（private），用 `gh release download` 或瀏覽器下載。
- 版本：`docs/harness/VERSIONS.md`。

## 建置包

在 macOS 的 smc-docs 執行 `scripts/harness/make-bundle.sh <輸出資料夾>`，產生 `smc-harness-<日期>-<commit>.tar.gz`：

| 內容 | 說明 |
|---|---|
| `repos/{docs,backend,frontend}.tar` | 三個 repo 在 `main` 的內容（`git archive`，沒有歷史；main 必須等於 origin/main，也就是已核准的內容） |
| `setup-ubuntu.sh`、`lib/rename.sh` | 建置腳本和改名工具 |
| `setup.env.example` | 所有輸入，附說明 |
| `ci/gitlab/*.yml`、`ci/azure/*.yml` | CI 範本：只呼叫 `check.sh`、`verify.sh`，code repo 另外取得 docs repo |
| `MANIFEST`、`SHA256SUMS` | 來源 commit 和檔案的 checksum；腳本開始前會先驗證 |

## 執行

```bash
cp setup.env.example setup.env   # 填好輸入
./setup-ubuntu.sh setup.env      # 可以重跑；已完成的步驟會略過
```

參數：
- `--skip-install`：只建 repo 和跑檢查。
- `--skip-global`：不動 `~/.config/opencode`。

### 1. 檢查建置包與輸入

- **做什麼：** 驗證 SHA256SUMS；檢查 repo 名稱只能用小寫英數和 `-`，而且三個不重複；印出摘要。
- **失敗時：** checksum 不符代表建置包損壞，重新複製一次。

### 2. 安裝環境

| 項目 | 做法 | 確認 |
|---|---|---|
| proxy、CA（選用） | 寫進 `~/.config/smc/env.sh`（由 `~/.bashrc` 載入）、apt、git；CA 加入系統、`NODE_EXTRA_CA_CERTS`、JDK 的 cacerts | `curl -I https://registry.npmjs.org` |
| 基本套件 | apt：git、curl、ca-certificates、gnupg、unzip、xz-utils、perl | — |
| Node.js | nodejs.org 的 26.11.1，對照 SHASUMS256 驗證後裝到 `/usr/local` | `node -v` |
| pnpm | `npm i -g corepack@0.36.0` 再 `corepack enable`（Node 25 起不內建 corepack）；版本由 `packageManager` 決定 | 在 frontend 執行 `pnpm -v` |
| JDK 21 | Adoptium 的 apt repo，套件 `temurin-21-jdk` | `java -version` |
| Docker | Docker Engine（官方 apt repo），使用者加入 docker 群組，**重新登入後生效** | `docker run --rm hello-world` |
| oasdiff | GitHub release 的 1.33.0，依 CPU 選 amd64 或 arm64，對照 checksum | `oasdiff --version` |
| OpenCode | `curl -fsSL https://opencode.ai/v2/install \| bash -s -- --version 2.0.26`，裝在 `~/.opencode/bin`；指令一律用 `opencode` | `opencode --version` |
| agent-browser | `npm i -g agent-browser@0.38.2` | `agent-browser --version` |
| Playwright | frontend 裡 `playwright install --with-deps chromium` | `pnpm screenshot` |

- **不能裝 Docker 時：** 設 `INSTALL_DOCKER=0`。需要 Testcontainers 的測試會失敗。
- **上網查資料用的專用 Chrome 不會自動安裝。** 需要時自己裝 Google Chrome，然後執行：
  ```bash
  google-chrome --user-data-dir="$HOME/.local/share/smc-agent-chrome" --remote-debugging-port=9222 --no-first-run &
  ```
  這個 profile 不要登入任何帳號（D-46）。**絕對不要**讓 agent 連日常用、已登入 SSO 的瀏覽器。

### 3. 建立三個 repo

對每個 repo 依序執行：

1. 解開 tar。
2. `lib/rename.sh`：只換完整的 token `smc-docs`、`smc-backend`、`smc-frontend`，也換 CI 指向的 docs repo，以及模型的輸入值。
   - 不碰 `.agents/`、lock 檔和 `rename.sh` 本身。
   - 換完會確認舊名稱沒有殘留。
3. 依 `CI_PLATFORM` 處理 CI：
   - `gitlab`、`azure`：產生 `.gitlab-ci.yml` 或 `azure-pipelines.yml`。
   - `github`：保留 `.github/`。
   - 其他：移除 `.github/`。
4. code repo 的 `.docs-ref` 改成新 docs repo 的初始 commit。
5. `git init -b main`，設定 `core.hooksPath .githooks`。
6. frontend 先執行 `pnpm install`。
7. 做初始 commit。git hook 會實際跑一次 check 或 verify，所以 commit 成功就代表環境可以用。
8. 有填 `GIT_REMOTE_TEMPLATE` 時，設定 origin。**不會推送。**

**失敗時：**
- **git hook 沒過：** 看輸出修正。常見的是網路（Maven、npm 下載）或缺工具。修好後把那個 repo 的資料夾移走，再重跑。
- **已經有同名資料夾：** 腳本不會覆寫。

改名只換 repo 名稱和工作區（D-48）。`io.smc`、`@smc/*`、`SMC_*`、事件前綴 `smc.` 都不變。

### 4. OpenCode 全域設定

- **做什麼：**
  - 產生 `~/.config/opencode/opencode.jsonc`：model、`update: notify`、`share: disabled`、只允許輸入的 provider。
  - 產生 `cli.json`：`session.permissions: prompt`。
  - 產生全域 `AGENTS.md`。
  - 原有的檔案會先備份成 `*.bak-<時間>`；舊的 `opencode.json` 會移除。
  - 最後重啟 OpenCode 的背景服務。
- **確認：** 在 docs repo 執行 `opencode debug config`，看得到這些設定檔。
- **之後要做：** 自己執行 `opencode auth login`。不要 export API key，也不要把 key 寫進任何檔案。

### 5. 驗證

腳本會印出實際版本，對照 VERSIONS.md；然後跑 selftest 第 1 層。之後由你執行：

1. 重新登入。
2. `opencode auth login`。
3. 推送三個 repo。
4. 設定 CI。
5. `scripts/selftest.sh --agent`。
6. 六個流程實測任務。

結果和 macOS 一樣才算完成。

## CI

範本只呼叫 repo 內的腳本（D-37），都還沒在公司的平台上實際跑過，第一次要確認。

- **docs repo：** 需要完整歷史，check.sh 要和 main 的分岔點比對契約；另外要裝 Node 和 oasdiff。
- **code repo：** 要把 docs repo checkout 到 `../<docs>`，並切到 `.docs-ref` 的 commit。
  - **GitLab：** 用 `CI_JOB_TOKEN` clone。到 docs 專案的 Settings → CI/CD → Job token permissions，把兩個 code 專案加進允許清單。
  - **Azure DevOps：** 用 `resources.repositories` 取得 docs repo。pipeline 要有讀取權限：在 Project settings 的 Repositories 設定 Security，或關閉 "Limit job authorization scope"。PR 驗證要在 main 的 branch policy 加 Build validation。
- **main 的保護（T-017）：** 禁止直接推送和 force push，合併前要經過 PR；能開 secret scanning 就開。

## 和 macOS 不同、要注意的地方（TUNING-LOG 中「改 env」「重驗」的項目）

| 紀錄 | 在 Ubuntu 的處理 |
|---|---|
| T-001 | 同樣的大版本；公司電腦多半是 x86_64，腳本依 `dpkg --print-architecture` 選檔 |
| T-002 | Temurin 21 的 apt 套件；`JAVA_HOME` 寫進 `~/.config/smc/env.sh` |
| T-003 | `npm i -g corepack@0.36.0` 再 `corepack enable` |
| T-004 | OpenCode 安裝腳本加 `--version 2.0.26`；安裝腳本本身不驗 checksum，可以另外對照 `npm view @opencode/cli-linux-x64@2.0.26 dist.integrity` |
| T-005 | oasdiff 1.33.0 依架構下載，對照 checksum |
| T-007 | 寫全域設定前先備份並移除舊的 `opencode.json`，套用後重啟服務 |
| T-008 | 檢查 `~/.config/opencode/skills`、`~/.agents/skills`、`~/.claude/skills`；selftest 會列出數量，白名單照樣有效 |
| T-014 | pnpm 12 的 minimumReleaseAge 和 allowBuilds 照樣生效；lockfile 已固定版本，用 `--frozen-lockfile` |
| T-016、T-030 | Playwright 要 `--with-deps`（系統套件），腳本第 5 步處理 |
| T-017 | 公司 Git 平台設定 main 的保護和 secret scanning（見〈CI〉） |
| T-019、T-027、T-032 | 從 tar 解出的 hook 和腳本會保留執行權限；Ubuntu 有 `timeout`；bash 5 搭配 C.UTF-8 不受影響 |
| T-021、T-039、T-040 | 全域的 `opencode.jsonc`、`cli.json`、`AGENTS.md` 由腳本產生，模型和 provider 用輸入值 |
| T-022 | 公司電腦的全域 skill 不同也沒關係，白名單照樣有效；selftest 會檢查 |
| T-029、T-034 | CI 和本機的 code repo 旁邊都要有 docs repo，而且要 fetch 到 `.docs-ref`；CI 範本已經處理 |
| T-033、T-048 | `opencode run --format json`、`--standalone` 可能會卡住，不要用；selftest 第 2 層如果全部逾時，先 `opencode service restart` |
| T-036 | 每次升級 OpenCode 都要重跑第 2 層；公司用 proxy 控制對外連線 |
| T-041 | 在 TUI 用 Tab 切到 implementer，確認畫面顯示的模型；`opencode run --agent` 不會換模型 |
| T-042 | commit-msg hook 用 `perl -CSD` 和 `\p{Han}`，Ubuntu 的 perl 都支援；hook 會在初始 commit 時實際執行 |
| T-043 | agent-browser 用 npm 全域安裝；專用 Chrome 由你自己裝（見第 2 步） |
| T-045 | hook 從 tar 解出後一樣生效；初始 commit 由腳本以 `SMC_ALLOW_HARNESS=1` 代表人執行 |
