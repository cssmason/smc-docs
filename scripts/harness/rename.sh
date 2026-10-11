#!/usr/bin/env bash
# Renames one extracted repo tree from the harness-v1 names to the names chosen at setup (D-48).
# Usage: rename.sh <dir>   (inputs come from the environment, see setup.env.example)
# Replaces whole tokens only (smc-docs, smc-backend, smc-frontend), so code namespaces such as
# io.smc, @smc/*, SMC_* and x-smc-permission are untouched. Skips vendored skills, lock files, this file
# (its own name table must survive, so a renamed docs repo can rename again) and the manual, which
# describes where the original repos come from.
set -euo pipefail

dir=${1:?usage: rename.sh <dir>}
: "${DOCS_REPO:?}" "${BACKEND_REPO:?}" "${FRONTEND_REPO:?}"
CI_DOCS_REPOSITORY=${CI_DOCS_REPOSITORY:-}
SMC_IMPLEMENTER_MODEL=${SMC_IMPLEMENTER_MODEL:-anthropic/claude-sonnet-4-6#medium}
SMC_OPENCODE_MODEL=${SMC_OPENCODE_MODEL:-anthropic/claude-opus-4-8}
SMC_OPENCODE_PROVIDER=${SMC_OPENCODE_PROVIDER:-anthropic}

# Text files only; vendored skills, lock files and build output keep their content
files() {
  find "$dir" \( -name .git -o -name node_modules -o -name target -o -name build -o -path "$dir/.agents" \) -prune -o \
    -type f ! -name skills-lock.json ! -name pnpm-lock.yaml ! -path '*/scripts/harness/rename.sh' ! -path '*/docs/harness/setup-ubuntu-manual.md' -print |
    while IFS= read -r f; do grep -Iq . "$f" 2>/dev/null && printf '%s\n' "$f"; done
}

export DOCS_REPO BACKEND_REPO FRONTEND_REPO CI_DOCS_REPOSITORY SMC_IMPLEMENTER_MODEL SMC_OPENCODE_MODEL SMC_OPENCODE_PROVIDER
files | while IFS= read -r f; do
  perl -CSD -i -pe '
    BEGIN { %n = ("smc-docs" => $ENV{DOCS_REPO}, "smc-backend" => $ENV{BACKEND_REPO}, "smc-frontend" => $ENV{FRONTEND_REPO}) }
    # The personal GitHub owner never leaves the Mac (D-36)
    s{cssmason/smc-docs}{$ENV{CI_DOCS_REPOSITORY} ne "" ? $ENV{CI_DOCS_REPOSITORY} : "CHANGE-ME/$ENV{DOCS_REPO}"}ge;
    s{(?<![A-Za-z0-9_-])(smc-docs|smc-backend|smc-frontend)(?![A-Za-z0-9_-])}{$n{$1}}g;
    # Model inputs: the implementer agent and the selftest defaults
    s{anthropic/claude-sonnet-4-6#medium}{$ENV{SMC_IMPLEMENTER_MODEL}}g;
    s!^MODEL=\$\{SMC_OPENCODE_MODEL:-[^\}]*\}!MODEL=\${SMC_OPENCODE_MODEL:-$ENV{SMC_OPENCODE_MODEL}}!;
    s!^PROVIDER=\$\{SMC_OPENCODE_PROVIDER:-[^\}]*\}!PROVIDER=\${SMC_OPENCODE_PROVIDER:-$ENV{SMC_OPENCODE_PROVIDER}}!;
  ' "$f"
done

# AGENTS.md describes the implementer model in words; keep it accurate when the model changed
if [[ "$SMC_IMPLEMENTER_MODEL" != "anthropic/claude-sonnet-4-6#medium" && -f "$dir/AGENTS.md" ]]; then
  perl -CSD -i -pe 's{Sonnet 4\.6 medium}{$ENV{SMC_IMPLEMENTER_MODEL}}g' "$dir/AGENTS.md"
fi

# Nothing of the old names may remain (whole tokens; vendored skills and lock files excluded)
old=()
[[ $DOCS_REPO != smc-docs ]] && old+=(smc-docs)
[[ $BACKEND_REPO != smc-backend ]] && old+=(smc-backend)
[[ $FRONTEND_REPO != smc-frontend ]] && old+=(smc-frontend)
pat='cssmason'
((${#old[@]})) && pat="$pat|(^|[^A-Za-z0-9_-])($(IFS='|'; echo "${old[*]}"))([^A-Za-z0-9_-]|\$)"
left=$(files | while IFS= read -r f; do grep -nHE "$pat" "$f" || true; done)
if [[ -n "$left" ]]; then
  echo "✗ 改名後仍有舊名稱：" >&2; echo "$left" | head -20 >&2; exit 1
fi
echo "✓ $(basename "$dir")：已改名（${DOCS_REPO}、${BACKEND_REPO}、${FRONTEND_REPO}）"
