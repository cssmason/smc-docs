#!/usr/bin/env bash
# Builds the harness bundle that setup-ubuntu.sh installs from (P4-1, D-48). Run in smc-docs on a machine
# that has the three repos side by side:  scripts/harness/make-bundle.sh <output dir> [ref, default main]
# Each repo is exported with git archive (no history, D-48); the ref must equal origin/<ref>, i.e. approved.
set -euo pipefail

DOCS=$(git rev-parse --show-toplevel)
ROOT=$(dirname "$DOCS")
out=${1:?usage: make-bundle.sh <output dir> [ref]}
ref=${2:-main}
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
b="$stage/smc-harness"
mkdir -p "$b/repos" "$b/lib" "$b/ci"
: > "$b/MANIFEST"
for pair in docs:smc-docs backend:smc-backend frontend:smc-frontend; do
  role=${pair%%:*}; repo=${pair#*:}; d="$ROOT/$repo"
  git -C "$d" fetch -q origin 2>/dev/null || true
  sha=$(git -C "$d" rev-parse "$ref")
  # SMC_BUNDLE_LOCAL=1 skips this check, only for testing the bundle before the PR is merged
  if [[ ${SMC_BUNDLE_LOCAL:-} != 1 && $sha != "$(git -C "$d" rev-parse "origin/$ref" 2>/dev/null)" ]]; then
    echo "✗ ${repo} 的 ${ref} 和 origin/${ref} 不同：先同步，只打包已核准的內容"; exit 1
  fi
  git -C "$d" archive --format=tar "$sha" > "$b/repos/$role.tar"
  echo "$role $repo ${sha:0:12}" >> "$b/MANIFEST"
done
show() { git -C "$DOCS" show "$ref:$1"; }
show scripts/harness/setup-ubuntu.sh > "$b/setup-ubuntu.sh"
show scripts/harness/setup.env.example > "$b/setup.env.example"
show scripts/harness/QUICKSTART.md > "$b/QUICKSTART.md"
show scripts/harness/rename.sh > "$b/lib/rename.sh"
show docs/harness/VERSIONS.md > "$b/VERSIONS.md"
show docs/harness/setup-ubuntu.md > "$b/setup-ubuntu.md"
show docs/harness/setup-ubuntu-manual.md > "$b/setup-ubuntu-manual.md"
for p in gitlab azure; do
  mkdir -p "$b/ci/$p"
  for t in docs backend frontend; do show "scripts/harness/ci/$p/$t.yml" > "$b/ci/$p/$t.yml"; done
done
chmod +x "$b/setup-ubuntu.sh" "$b/lib/rename.sh"
(cd "$b" && find . -type f ! -name SHA256SUMS | sort | sed 's#^\./##' | while IFS= read -r f; do sha256 "$f"; done > SHA256SUMS)

mkdir -p "$out"
name="smc-harness-$(date +%Y%m%d)-$(git -C "$DOCS" rev-parse --short "$ref").tar.gz"
tar -czf "$out/$name" -C "$stage" smc-harness
echo "✓ $out/$name"
sed 's/^/  /' "$b/MANIFEST"
