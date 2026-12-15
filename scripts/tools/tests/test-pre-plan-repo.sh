#!/usr/bin/env bash
# Tests for pre-plan-repo.sh: clean checkout of the default branch, dirty refusal, related search.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
PP="$ROOT/scripts/tools/pre-plan-repo.sh"
bash "$PP" --help | grep -q -- 'sync'

tmp=$(mktemp -d "${TMPDIR:-/tmp}/pre-plan-repo-test.XXXXXX")
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT

git -C "$tmp" init -q
git -C "$tmp" config user.email "test@example.com"
git -C "$tmp" config user.name "test"
echo a >"$tmp/file.txt"
git -C "$tmp" add file.txt
git -C "$tmp" commit -q -m "init"
git -C "$tmp" branch -M main
git -C "$tmp" update-ref refs/remotes/origin/main HEAD
git -C "$tmp" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main

git -C "$tmp" checkout -q -b fix/BG-9
echo feature >"$tmp/file.txt"
git -C "$tmp" add file.txt
git -C "$tmp" commit -q -m "BG-9 adjust the total"

# Dirty tree stays put.
echo dirty >>"$tmp/file.txt"
dirty_out=$(bash "$PP" sync --repo "$tmp")
printf '%s\n' "$dirty_out" | grep -q '^result: dirty$'
printf '%s\n' "$dirty_out" | grep -q '^branch_after: fix/BG-9$'
[ "$(git -C "$tmp" rev-parse --abbrev-ref HEAD)" = "fix/BG-9" ]

# Clean tree checks out the default branch. No origin remote, so no pull.
git -C "$tmp" checkout -q -- file.txt
clean_out=$(bash "$PP" sync --repo "$tmp")
printf '%s\n' "$clean_out" | grep -q '^result: switched$'
printf '%s\n' "$clean_out" | grep -q '^default: main$'
printf '%s\n' "$clean_out" | grep -q '^branch_after: main$'
[ "$(git -C "$tmp" rev-parse --abbrev-ref HEAD)" = "main" ]

# Already on the default branch.
again_out=$(bash "$PP" sync --repo "$tmp")
printf '%s\n' "$again_out" | grep -q '^result: already-current$'

# Related search sees the key on the feature branch and knows it is not in main.
rel_out=$(bash "$PP" related --repo "$tmp" --key BG-9)
printf '%s\n' "$rel_out" | grep -q 'BG-9 adjust the total'
printf '%s\n' "$rel_out" | grep -q 'fix/BG-9'
printf '%s\n' "$rel_out" | grep -q '^merged: no$'

echo "ok"
