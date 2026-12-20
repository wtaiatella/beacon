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

# The manual migration copies beacon/ without adding it to the project index.
mkdir "$tmp/manual"
cd "$tmp/manual"
git init -q
git remote add upstream "$tmp/upstream"
git -C "$tmp/upstream" archive HEAD^ beacon | tar -xf -
echo project > WORKSPACE.md
git add WORKSPACE.md
before=$(git ls-files -s)
mkdir -p .beacon/local beacon/local beacon/models
echo model > beacon/models/cursor.yml
echo old > beacon/local/.model-snapshot
echo current > .beacon/local/.model-snapshot
echo history > beacon/usage-events.tsv
echo legacy > beacon/audit.log
echo current > .beacon/audit.log
manual() { bash "$BEACON_ROOT/scripts/upgrade.sh" --workspace "$tmp/manual" "$@" main; }
manual > "$tmp/log"
grep -q 'Manual installation matches' "$tmp/log"
[[ ! -d .beacon/backups && ! -f beacon/.upgrade-state ]]
echo changed > beacon/retired
if manual --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'beacon/retired' "$tmp/log"
grep -qx changed beacon/retired
echo legacy > beacon/retired
echo custom > beacon/project.txt
if manual --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'beacon/project.txt' "$tmp/log"
mv beacon/project.txt project.txt
cp "$BEACON_ROOT/scripts/upgrade-manual.py" beacon/scripts/
manual > "$tmp/log"
grep -q 'Verified copied updater pair' "$tmp/log"
if bash beacon/scripts/upgrade.sh main > "$tmp/log" 2>&1; then exit 1; fi
echo edit >> beacon/scripts/upgrade-manual.py
if manual --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'upgrade-manual.py' "$tmp/log"
cp "$BEACON_ROOT/scripts/upgrade-manual.py" beacon/scripts/
echo edit >> beacon/retired
if manual --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'beacon/retired' "$tmp/log"
echo legacy > beacon/retired
manual --apply > "$tmp/log"
manual --check > "$tmp/log"
[[ ! -e beacon/retired && "$(git ls-files -s)" == "$before" ]]
grep -qx legacy .beacon/backups/upgrade-*/beacon/retired
grep -qx legacy .beacon/backups/upgrade-*/beacon/audit.log
grep -qx current .beacon/audit.log
grep -qx current .beacon/local/.model-snapshot
grep -qx history .beacon/usage-events.tsv
grep -qx model beacon/models/cursor.yml
grep -qx "commit=$sha" beacon/.upgrade-state
bash beacon/scripts/upgrade.sh --apply main > "$tmp/log"
echo edit >> beacon/AGENTS.md
if manual --apply > "$tmp/log" 2>&1; then exit 1; fi
grep -q 'beacon/AGENTS.md' "$tmp/log"
[[ "$(git ls-files -s)" == "$before" ]]
echo "manual upgrade: ok"
