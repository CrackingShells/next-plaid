#!/usr/bin/env bash
# Rebuild cs/integration from origin/main plus the branches in cs-pending.txt.
# Fork-only tooling: never merged into a feature branch, never opened upstream.
#
# Usage: scripts/cs-integrate.sh [--dry-run]
# Env:   CS_INTEGRATION_WORKTREE  worktree used for the build (default: ../next-plaid-integration)
set -euo pipefail

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

pending_file="scripts/cs-pending.txt"
integration_branch="cs/integration"
remote="fork"
dry_run=0
[[ "${1:-}" == "--dry-run" ]] && dry_run=1

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

git fetch origin --quiet
git fetch "$remote" --quiet

[[ -z "$(git status --porcelain)" ]] || die "working tree not clean"
[[ -f "$pending_file" ]] || die "missing $pending_file"
branches=()
while IFS= read -r line; do
  branches+=("$line")
done < <(grep -vE '^[[:space:]]*(#|$)' "$pending_file")
[[ ${#branches[@]} -gt 0 ]] || die "pending list is empty"

refs=()
for b in "${branches[@]}"; do
  if git rev-parse --verify --quiet "origin/$b" >/dev/null; then
    refs+=("origin/$b")
  elif git rev-parse --verify --quiet "fork/$b" >/dev/null; then
    refs+=("fork/$b")
  else
    die "branch $b not found on origin or fork"
  fi
done

base_version=$(git show origin/main:Cargo.toml \
  | awk '/^\[workspace\.package\]/{f=1;next} /^\[/{f=0} f && /^version[[:space:]]*=/{gsub(/[" ]/,""); sub(/^version=/,""); print; exit}')
[[ -n "$base_version" ]] || die "cannot read workspace version from origin/main"
last=$(git tag -l "cs-${base_version}-*" | sed 's/.*-//' | sort -n | tail -1)
n=$(( ${last:-0} + 1 ))
version="${base_version}+cs.${n}"
tag="cs-${base_version}-${n}"

say "base:     origin/main ${base_version}"
say "pending:  ${branches[*]}"
say "version:  ${version}"
say "tag:      ${tag}"

if (( dry_run )); then
  say "dry run: no worktree change, no push"
  exit 0
fi

wt=${CS_INTEGRATION_WORKTREE:-$(dirname "$repo_root")/next-plaid-integration}
if [[ ! -e "$wt/.git" ]]; then
  say "creating worktree $wt"
  git worktree add --detach "$wt" origin/main
fi
cd "$wt"
git switch -C "$integration_branch" origin/main

for i in "${!branches[@]}"; do
  b=${branches[$i]}
  say "merge:    ${refs[$i]}"
  if ! git merge --no-ff --no-edit -m "integrate: $b" "${refs[$i]}"; then
    git merge --abort || true
    die "merge conflict in $b; resolve or drop it and rerun"
  fi
done

python3 - "$version" <<'PY'
import re, sys
version = sys.argv[1]
p = "Cargo.toml"
s = open(p).read()
s2, count = re.subn(r'(?m)^(version\s*=\s*")[^"]+(")$', rf'\g<1>{version}\g<2>', s, count=1)
if count != 1:
    sys.exit("could not bump the workspace version")
open(p, "w").write(s2)
PY
cargo update -w --offline >/dev/null 2>&1 || cargo update -w >/dev/null

git add Cargo.toml Cargo.lock
git commit -m "chore(fork): set the fork version $version" \
  -m "Co-Authored-By: GitHub Copilot (lead) <lead@models.cracking-shells.invalid>"
git tag -f "$tag"

git push --force-with-lease "$remote" "$integration_branch"
git push "$remote" "refs/tags/$tag"

say "done: $integration_branch at $version, tag $tag"
say "install: cargo install --locked --force --git https://github.com/CrackingShells/next-plaid --branch $integration_branch colgrep"
