#!/usr/bin/env bash
# smc-docs pre-commit checks. Requires Node.js (npx) and oasdiff.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
shopt -s nullglob
fail=0
contracts=(contracts/openapi/*.yaml)

echo "== 契約檔名（一個部署單位一份）"
for f in contracts/openapi/*.yaml contracts/openapi/*.yml; do
  case ${f##*/} in
    console-api.yaml | portal-api.yaml) ;;
    *) echo "✗ ${f}：契約只能是 console-api.yaml 或 portal-api.yaml，模組用 tag 區分（contracts/AGENTS.md）"; fail=1 ;;
  esac
done

echo "== 契約規則（Spectral）"
if ((${#contracts[@]})); then
  npx --yes @stoplight/spectral-cli@6.17.0 lint --fail-severity=error "${contracts[@]}" || fail=1
fi

echo "== 契約相容性（oasdiff，和 main 的分岔點比對）"
base=$(git merge-base HEAD origin/main 2>/dev/null || git merge-base HEAD main 2>/dev/null || true)
if [[ -n "$base" ]] && ((${#contracts[@]})); then
  if ! command -v oasdiff >/dev/null 2>&1; then
    echo "找不到 oasdiff"; fail=1
  else
    for f in "${contracts[@]}"; do
      git cat-file -e "$base:$f" 2>/dev/null || continue
      if ! oasdiff breaking "$base:$f" "$f" --fail-on ERR --color never; then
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

echo "== 模組清單（domains/README.md 和 .spectral.yaml）"
doc=$(grep -oE '^\| `[a-z-]+`' domains/README.md 2>/dev/null | tr -d '|` ' | sort | xargs)
lint=$(awk '/smc-tag-is-module:/{f=1} f&&/values:/{print; exit}' .spectral.yaml | sed -E 's/.*\[(.*)\].*/\1/' | tr ',' '\n' | tr -d ' ' | sort | xargs)
[[ "$doc" == "$lint" ]] || { echo "不一致：domains/README.md [$doc] / .spectral.yaml [$lint]"; fail=1; }

echo "== 保留位址"
leaks=$(git grep -nIoE --untracked '([0-9]{1,3}\.){3}[0-9]{1,3}' -- . ':!node_modules' ':!.agents' \
  | grep -vE ':(192\.0\.2|198\.51\.100|203\.0\.113)\.[0-9]{1,3}$' \
  | grep -vE ':(0|255)\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' || true)  # 0.x and 255.x are any-address, wildcard and netmask values, not internal hosts (O-10)
[[ -z "$leaks" ]] || { echo "$leaks"; echo "請改用 192.0.2.0/24、198.51.100.0/24、203.0.113.0/24"; fail=1; }

((fail)) && echo "未通過" || echo "全部通過"
exit "$fail"
