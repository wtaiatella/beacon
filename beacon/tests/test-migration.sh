#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../scripts/roots.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
mkdir -p beacon/scripts knowledge/{api,global-kb} docs/knowledge/global-kb docs/local docs/specs/old
cp "$WORKSPACE_ROOT/.gitignore" .
cp "$BEACON_ROOT/scripts/migrate-data.py" beacon/scripts/
echo existing > docs/specs/old/ticket.md
git add -f docs/specs/old/ticket.md
before=$(git ls-files -s)
echo source > knowledge/api/_index.md
echo legacy > knowledge/global-kb/_index.md
echo conflict > docs/knowledge/global-kb/_index.md
echo logs > docs/local/audit
echo events > docs/usage-events.tsv
echo audit > docs/audit.log
migrate() { python3 beacon/scripts/migrate-data.py "$@"; }
if migrate --apply 2>error; then exit 1; fi
grep -q 'Resolve differences' error
grep -qx conflict docs/knowledge/global-kb/_index.md
test ! -e docs/knowledge/api
cp knowledge/global-kb/_index.md docs/knowledge/global-kb/
migrate | grep -qx '4 files pending'
test ! -e .beacon
migrate --apply
migrate --apply | grep -qx '0 files copied'
cmp knowledge/api/_index.md docs/knowledge/api/_index.md
cmp docs/local/audit .beacon/local/audit
cmp docs/usage-events.tsv .beacon/usage-events.tsv
cmp docs/audit.log .beacon/audit.log
mkdir -p docs/specs/new/{attachments,evidence}
for f in docs/specs/new/{attachments/file,evidence/report} .beacon/usage-events.tsv; do
  touch "$f"
  git check-ignore -q "$f"
done
[[ "$(git ls-files -s)" == "$before" ]]
echo 'migration: ok'
