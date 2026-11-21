# Ubuntu 手動建置（從零開始）

建置包帶不進公司時，照這份文件一步一步做，結果和 `setup-ubuntu.sh` 相同。

- 每一步都寫了「確認」；確認不過就先停下來，照「失敗時」處理。
- 要執行的指令都在 `bash` 區塊裡，**在同一個終端機依序貼上**，因為後面的步驟會用到前面設定的變數。
- 寫成 `sh` 的區塊是「擇一」的替代做法，不必全部執行。
- 環境：Ubuntu 24.04（22.04 以上應該也可以），可以用 `sudo`；能連到 apt、nodejs.org、github.com、opencode.ai、Maven Central 和 npm registry（或透過公司的 proxy）。

## 0. 填寫輸入

先把右邊的預設值改成你的值，再貼上整段。repo 名稱只能用小寫英數和 `-`，三個不能重複。

```bash
export WORKSPACE="${WORKSPACE:-$HOME/work/smc}"                 # 工作區，只放三個 repo
export DOCS_REPO="${DOCS_REPO:-smc-docs}"                       # 需求、契約、術語
export BACKEND_REPO="${BACKEND_REPO:-smc-backend}"              # 後端
export FRONTEND_REPO="${FRONTEND_REPO:-smc-frontend}"           # 前端
export GIT_REMOTE_TEMPLATE="${GIT_REMOTE_TEMPLATE:-}"           # 例：git@gitlab.example.com:team/{repo}.git
export GIT_USER_NAME="${GIT_USER_NAME:-}" GIT_USER_EMAIL="${GIT_USER_EMAIL:-}"
export CI_PLATFORM="${CI_PLATFORM:-none}"                       # gitlab | azure | github | none
export CI_DOCS_REPOSITORY="${CI_DOCS_REPOSITORY:-}"             # GitLab: group/<docs>；Azure: project/<docs>
export SMC_OPENCODE_PROVIDER="${SMC_OPENCODE_PROVIDER:-anthropic}"
export SMC_OPENCODE_MODEL="${SMC_OPENCODE_MODEL:-anthropic/claude-opus-4-8}"
export SMC_IMPLEMENTER_MODEL="${SMC_IMPLEMENTER_MODEL:-anthropic/claude-sonnet-4-6#medium}"
export HTTPS_PROXY="${HTTPS_PROXY:-}" NO_PROXY="${NO_PROXY:-localhost}" CA_BUNDLE="${CA_BUNDLE:-}"
export INSTALL_DOCKER="${INSTALL_DOCKER:-1}"                    # 不能裝 Docker 時改成 0
export RELEASE_TAG="${RELEASE_TAG:-harness-v1.1}" GITHUB_REPO="${GITHUB_REPO:-cssmason/smc-docs}"
SUDO=sudo; [ "$(id -u)" = 0 ] && SUDO=
ARCH=$(dpkg --print-architecture)    # amd64 或 arm64
echo "repo: $DOCS_REPO $BACKEND_REPO $FRONTEND_REPO  工作區: $WORKSPACE  CPU: $ARCH"
```

另外要先在公司的 Git 上建好三個**空的** repo，名稱和上面一樣；不要勾選初始化 README。

## 1. 公司網路（沒有 proxy 和自訂 CA 就照樣貼上，會自動略過）

```bash
mkdir -p ~/.config/smc && : > ~/.config/smc/env.sh
if [ -n "$HTTPS_PROXY" ]; then
  echo "export HTTPS_PROXY='$HTTPS_PROXY' HTTP_PROXY='$HTTPS_PROXY' https_proxy='$HTTPS_PROXY' http_proxy='$HTTPS_PROXY' NO_PROXY='$NO_PROXY' no_proxy='$NO_PROXY'" >> ~/.config/smc/env.sh
  host=$(echo "$HTTPS_PROXY" | sed -E 's#^[a-z]+://##; s#/.*$##; s#:.*$##'); port=$(echo "$HTTPS_PROXY" | sed -nE 's#.*:([0-9]+)/?$#\1#p')
  echo "export JAVA_TOOL_OPTIONS='-Dhttps.proxyHost=$host -Dhttps.proxyPort=${port:-8080} -Dhttp.proxyHost=$host -Dhttp.proxyPort=${port:-8080}'" >> ~/.config/smc/env.sh
  printf 'Acquire::http::Proxy "%s";\nAcquire::https::Proxy "%s";\n' "$HTTPS_PROXY" "$HTTPS_PROXY" | $SUDO tee /etc/apt/apt.conf.d/95smc-proxy >/dev/null
  git config --global http.proxy "$HTTPS_PROXY"
fi
if [ -n "$CA_BUNDLE" ]; then
  $SUDO cp "$CA_BUNDLE" /usr/local/share/ca-certificates/smc-company-ca.crt && $SUDO update-ca-certificates
  echo "export NODE_EXTRA_CA_CERTS=/usr/local/share/ca-certificates/smc-company-ca.crt" >> ~/.config/smc/env.sh
fi
grep -qF '.config/smc/env.sh' ~/.bashrc 2>/dev/null || echo '[ -f "$HOME/.config/smc/env.sh" ] && . "$HOME/.config/smc/env.sh"' >> ~/.bashrc
. ~/.config/smc/env.sh
```

- **確認：** `curl -sI https://registry.npmjs.org | head -1` 要看到 `HTTP/… 200`。
- **失敗時：** 確認 proxy 位址和 CA 檔案是 PEM 格式，請 IT 確認這些網域可以連線。

## 2. 基本套件

```bash
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq
# libatomic1：Node 26 需要，最小化安裝的 Ubuntu 沒有
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git curl ca-certificates gnupg unzip xz-utils perl lsb-release libatomic1
```

## 3. Node.js 26.11.1 和 pnpm

```bash
NODE_VERSION=26.11.1; narch=$([ "$ARCH" = amd64 ] && echo x64 || echo arm64)
tgz="node-v$NODE_VERSION-linux-$narch.tar.xz"; tmp=$(mktemp -d)
curl -fsSL -o "$tmp/$tgz" "https://nodejs.org/dist/v$NODE_VERSION/$tgz"
curl -fsSL -o "$tmp/SHASUMS256.txt" "https://nodejs.org/dist/v$NODE_VERSION/SHASUMS256.txt"
(cd "$tmp" && grep " $tgz\$" SHASUMS256.txt | sha256sum -c -)
$SUDO tar -xJf "$tmp/$tgz" -C /usr/local --strip-components=1 && rm -rf "$tmp"
# Node 25 起不內建 corepack；pnpm 的版本由 frontend 的 packageManager 決定
$SUDO npm install -g corepack@0.36.0 && $SUDO corepack enable
node -v && corepack --version
```

- **確認：** 印出 `v26.11.1` 和 `0.36.0`；checksum 那一行要顯示 `OK`。
- **失敗時：** 出現 `libatomic.so.1` 錯誤，表示第 2 步的 libatomic1 沒有裝到。

## 4. JDK 21（Temurin）

```bash
$SUDO install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://packages.adoptium.net/artifactory/api/gpg/key/public | $SUDO gpg --dearmor --yes -o /etc/apt/keyrings/adoptium.gpg
echo "deb [signed-by=/etc/apt/keyrings/adoptium.gpg] https://packages.adoptium.net/artifactory/deb $(. /etc/os-release && echo "$VERSION_CODENAME") main" | $SUDO tee /etc/apt/sources.list.d/adoptium.list >/dev/null
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq temurin-21-jdk
export JAVA_HOME=$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")
echo "export JAVA_HOME='$JAVA_HOME'" >> ~/.config/smc/env.sh
[ -n "$CA_BUNDLE" ] && $SUDO keytool -importcert -noprompt -cacerts -storepass changeit -alias smc-company-ca -file "$CA_BUNDLE" || true
java -version
```

- **確認：** 看到 `openjdk version "21.…"`。

## 5. Docker Engine（INSTALL_DOCKER=0 時會略過）

```bash
if [ "$INSTALL_DOCKER" = 1 ]; then
  $SUDO install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | $SUDO tee /etc/apt/keyrings/docker.asc >/dev/null
  echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | $SUDO tee /etc/apt/sources.list.d/docker.list >/dev/null
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin
  [ "$(id -u)" = 0 ] || $SUDO usermod -aG docker "$(id -un)"
fi
```

- **確認：** 重新登入後，執行 `docker run --rm hello-world`。
- **不能裝 Docker 時：** 需要 Testcontainers 的測試會失敗，其他不受影響。

## 6. oasdiff 1.33.0

```bash
case $ARCH in
  amd64) OASDIFF_SHA=43a4e328e2d13ba1552d760aa68d2485c75c5621f309f6ff64ae895188345247 ;;
  arm64) OASDIFF_SHA=4ae3c362d6074d919aada2dea82d0ee84366591600384455d0bdc658ddf8f7ae ;;
esac
curl -fsSL -o /tmp/oasdiff.tgz "https://github.com/oasdiff/oasdiff/releases/download/v1.33.0/oasdiff_1.33.0_linux_$ARCH.tar.gz"
echo "$OASDIFF_SHA  /tmp/oasdiff.tgz" | sha256sum -c -
$SUDO tar -xzf /tmp/oasdiff.tgz -C /usr/local/bin oasdiff && rm /tmp/oasdiff.tgz
oasdiff --version
```

## 7. OpenCode 2.0.26

```bash
curl -fsSL https://opencode.ai/v2/install | bash -s -- --version 2.0.26
export PATH="$HOME/.opencode/bin:$PATH"
grep -qF '.opencode/bin' ~/.bashrc || echo 'export PATH="$HOME/.opencode/bin:$PATH"' >> ~/.bashrc
opencode --version
```

- **確認：** 印出 `opencode v2.0.26`。指令一律用 `opencode`，不要用 `opencode2`（D-39）。

## 8. agent-browser（上網查資料用，D-46）

```bash
$SUDO npm install -g agent-browser@0.38.2 && agent-browser --version
```

專用 Chrome 要另外安裝 Google Chrome，**不要登入任何帳號**，需要時才開：

```sh
google-chrome --user-data-dir="$HOME/.local/share/smc-agent-chrome" --remote-debugging-port=9222 --no-first-run &
```

## 9. 取得三個 repo 的內容（不帶 git 歷史）

兩種方式擇一。smc-docs 是 private repo，兩種方式都需要你的 GitHub 帳號有讀取權限。

**A. 下載 release（建議）。** 用瀏覽器到 `https://github.com/cssmason/smc-docs/releases` 下載 `smc-harness-*.tar.gz`，放到 `~/smc-setup/`；或者用 gh（要先 `gh auth login`）：

```bash
mkdir -p ~/smc-setup && cd ~/smc-setup
ls smc-harness-*.tar.gz >/dev/null 2>&1 || gh release download "$RELEASE_TAG" -R "$GITHUB_REPO" -p 'smc-harness-*'
[ -f smc-harness-*.tar.gz.sha256 ] && sha256sum -c smc-harness-*.tar.gz.sha256
tar -xzf smc-harness-*.tar.gz
mkdir -p "$WORKSPACE/$DOCS_REPO" "$WORKSPACE/$BACKEND_REPO" "$WORKSPACE/$FRONTEND_REPO"
tar -xf smc-harness/repos/docs.tar -C "$WORKSPACE/$DOCS_REPO"
tar -xf smc-harness/repos/backend.tar -C "$WORKSPACE/$BACKEND_REPO"
tar -xf smc-harness/repos/frontend.tar -C "$WORKSPACE/$FRONTEND_REPO"
ls "$WORKSPACE"
```

**B. 用 git clone，再匯出成沒有歷史的內容**：

```sh
mkdir -p ~/smc-setup/src && cd ~/smc-setup/src
for r in smc-docs smc-backend smc-frontend; do git clone -q "https://github.com/cssmason/$r.git"; done
mkdir -p "$WORKSPACE/$DOCS_REPO" "$WORKSPACE/$BACKEND_REPO" "$WORKSPACE/$FRONTEND_REPO"
git -C smc-docs archive origin/main | tar -x -C "$WORKSPACE/$DOCS_REPO"
git -C smc-backend archive origin/main | tar -x -C "$WORKSPACE/$BACKEND_REPO"
git -C smc-frontend archive origin/main | tar -x -C "$WORKSPACE/$FRONTEND_REPO"
```

- **確認：** `$WORKSPACE` 底下有三個資料夾，每個都有 `AGENTS.md`，而且**沒有** `.git`。
- 不帶歷史的原因：個人 GitHub 的 commit 紀錄（個人 email、PR 編號）不帶進公司（D-48）。

## 10. 改名

把內容裡的 `smc-docs`、`smc-backend`、`smc-frontend` 換成你的名稱。只換完整的名稱，所以 `io.smc`、`@smc/*`、`SMC_*` 這些程式裡的名稱不會變。同時把 CI 指向的 docs repo 和模型換成你的輸入。

```bash
RENAME="$WORKSPACE/$DOCS_REPO/scripts/harness/rename.sh"
for r in "$DOCS_REPO" "$BACKEND_REPO" "$FRONTEND_REPO"; do bash "$RENAME" "$WORKSPACE/$r"; done
```

- **確認：** 每個 repo 都印出 `✓ … 已改名`。腳本最後會自己檢查有沒有殘留的舊名稱，有的話會列出來並停止。

不用腳本時，對每個 repo 執行以下指令，效果相同。docs repo 裡的 `scripts/harness/rename.sh` 和這份手冊不要改：前者要保留名稱對照表，後者說明的是原始 repo 的位置：

```sh
cd "$WORKSPACE/<repo>"
grep -rIl --exclude-dir=.agents --exclude=skills-lock.json --exclude=pnpm-lock.yaml --exclude=rename.sh --exclude=setup-ubuntu-manual.md -E 'smc-(docs|backend|frontend)|cssmason' . |
  xargs perl -CSD -i -pe '
    s{cssmason/smc-docs}{$ENV{CI_DOCS_REPOSITORY} || "CHANGE-ME/$ENV{DOCS_REPO}"}ge;
    s{(?<![A-Za-z0-9_-])smc-docs(?![A-Za-z0-9_-])}{$ENV{DOCS_REPO}}g;
    s{(?<![A-Za-z0-9_-])smc-backend(?![A-Za-z0-9_-])}{$ENV{BACKEND_REPO}}g;
    s{(?<![A-Za-z0-9_-])smc-frontend(?![A-Za-z0-9_-])}{$ENV{FRONTEND_REPO}}g;
    s{anthropic/claude-sonnet-4-6#medium}{$ENV{SMC_IMPLEMENTER_MODEL}}g'
# 確認：除了 rename.sh 和這份手冊，不應該再找到舊名稱
grep -rInE --exclude-dir=.agents --exclude=skills-lock.json --exclude=pnpm-lock.yaml --exclude=rename.sh --exclude=setup-ubuntu-manual.md '(^|[^A-Za-z0-9_-])smc-(docs|backend|frontend)([^A-Za-z0-9_-]|$)|cssmason' .
```

## 11. CI

CI 只呼叫 repo 裡的 `check.sh`、`verify.sh`（D-37）。依平台放好 pipeline 檔：

```bash
tpl="$WORKSPACE/$DOCS_REPO/scripts/harness/ci"
for pair in "docs:$DOCS_REPO" "backend:$BACKEND_REPO" "frontend:$FRONTEND_REPO"; do
  role=${pair%%:*}; name=${pair#*:}; dir="$WORKSPACE/$name"
  case $CI_PLATFORM in
    gitlab|azure)
      out=$([ "$CI_PLATFORM" = gitlab ] && echo .gitlab-ci.yml || echo azure-pipelines.yml)
      sed -e "s#__SELF_REPO__#$name#g" -e "s#__DOCS_REPO__#$DOCS_REPO#g" \
          -e "s#__CI_DOCS_REPOSITORY__#${CI_DOCS_REPOSITORY:-CHANGE-ME/$DOCS_REPO}#g" "$tpl/$CI_PLATFORM/$role.yml" > "$dir/$out"
      rm -rf "$dir/.github" ;;
    github) ;;
    *) rm -rf "$dir/.github" ;;
  esac
done
ls -a "$WORKSPACE/$BACKEND_REPO" | grep -E 'gitlab-ci|azure-pipelines|^\.github$' || echo "（沒有 CI 檔：CI_PLATFORM=$CI_PLATFORM）"
```

在平台上要設定的權限，見 `setup-ubuntu.md`〈CI〉。

## 12. 建立 git repo 並做初始 commit

順序很重要：

1. 先 commit docs repo。
2. code repo 的 `.docs-ref` 要寫成 docs repo 的 commit。
3. 初始 commit 時，git hook 會實際跑一次檢查（docs 跑 check.sh，code repo 跑 verify.sh quick）。commit 成功，就代表環境可以用。

```bash
git_id=(); [ -n "$GIT_USER_NAME" ] && git_id+=(-c "user.name=$GIT_USER_NAME"); [ -n "$GIT_USER_EMAIL" ] && git_id+=(-c "user.email=$GIT_USER_EMAIL")
import_repo() {
  local dir="$WORKSPACE/$1"
  git -C "$dir" init -q -b main
  git -C "$dir" config core.hooksPath .githooks
  git -C "$dir" add -A
  # harness 檔案只能由人 commit（D-47），這次匯入就是你執行的 commit
  SMC_ALLOW_HARNESS=1 git -C "$dir" ${git_id[@]+"${git_id[@]}"} commit -q -m "chore: import harness-v1"
  [ -n "$GIT_REMOTE_TEMPLATE" ] && git -C "$dir" remote add origin "${GIT_REMOTE_TEMPLATE//\{repo\}/$1}"
  git -C "$dir" log --oneline -1
}
import_repo "$DOCS_REPO"
git -C "$WORKSPACE/$DOCS_REPO" rev-parse HEAD > "$WORKSPACE/$BACKEND_REPO/.docs-ref"
git -C "$WORKSPACE/$DOCS_REPO" rev-parse HEAD > "$WORKSPACE/$FRONTEND_REPO/.docs-ref"
import_repo "$BACKEND_REPO"
(cd "$WORKSPACE/$FRONTEND_REPO" && COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install --frozen-lockfile --reporter=silent)
import_repo "$FRONTEND_REPO"
```

- **確認：** 三個 repo 都印出 `chore: import harness-v1`，而且每個 commit 前都看得到檢查的輸出，最後是「全部通過」或「結果：通過」。
- **失敗時：**
  - 缺少 git 的作者資訊：填 `GIT_USER_NAME`、`GIT_USER_EMAIL`。
  - 下載失敗：檢查網路或 proxy。
  - 要重來：刪掉那個 repo 的 `.git`，從這一步重做。

## 13. OpenCode 全域設定

已經有舊的設定時先備份。API key 不寫進任何檔案，第 15 步由你自己用 `opencode auth login` 輸入。

```bash
cfg=~/.config/opencode; mkdir -p "$cfg"
for f in opencode.json opencode.jsonc cli.json AGENTS.md; do [ -f "$cfg/$f" ] && cp "$cfg/$f" "$cfg/$f.bak-$(date +%Y%m%d%H%M%S)"; done
rm -f "$cfg/opencode.json"
cat > "$cfg/opencode.jsonc" <<EOF
// SMC global OpenCode config (D-38, D-48). No keys: run \`opencode auth login\` yourself.
{
  "\$schema": "https://opencode.ai/config.json",
  "model": "$SMC_OPENCODE_MODEL",
  "update": "notify",
  "share": "disabled",
  "experimental": {
    "policies": [
      { "action": "provider.use", "resource": "*", "effect": "deny" },
      { "action": "provider.use", "resource": "$SMC_OPENCODE_PROVIDER", "effect": "allow" }
    ]
  }
}
EOF
printf '{\n  "session": {\n    "permissions": "prompt"\n  }\n}\n' > "$cfg/cli.json"
cat > "$cfg/AGENTS.md" <<'EOF'
# Global instructions

- Reply to the user in Traditional Chinese (zh-TW). Write code, comments, identifiers, test names, and commit messages in English.
- Ask one question at a time; wait for the answer before asking the next. Always give your recommended answer with each question.
EOF
opencode service restart >/dev/null 2>&1 || true
(cd "$WORKSPACE/$DOCS_REPO" && opencode debug config | grep -c opencode.jsonc)
```

- **確認：** 最後一行印出的數字要大於 0。`cli.json` 一定要是 `prompt`：設成 autoaccept 的話，所有需要確認的 ask 規則都會失效。

## 14. Playwright（`pnpm screenshot` 要用）

```bash
(cd "$WORKSPACE/$FRONTEND_REPO" && pnpm --filter console exec playwright install --with-deps chromium)
```

## 15. 驗證和收尾

```bash
cd "$WORKSPACE/$DOCS_REPO" && scripts/selftest.sh
```

- **確認：** 最後一行是 `✓ …　✗ 0`。沒裝 Docker 的環境，需要 Docker 的項目會失敗，屬於正常。

接下來由你執行：

1. **重新登入一次**，讓 PATH 和 docker 群組生效。
2. 在 docs repo 執行 `opencode auth login`。
3. **推送：** 三個 repo 各自 `git push -u origin main`。
4. **CI：** 設定讀取 docs repo 的權限和 main 的保護（見 `setup-ubuntu.md`〈CI〉），跑一次確認通過。
5. **完整驗證：**
   - 執行 `scripts/selftest.sh --agent`。
   - 跑 Phase 3 的六個任務。
   - 在 smc-backend 開 TUI，確認畫面下方一開始就是 implementer 和它的模型；smc-frontend 按 Tab 切到 implementer 後確認。
