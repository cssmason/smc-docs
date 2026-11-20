#!/usr/bin/env bash
# Lists, for each AC of a feature, the matching tests in the code repos, as audit traceability.
# Usage: scripts/trace.sh FEAT-0012 [repo ...]
# Without repo names it searches both code repos. Name sibling repos to search only those,
# for example to check one implementation on its own: scripts/trace.sh FEAT-0012 smc-backend
set -euo pipefail
# This repo, wherever the script is called from: a session in a code repo runs ../smc-docs/scripts/trace.sh
cd "$(cd "$(dirname "$0")/.." && pwd)"
shopt -s nullglob
feat=${1:?用法：scripts/trace.sh FEAT-0012 [repo ...]}
shift
if (($#)); then
  for repo in "$@"; do
    [[ $repo =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "repo 名稱只能是同一層資料夾的名稱：$repo"; exit 2; }
    git -C "../$repo" rev-parse --git-dir >/dev/null 2>&1 || { echo "找不到 repo：../$repo"; exit 2; }
  done
else
  set -- smc-backend smc-frontend
fi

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
  for repo in "$@"; do
    # --untracked: a test that is written but not added yet counts, because the implementer runs this before
    # its commit. Ignored files (build output) stay out
    hits=$(git -C "../$repo" grep --untracked -nF "$ac" -- ':(icase)*test*' ':(icase)*spec*' 2>/dev/null || true)
    [[ -n "$hits" ]] && { found=1; printf '%s\n' "$hits" | sed "s#^#  $repo/#"; }
  done
  ((found)) || { echo "  （沒有測試）"; missing=1; }
done
exit "$missing"
