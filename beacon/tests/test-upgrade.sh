#!/usr/bin/env bash
# Simulate a consumer and its upstream entirely offline.
set -euo pipefail
source "$(dirname "$0")/../scripts/roots.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
mkdir "$HOME"
git init -q "$tmp/upstream"
cd "$tmp/upstream"
git symbolic-ref HEAD refs/heads/main
mkdir -p beacon/scripts
cp "$BEACON_ROOT/scripts/"{upgrade,roots}.sh beacon/scripts/
echo legacy > beacon/retired
echo upstream > WORKSPACE.md
echo beacon/.upgrade-state > .gitignore
git add .
git update-ref HEAD "$(git commit-tree -m base "$(git write-tree)")"
git clone -q -o upstream . "$tmp/consumer"
git rm -q beacon/retired
cp -R "$BEACON_ROOT/." beacon/
git add beacon
sha=$(git commit-tree -m update -p HEAD "$(git write-tree)")
git update-ref HEAD "$sha"
cd "$tmp/consumer"
echo legacy > AGENTS.md
echo legacy > CLAUDE.md
echo legacy > CONTRIBUTING.md
echo '/local-app/' >> .gitignore
echo project > WORKSPACE.md
git add WORKSPACE.md
echo local >> WORKSPACE.md
before=$(git ls-files -s WORKSPACE.md)
mkdir -p .cursor docs/specs/local
echo ticket > docs/specs/local/ticket.md
echo '# fixture' > .cursor/.agentic-managed
echo obstacle > .cursor/hooks
upgrade="$PWD/beacon/scripts/upgrade.sh"
check_project() {
  [[ "$(git ls-files -s WORKSPACE.md)" == "$before" ]]
  grep -qx local WORKSPACE.md
  grep -qx ticket docs/specs/local/ticket.md
}
if bash "$upgrade" --check > "$tmp/log" 2>&1; then exit 1; fi
if bash "$upgrade" --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'Applied hash was not updated' "$tmp/log" || { cat "$tmp/log"; exit 1; }
[[ ! -e beacon/.upgrade-state && ! -e beacon/retired ]]
check_project
unlink .cursor/hooks
bash "$upgrade" --apply > "$tmp/log"
bash "$upgrade" --check > "$tmp/log"
grep -qx "commit=$sha" beacon/.upgrade-state
[[ -f .cursor/hooks/beacon/session-init.sh ]]
check_project
cmp CONTRIBUTING.md beacon/CONTRIBUTING.md
grep -qx '/local-app/' .gitignore
for file in AGENTS.md CLAUDE.md CONTRIBUTING.md; do
  grep -qx legacy .beacon/backups/*/"$file"
  if grep -qx legacy "$file"; then exit 1; fi
done
echo team >> AGENTS.md
echo team >> CLAUDE.md
echo custom > CONTRIBUTING.md
bash "$upgrade" --apply > "$tmp/log"
grep -qx team AGENTS.md
grep -qx team CLAUDE.md
cmp CONTRIBUTING.md beacon/CONTRIBUTING.md
grep -qx custom .beacon/backups/*/CONTRIBUTING.md
echo user >> beacon/AGENTS.md
git add beacon/AGENTS.md
if bash "$upgrade" --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'staged framework edits' "$tmp/log"
git show :beacon/AGENTS.md | tail -1 | grep -qx user
check_project
echo "upgrade: ok"
