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
printf '%s\n' "$clean_out" | grep -q '^default_source: local$'
if printf '%s\n' "$clean_out" | grep -q 'remote HEAD unavailable'; then
  echo "no-origin sync must not claim the remote was unavailable" >&2
  exit 1
fi

# Stale local origin/HEAD must not win over the remote HEAD.
origin="$tmp/origin.git"
work="$tmp/work"
git init --bare -q "$origin"
git init -q "$work"
git -C "$work" config user.email "test@example.com"
git -C "$work" config user.name "test"
echo b >"$work/file.txt"
git -C "$work" add file.txt
git -C "$work" commit -q -m "base"
git -C "$work" branch -M main
git -C "$work" branch development
git -C "$work" remote add origin "$origin"
git -C "$work" push -q origin main development
git --git-dir "$origin" symbolic-ref HEAD refs/heads/main
git -C "$work" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/development
git -C "$work" checkout -q -b fix/stale
stale_out=$(bash "$PP" sync --repo "$work")
printf '%s\n' "$stale_out" | grep -q '^default: main$'
printf '%s\n' "$stale_out" | grep -q '^default_source: remote$'
printf '%s\n' "$stale_out" | grep -q '^result: switched$'
printf '%s\n' "$stale_out" | grep -q '^branch_after: main$'
[ "$(git -C "$work" rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git -C "$work" symbolic-ref --short refs/remotes/origin/HEAD)" = "origin/main" ]

# related refreshes the same pointer and does not checkout.
git -C "$work" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/development
rel_remote=$(bash "$PP" related --repo "$work" --key BG-9)
printf '%s\n' "$rel_remote" | grep -q '^default: main$'
printf '%s\n' "$rel_remote" | grep -q '^default_source: remote$'
[ "$(git -C "$work" rev-parse --abbrev-ref HEAD)" = "main" ]
[ "$(git -C "$work" symbolic-ref --short refs/remotes/origin/HEAD)" = "origin/main" ]

# When the remote cannot be queried, keep the local origin/HEAD and say so.
off="$tmp/offline"
git init -q "$off"
git -C "$off" config user.email "test@example.com"
git -C "$off" config user.name "test"
echo c >"$off/file.txt"
git -C "$off" add file.txt
git -C "$off" commit -q -m "offline"
git -C "$off" branch -M main
git -C "$off" branch development
git -C "$off" update-ref refs/remotes/origin/main HEAD
git -C "$off" update-ref refs/remotes/origin/development HEAD
git -C "$off" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/development
git -C "$off" remote add origin "$tmp/missing.git"
git -C "$off" checkout -q -b fix/offline
off_out=$(bash "$PP" sync --repo "$off")
printf '%s\n' "$off_out" | grep -q '^default: development$'
printf '%s\n' "$off_out" | grep -q '^default_source: local$'
printf '%s\n' "$off_out" | grep -q 'used local origin/HEAD (development)'
printf '%s\n' "$off_out" | grep -q '^branch_after: development$'
[ "$(git -C "$off" rev-parse --abbrev-ref HEAD)" = "development" ]

echo "ok"
