#!/usr/bin/env bash
# Builds the SMC OpenCode workflow on Ubuntu from the harness bundle (P4-1, D-48). Safe to run again:
# every step checks first and skips what is already done. No secrets: the user runs `opencode auth login`.
# Usage: ./setup-ubuntu.sh [setup.env] [--skip-install] [--skip-global]
#   --skip-install  only build the repos and run the checks (tools must already be installed)
#   --skip-global   leave ~/.config/opencode untouched
set -euo pipefail

BUNDLE=$(cd "$(dirname "$0")" && pwd)
ENV_FILE=""; SKIP_INSTALL=0; SKIP_GLOBAL=0
for a in "$@"; do
  case $a in
    --skip-install) SKIP_INSTALL=1 ;;
    --skip-global) SKIP_GLOBAL=1 ;;
    *) ENV_FILE=$a ;;
  esac
done
ENV_FILE=${ENV_FILE:-$BUNDLE/setup.env}

# Pinned versions (docs/harness/VERSIONS.md)
NODE_VERSION=26.11.1
COREPACK_VERSION=0.36.0
OPENCODE_VERSION=2.0.26
OASDIFF_VERSION=1.33.0
AGENT_BROWSER_VERSION=0.38.2
oasdiff_sha256() {
  case $1 in
    amd64) echo 43a4e328e2d13ba1552d760aa68d2485c75c5621f309f6ff64ae895188345247 ;;
    arm64) echo 4ae3c362d6074d919aada2dea82d0ee84366591600384455d0bdc658ddf8f7ae ;;
  esac
}

step() { echo; echo "== $*"; }
info() { echo "  $*"; }
die() { echo "✗ $*" >&2; exit 1; }
SUDO=""; [[ $EUID -ne 0 ]] && SUDO="sudo"
TARGET_USER=${SUDO_USER:-$(id -un)}
apt_get() { $SUDO env DEBIAN_FRONTEND=noninteractive apt-get "$@"; }
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }

# ---------------------------------------------------------------------------------------------------
step "1. 檢查建置包與輸入"
[[ -f "$ENV_FILE" ]] || die "找不到 ${ENV_FILE}：先執行 cp setup.env.example setup.env 並填好"
(cd "$BUNDLE" && sha256 -c SHA256SUMS >/dev/null) || die "建置包的 SHA256SUMS 不符，檔案可能損壞或被改過"
info "✓ SHA256SUMS"
# shellcheck disable=SC1090
source "$ENV_FILE"
WORKSPACE=${WORKSPACE/#\~/$HOME}
CI_PLATFORM=${CI_PLATFORM:-none}
for v in DOCS_REPO BACKEND_REPO FRONTEND_REPO; do
  [[ ${!v} =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "${v}=「${!v}」：只能用小寫英數和 -"
done
[[ $DOCS_REPO != "$BACKEND_REPO" && $DOCS_REPO != "$FRONTEND_REPO" && $BACKEND_REPO != "$FRONTEND_REPO" ]] || die "三個 repo 名稱不能重複"
[[ $CI_PLATFORM =~ ^(gitlab|azure|github|none)$ ]] || die "CI_PLATFORM 只能是 gitlab、azure、github、none"
[[ $CI_PLATFORM == none || -n ${CI_DOCS_REPOSITORY:-} ]] || info "! CI_DOCS_REPOSITORY 空白：pipeline 裡會寫成 CHANGE-ME/${DOCS_REPO}，到時候要改"
export DOCS_REPO BACKEND_REPO FRONTEND_REPO CI_DOCS_REPOSITORY SMC_IMPLEMENTER_MODEL SMC_OPENCODE_MODEL SMC_OPENCODE_PROVIDER
cat <<EOF
  工作區      ${WORKSPACE}
  repo        ${DOCS_REPO}、${BACKEND_REPO}、${FRONTEND_REPO}
  remote      ${GIT_REMOTE_TEMPLATE:-（不設定）}
  CI          ${CI_PLATFORM}（docs repo：${CI_DOCS_REPOSITORY:-未填}）
  模型        預設 ${SMC_OPENCODE_MODEL}；implementer ${SMC_IMPLEMENTER_MODEL}；provider ${SMC_OPENCODE_PROVIDER}
  proxy／CA   ${HTTPS_PROXY:-無}／${CA_BUNDLE:-無}
EOF

# ---------------------------------------------------------------------------------------------------
if ((SKIP_INSTALL)); then
  step "2. 安裝環境：略過（--skip-install）"
else
  step "2. 安裝環境"
  . /etc/os-release
  [[ ${ID:-} == ubuntu ]] || die "這支腳本只支援 Ubuntu（目前是 ${ID:-unknown}）"
  ARCH=$(dpkg --print-architecture)   # amd64 | arm64
  [[ $ARCH == amd64 || $ARCH == arm64 ]] || die "不支援的 CPU 架構：$ARCH"

  # Company network first, so every later download goes through the proxy and trusts the CA
  ENV_SH="$HOME/.config/smc/env.sh"; mkdir -p "$(dirname "$ENV_SH")"
  : > "$ENV_SH"
  if [[ -n ${HTTPS_PROXY:-} ]]; then
    proxy_host=$(sed -E 's#^[a-z]+://##; s#/.*$##; s#:.*$##' <<<"$HTTPS_PROXY")
    proxy_port=$(sed -E 's#^[a-z]+://##; s#/.*$##' <<<"$HTTPS_PROXY" | sed -nE 's#.*:([0-9]+)$#\1#p')
    {
      echo "export HTTPS_PROXY='$HTTPS_PROXY' HTTP_PROXY='$HTTPS_PROXY' https_proxy='$HTTPS_PROXY' http_proxy='$HTTPS_PROXY'"
      echo "export NO_PROXY='${NO_PROXY:-}' no_proxy='${NO_PROXY:-}'"
      echo "export JAVA_TOOL_OPTIONS='-Dhttps.proxyHost=$proxy_host -Dhttps.proxyPort=${proxy_port:-8080} -Dhttp.proxyHost=$proxy_host -Dhttp.proxyPort=${proxy_port:-8080}'"
    } >> "$ENV_SH"
    printf 'Acquire::http::Proxy "%s";\nAcquire::https::Proxy "%s";\n' "$HTTPS_PROXY" "$HTTPS_PROXY" | $SUDO tee /etc/apt/apt.conf.d/95smc-proxy >/dev/null
    git config --global http.proxy "$HTTPS_PROXY"
    export HTTPS_PROXY HTTP_PROXY="$HTTPS_PROXY" https_proxy="$HTTPS_PROXY" http_proxy="$HTTPS_PROXY" NO_PROXY="${NO_PROXY:-}"
    info "✓ proxy：$HTTPS_PROXY"
  fi
  if [[ -n ${CA_BUNDLE:-} ]]; then
    [[ -f $CA_BUNDLE ]] || die "找不到 CA_BUNDLE：$CA_BUNDLE"
    $SUDO cp "$CA_BUNDLE" /usr/local/share/ca-certificates/smc-company-ca.crt
    $SUDO update-ca-certificates >/dev/null
    echo "export NODE_EXTRA_CA_CERTS=/usr/local/share/ca-certificates/smc-company-ca.crt" >> "$ENV_SH"
    export NODE_EXTRA_CA_CERTS=/usr/local/share/ca-certificates/smc-company-ca.crt
    info "✓ CA 加入系統（git、curl 使用系統憑證）和 Node；JDK 在下方加入"
  fi
  grep -qF '.config/smc/env.sh' "$HOME/.bashrc" 2>/dev/null || echo '[ -f "$HOME/.config/smc/env.sh" ] && . "$HOME/.config/smc/env.sh"' >> "$HOME/.bashrc"

  apt_get update -qq
  # libatomic1: Node.js 26 needs it and minimal images do not ship it
  apt_get install -y -qq git curl ca-certificates gnupg unzip xz-utils perl lsb-release libatomic1 >/dev/null
  info "✓ apt 基本套件"

  # Node.js: the exact version from nodejs.org, checked against its SHASUMS256.txt
  if [[ "$(node -v 2>/dev/null)" != "v$NODE_VERSION" ]]; then
    narch=$([[ $ARCH == amd64 ]] && echo x64 || echo arm64)
    tgz="node-v$NODE_VERSION-linux-$narch.tar.xz"
    tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/$tgz" "https://nodejs.org/dist/v$NODE_VERSION/$tgz"
    curl -fsSL -o "$tmp/SHASUMS256.txt" "https://nodejs.org/dist/v$NODE_VERSION/SHASUMS256.txt"
    (cd "$tmp" && grep " $tgz\$" SHASUMS256.txt | sha256sum -c --quiet -) || die "Node.js 的 checksum 不符"
    $SUDO tar -xJf "$tmp/$tgz" -C /usr/local --strip-components=1
    rm -rf "$tmp"
  fi
  [[ "$(node -v 2>&1)" == "v$NODE_VERSION" ]] || die "Node.js 沒有正確安裝：$(node -v 2>&1 | head -n1)"
  info "✓ Node.js $(node -v)"
  # Node 25+ no longer bundles corepack (T-003); pnpm comes from packageManager in package.json
  if [[ "$(corepack --version 2>/dev/null)" != "$COREPACK_VERSION" ]]; then
    $SUDO npm install -g --silent "corepack@$COREPACK_VERSION"
  fi
  $SUDO corepack enable
  info "✓ corepack $(corepack --version)"

  # JDK 21 (D-40): Temurin from the Adoptium apt repository
  if ! dpkg -s temurin-21-jdk >/dev/null 2>&1; then
    $SUDO install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://packages.adoptium.net/artifactory/api/gpg/key/public | $SUDO gpg --dearmor --yes -o /etc/apt/keyrings/adoptium.gpg
    echo "deb [signed-by=/etc/apt/keyrings/adoptium.gpg] https://packages.adoptium.net/artifactory/deb ${VERSION_CODENAME} main" | $SUDO tee /etc/apt/sources.list.d/adoptium.list >/dev/null
    apt_get update -qq && apt_get install -y -qq temurin-21-jdk >/dev/null
  fi
  JAVA_HOME=$(dirname "$(dirname "$(readlink -f "$(command -v java)")")"); export JAVA_HOME
  grep -qF 'JAVA_HOME=' "$ENV_SH" || echo "export JAVA_HOME='$JAVA_HOME'" >> "$ENV_SH"
  if [[ -n ${CA_BUNDLE:-} ]] && ! $SUDO keytool -list -cacerts -storepass changeit -alias smc-company-ca >/dev/null 2>&1; then
    $SUDO keytool -importcert -noprompt -cacerts -storepass changeit -alias smc-company-ca -file "$CA_BUNDLE" >/dev/null
  fi
  info "✓ $(java -version 2>&1 | head -n1)"

  # Docker Engine (Testcontainers); the user joins the docker group (takes effect after logging in again)
  if ((${INSTALL_DOCKER:-1})); then
    if ! command -v docker >/dev/null; then
      $SUDO install -m 0755 -d /etc/apt/keyrings
      curl -fsSL https://download.docker.com/linux/ubuntu/gpg | $SUDO tee /etc/apt/keyrings/docker.asc >/dev/null
      echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" | $SUDO tee /etc/apt/sources.list.d/docker.list >/dev/null
      apt_get update -qq && apt_get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin >/dev/null
    fi
    [[ $TARGET_USER == root ]] || id -nG "$TARGET_USER" | grep -qw docker || $SUDO usermod -aG docker "$TARGET_USER"
    info "✓ $(docker --version)（docker 群組：重新登入後生效）"
  else
    info "! 略過 Docker（INSTALL_DOCKER=0）：需要 Testcontainers 的測試會失敗"
  fi

  # oasdiff: the release binary for this CPU, checked against the pinned checksum
  if [[ "$(oasdiff --version 2>/dev/null)" != *"$OASDIFF_VERSION"* ]]; then
    tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/o.tgz" "https://github.com/oasdiff/oasdiff/releases/download/v$OASDIFF_VERSION/oasdiff_${OASDIFF_VERSION}_linux_$ARCH.tar.gz"
    echo "$(oasdiff_sha256 "$ARCH")  $tmp/o.tgz" | sha256sum -c --quiet - || die "oasdiff 的 checksum 不符"
    $SUDO tar -xzf "$tmp/o.tgz" -C /usr/local/bin oasdiff
    rm -rf "$tmp"
  fi
  info "✓ $(oasdiff --version)"

  # OpenCode (D-39): the official install script with a pinned version; the command is always `opencode`
  export PATH="$HOME/.opencode/bin:$PATH"
  if [[ "$(opencode --version 2>/dev/null)" != *"$OPENCODE_VERSION"* ]]; then
    curl -fsSL https://opencode.ai/v2/install | bash -s -- --version "$OPENCODE_VERSION"
  fi
  grep -qF '.opencode/bin' "$HOME/.bashrc" || echo 'export PATH="$HOME/.opencode/bin:$PATH"' >> "$HOME/.bashrc"
  info "✓ $(opencode --version)"

  if ((${INSTALL_AGENT_BROWSER:-1})); then
    [[ "$(agent-browser --version 2>/dev/null)" == *"$AGENT_BROWSER_VERSION"* ]] || $SUDO npm install -g --silent "agent-browser@$AGENT_BROWSER_VERSION"
    info "✓ $(agent-browser --version)（專用 Chrome 見手冊）"
  fi
fi

# ---------------------------------------------------------------------------------------------------
step "3. 建立三個 repo（${WORKSPACE}）"
export PATH="$HOME/.opencode/bin:$PATH"
mkdir -p "$WORKSPACE"
git_id=()
[[ -n ${GIT_USER_NAME:-} ]] && git_id+=(-c "user.name=$GIT_USER_NAME")
[[ -n ${GIT_USER_EMAIL:-} ]] && git_id+=(-c "user.email=$GIT_USER_EMAIL")
git ${git_id[@]+"${git_id[@]}"} var GIT_AUTHOR_IDENT >/dev/null 2>&1 || die "沒有 git 的作者資訊：在 setup.env 填 GIT_USER_NAME、GIT_USER_EMAIL，或先設定 git config --global"

# role:name:archive:ci-template
repos=("docs:$DOCS_REPO:docs.tar:docs" "backend:$BACKEND_REPO:backend.tar:backend" "frontend:$FRONTEND_REPO:frontend.tar:frontend")
docs_dir="$WORKSPACE/$DOCS_REPO"
for entry in "${repos[@]}"; do
  IFS=: read -r role name archive tpl <<<"$entry"
  dir="$WORKSPACE/$name"
  if [[ -d $dir/.git ]]; then info "• $name 已存在，略過（不覆寫既有的 repo）"; continue; fi
  [[ -e $dir ]] && die "$dir 已存在但不是 git repo，先移走再重跑"
  mkdir -p "$dir"
  tar -xf "$BUNDLE/repos/$archive" -C "$dir"
  bash "$BUNDLE/lib/rename.sh" "$dir" | sed 's/^/  /'

  # CI: GitHub Actions only stay for github; other platforms get a thin pipeline that calls the repo scripts
  case $CI_PLATFORM in
    github) ;;
    gitlab | azure)
      out=$([[ $CI_PLATFORM == gitlab ]] && echo .gitlab-ci.yml || echo azure-pipelines.yml)
      sed -e "s#__SELF_REPO__#$name#g" -e "s#__DOCS_REPO__#$DOCS_REPO#g" \
          -e "s#__CI_DOCS_REPOSITORY__#${CI_DOCS_REPOSITORY:-CHANGE-ME/$DOCS_REPO}#g" \
          "$BUNDLE/ci/$CI_PLATFORM/$tpl.yml" > "$dir/$out"
      rm -rf "$dir/.github" ;;
    none) rm -rf "$dir/.github" ;;
  esac

  # Code repos pin the docs repo by commit (D-11): point .docs-ref at the new docs repo's import commit
  if [[ $role != docs ]]; then
    git -C "$docs_dir" rev-parse HEAD > "$dir/.docs-ref"
  fi

  git -C "$dir" init -q -b main
  git -C "$dir" config core.hooksPath .githooks
  if [[ $role == frontend ]]; then
    info "pnpm install（${name}）"
    (cd "$dir" && COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install --frozen-lockfile --reporter=silent)
  fi
  git -C "$dir" add -A
  # Harness files are committed by a person (D-47); this import is that person's commit, and the hooks run
  info "初始 commit（${name}；git hook 會執行檢查）"
  SMC_ALLOW_HARNESS=1 git -C "$dir" ${git_id[@]+"${git_id[@]}"} commit -q -m "chore: import harness-v1

Imported from the SMC harness bundle ($(cat "$BUNDLE/MANIFEST" | tr '\n' ' '))." \
    || die "$name 的初始 commit 沒有通過 git hook，看上方的輸出"
  if [[ -n ${GIT_REMOTE_TEMPLATE:-} ]]; then
    git -C "$dir" remote add origin "${GIT_REMOTE_TEMPLATE//\{repo\}/$name}"
  fi
  info "✓ ${name}：$(git -C "$dir" log --oneline -1)"
done

# ---------------------------------------------------------------------------------------------------
if ((SKIP_GLOBAL)); then
  step "4. OpenCode 全域設定：略過（--skip-global）"
else
  step "4. OpenCode 全域設定（~/.config/opencode）"
  cfg="$HOME/.config/opencode"; mkdir -p "$cfg"
  stamp=$(date +%Y%m%d%H%M%S)
  for f in opencode.json opencode.jsonc cli.json AGENTS.md; do
    [[ -f $cfg/$f ]] && cp "$cfg/$f" "$cfg/$f.bak-$stamp" && info "備份 $f → $f.bak-$stamp"
  done
  rm -f "$cfg/opencode.json"   # an old opencode.json would sit next to the new .jsonc (T-007)
  cat > "$cfg/opencode.jsonc" <<EOF
// SMC global OpenCode config (D-38, D-48). No keys: run \`opencode auth login\` yourself.
{
  "\$schema": "https://opencode.ai/config.json",
  // Default model. Changing it means rerunning selftest --agent and the workflow evals.
  "model": "$SMC_OPENCODE_MODEL",
  // Notify only; the version stays pinned (VERSIONS.md).
  "update": "notify",
  "share": "disabled",
  // Content only goes to this provider.
  "experimental": {
    "policies": [
      { "action": "provider.use", "resource": "*", "effect": "deny" },
      { "action": "provider.use", "resource": "$SMC_OPENCODE_PROVIDER", "effect": "allow" }
    ]
  }
}
EOF
  # autoaccept would silently approve every ask rule
  printf '{\n  "session": {\n    "permissions": "prompt"\n  }\n}\n' > "$cfg/cli.json"
  cat > "$cfg/AGENTS.md" <<'EOF'
# Global instructions

- Reply to the user in Traditional Chinese (zh-TW). Write code, comments, identifiers, test names, and commit messages in English.
- Ask one question at a time; wait for the answer before asking the next. Always give your recommended answer with each question.
EOF
  info "✓ opencode.jsonc、cli.json、AGENTS.md"
  opencode service restart >/dev/null 2>&1 || true   # the background service keeps the old config otherwise (T-007)
fi

# ---------------------------------------------------------------------------------------------------
if ((!SKIP_INSTALL)) && ((${INSTALL_PLAYWRIGHT:-1})); then
  step "5. Playwright（pnpm screenshot 用）"
  (cd "$WORKSPACE/$FRONTEND_REPO" && pnpm --filter console exec playwright install --with-deps chromium >/dev/null) \
    && info "✓ Chromium 和系統套件" || info "! Playwright 安裝失敗：pnpm screenshot 無法使用，其他不受影響"
fi

step "6. 驗證"
echo "  實際版本（對照 ${DOCS_REPO}/docs/harness/VERSIONS.md）："
printf '    %-12s %s\n' node "$(node -v 2>&1)" pnpm "$(cd "$WORKSPACE/$FRONTEND_REPO" && pnpm -v 2>&1)" \
  java "$(java -version 2>&1 | head -n1)" oasdiff "$(oasdiff --version 2>&1)" opencode "$(opencode --version 2>&1)" \
  docker "$(docker --version 2>/dev/null || echo '未安裝')"
echo
(cd "$docs_dir" && scripts/selftest.sh) || selftest_failed=1

cat <<EOF

== 接下來（由你執行）
  1. 重新登入一次（docker 群組、PATH 生效），再到 ${docs_dir} 執行：opencode auth login
  2. 推送三個 repo：在每個 repo 執行 git push -u origin main（remote：${GIT_REMOTE_TEMPLATE:-還沒設定}）
  3. CI：${CI_PLATFORM}；照手冊設定讀取 ${DOCS_REPO} 的權限，跑一次確認通過
  4. 在 ${docs_dir} 執行 scripts/selftest.sh --agent，再跑 Phase 3 的六個任務
EOF
exit "${selftest_failed:-0}"
