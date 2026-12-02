#!/usr/bin/env bash
# smc-docs pre-commit checks. Requires Node.js (npm) and oasdiff.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
shopt -s nullglob
fail=0
contracts=(contracts/openapi/*.yaml)

# Spectral comes from tools/spectral/package-lock.json. The lock pins every package of its dependency tree with an
# integrity hash; `npm ci` refuses anything that differs and --ignore-scripts keeps install scripts from running.
# Installed once per lock into a cache outside the repo, so clones and worktrees share it. spectral_home prints the
# folder it is in, installing it first when it is not there yet.
spectral_home() {
  local src=tools/spectral key dir tmp
  key=$(git hash-object "$src/package-lock.json") || return 1
  dir="${XDG_CACHE_HOME:-$HOME/.cache}/smc-docs/spectral-${key:0:16}"
  if [[ ! -x "$dir/node_modules/.bin/spectral" ]]; then
    tmp="$dir.tmp.$$"
    rm -rf "$tmp" && mkdir -p "$tmp" && cp "$src/package.json" "$src/package-lock.json" "$tmp/" || return 1
    if ! npm ci --prefix "$tmp" --ignore-scripts --no-audit --no-fund >&2; then
      rm -rf "$tmp"; echo "✗ 安裝 Spectral 失敗（npm ci，依 $src/package-lock.json）" >&2; return 1
    fi
    mv "$tmp" "$dir" 2>/dev/null || rm -rf "$tmp"   # another run got there first: use its copy
  fi
  echo "$dir"
}
spectral() {
  local dir
  dir=$(spectral_home) || return 1
  "$dir/node_modules/.bin/spectral" "$@"
}

# What the rules of opencode.jsonc answer when Claude Code asks: a change to the rules or to the hook that opens a
# hole fails here
echo "== 權限規則（Claude Code 透過 hook 套用 opencode.jsonc）"
node .claude/hooks/permissions.test.mjs || fail=1

echo "== 契約檔名（一個部署單位一份）"
for f in contracts/openapi/*.yaml contracts/openapi/*.yml; do
  case ${f##*/} in
    console-api.yaml | portal-api.yaml) ;;
    *) echo "✗ ${f}：契約只能是 console-api.yaml 或 portal-api.yaml，模組用 tag 區分（contracts/AGENTS.md）"; fail=1 ;;
  esac
done

echo "== 契約規則（Spectral）"
if ((${#contracts[@]})); then
  spectral lint --fail-severity=error "${contracts[@]}" || fail=1
fi

# A warning of oasdiff stops the commit like an error does (--fail-on WARN). Its warnings are the changes it cannot
# judge, and two of them break a client here for certain: a property dropped from a request (the body is closed,
# API-45) and a query parameter dropped from a list (the query takes only what the contract lists, API-38). A screen
# that still sends either is refused. Those are the last step of API-61: a person lets them through
echo "== 契約相容性（oasdiff，和 main 的分岔點比對）"
base=$(git merge-base HEAD origin/main 2>/dev/null || git merge-base HEAD main 2>/dev/null || true)
if [[ -n "$base" ]] && ((${#contracts[@]})); then
  if ! command -v oasdiff >/dev/null 2>&1; then
    echo "找不到 oasdiff"; fail=1
  else
    for f in "${contracts[@]}"; do
      git cat-file -e "$base:$f" 2>/dev/null || continue
      if ! oasdiff breaking "$base:$f" "$f" --fail-on WARN --color never; then
        [[ "${SMC_ALLOW_BREAKING:-}" == 1 ]] && echo "不相容的變更已由 SMC_ALLOW_BREAKING=1 放行" || fail=1
      fi
    done
  fi
fi

echo "== AC 編號"
for dir in specs/FEAT-*/; do
  tickets=("$dir"issues/*.md)
  ((${#tickets[@]})) || continue
  num=$(basename "$dir" | cut -c6-9)
  ids=$(grep -hoE '^[[:space:]]*- \[[ xX]\] AC-[0-9]{4}-[0-9]{2}' "${tickets[@]}" | grep -oE 'AC-[0-9]{4}-[0-9]{2}' || true)
  wrong=$(printf '%s\n' "$ids" | grep -vE "^(AC-$num-|$)" || true)
  dup=$(printf '%s\n' "$ids" | sort | uniq -d)
  [[ -n "$wrong" ]] && { echo "${dir}：功能號不符：$wrong"; fail=1; }
  [[ -n "$dup" ]] && { echo "${dir}：AC 編號重複：$dup"; fail=1; }
done

# A ticket says in words which tickets it waits for. A name that is gone, or two tickets that wait for each other,
# is caught here; the rounds the tickets can be done in are kept in specs/ORDER.md, which has to be up to date.
# The same script holds every exit condition of a milestone to a criterion that says it verifies it
echo "== 票等的票、里程碑的出場條件（Blocked by、驗收條件上的記號、specs/ORDER.md）"
node scripts/check-tickets.mjs || fail=1

# An error code is written in three places: the contract names the codes an operation answers with, a table of a
# spec defines each code with its status or its pointer, and an acceptance criterion names the code it tests. A
# code one of them does not have is caught here; the list of them all is kept in contracts/CODES.md (API-28)
echo "== 錯誤碼（契約、規格的表、票、contracts/CODES.md）"
node scripts/check-codes.mjs || fail=1

# A spec lists its operations with their method, path and permission. The backend authorizes by the permission of
# the contract, so a spec that says another one describes something that will not be built
echo "== 規格列的操作（方法、路徑、權限和契約一樣）"
node scripts/check-operations.mjs || fail=1

echo "== 模組清單（domains/README.md 和 .spectral.yaml）"
doc=$(grep -oE '^\| `[a-z-]+`' domains/README.md 2>/dev/null | tr -d '|` ' | sort | xargs)
lint=$(awk '/smc-tag-is-module:/{f=1} f&&/values:/{print; exit}' .spectral.yaml | sed -E 's/.*\[(.*)\].*/\1/' | tr ',' '\n' | tr -d ' ' | sort | xargs)
[[ "$doc" == "$lint" ]] || { echo "不一致：domains/README.md [$doc] / .spectral.yaml [$lint]"; fail=1; }

echo "== ASVS 對照表（security/asvs-l3.md）"
node scripts/check-asvs.mjs || fail=1

# One code for a kind of entity, wherever it is named: the audit trail, the read events, the events (MODEL-Q13)
echo "== 種類代碼（domains/entity-kinds.md）"
node scripts/check-kinds.mjs || fail=1

# A number on the overview opens the list it was counted from: a count operation takes the conditions of its list,
# and the kinds of widget are kept in one list (DASH-Q03). The script reads the contract with the YAML parser that
# comes with the pinned Spectral tree, so it adds no dependency of its own
echo "== 筆數操作和小工具（x-smc-count-of、domains/widgets.md）"
if ((${#contracts[@]})); then
  if home=$(spectral_home); then SMC_YAML="$home/node_modules/@stoplight/yaml" node scripts/check-counts.mjs || fail=1; else fail=1; fi
fi

# The roadmap, the feature list, the modules and the component pages cite each other by number: a number that is
# gone, planned twice or out of order is caught here, not in a meeting
echo "== 路線圖與元件頁（product/、domains/、docs/architecture.md）"
node scripts/book.mjs --check || fail=1

echo "== 保留位址"
leaks=$(git grep -nIoE --untracked '([0-9]{1,3}\.){3}[0-9]{1,3}' -- . ':!node_modules' ':!.agents' \
  | grep -vE ':(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]{1,3}$' \
  | grep -vE ':(0|255)\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' || true)  # 0.x and 255.x are any-address, wildcard and netmask values, not internal hosts (O-10)
[[ -z "$leaks" ]] || { echo "$leaks"; echo "請改用 192.0.2.0/24、198.51.100.0/24、203.0.113.0/24"; fail=1; }
# A network that starts in a reserved block and is wider than /24 covers addresses that are not reserved: a /23
# takes in the /24 after it as well. An agent found one in a ticket that this check had passed
wide=$(git grep -nIoE --untracked '(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]{1,3}/([0-9]|1[0-9]|2[0-3])([^0-9]|$)' -- . ':!node_modules' ':!.agents' || true)
[[ -z "$wide" ]] || { echo "$wide"; echo "網段要整個落在保留網段裡：遮罩不能比 /24 短（要測「包住既有網段」，把既有的那個設成 /25 以下）"; fail=1; }

((fail)) && echo "未通過" || echo "全部通過"
exit "$fail"
