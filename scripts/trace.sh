#!/usr/bin/env bash
# Lists, for each AC of a feature, the matching tests in both code repos, as audit traceability.
# Usage: scripts/trace.sh FEAT-0012
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
shopt -s nullglob
feat=${1:?用法：scripts/trace.sh FEAT-0012}

dirs=(specs/"$feat"-*/)
((${#dirs[@]})) || { echo "找不到 specs/$feat-*"; exit 2; }
tickets=("${dirs[0]}"issues/*.md)
((${#tickets[@]})) || { echo "${dirs[0]} 還沒有票"; exit 2; }
acs=$(grep -hoE '^[[:space:]]*- \[[ xX]\] AC-[0-9]{4}-[0-9]{2}' "${tickets[@]}" | grep -oE 'AC-[0-9]{4}-[0-9]{2}' | sort -u)
[[ -n "$acs" ]] || { echo "票中沒有 AC 編號"; exit 2; }

missing=0
for ac in $acs; do
  echo "$ac"
  found=0
  for repo in smc-backend smc-frontend; do
    hits=$(git -C "../$repo" grep -nF "$ac" -- ':(icase)*test*' ':(icase)*spec*' 2>/dev/null || true)
    [[ -n "$hits" ]] && { found=1; printf '%s\n' "$hits" | sed "s#^#  $repo/#"; }
  done
  ((found)) || { echo "  （沒有測試）"; missing=1; }
done
exit "$missing"
