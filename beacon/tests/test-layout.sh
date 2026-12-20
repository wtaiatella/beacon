#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../scripts/roots.sh"
cd "$WORKSPACE_ROOT"
node <<'JS'
const proto = require('./beacon/hooks/lib/hook-protocol.js');
const root = process.cwd();
if (proto.workspaceRootOf({cwd: root + '/beacon/scripts/tools'}) !== root)
  throw Error('wrong root for nested directory');
JS
python3 - "$@" <<'PY'
import argparse
parser = argparse.ArgumentParser()
parser.add_argument("--source", action="store_true", help="Check the Beacon repository's root documents")
args = parser.parse_args()
from pathlib import Path
import re
docs = list(Path('beacon').rglob('*.md'))
if args.source:
    docs.extend([Path('README.md'), Path('CONTRIBUTING.md')])
    if Path('CONTRIBUTING.md').read_bytes() != Path('beacon/CONTRIBUTING.md').read_bytes():
        raise SystemExit('Refresh CONTRIBUTING.md from beacon/CONTRIBUTING.md')
for doc in docs:
    for link in re.findall(r'\]\(([^)#\s]+)', doc.read_text()):
        if ':' not in link and not (doc.parent / link).exists():
            raise SystemExit(f'{doc}: missing {link}')
PY
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git init -q api
mkdir -p beacon docs/specs/test
cp -R "$BEACON_ROOT/scripts" beacon/
ticket=docs/specs/test
printf '1\n' | bash beacon/scripts/tools/attach-project.sh --ticket "$ticket" --no-cursor
grep -Fxq "$(pwd -P)/api" "$ticket/_run/attach-target.txt"
cp "$ticket/_run/timeline.md" original
pwd -P > "$ticket/_run/attach-target.txt"
if bash beacon/scripts/pipeline/pipeline-init.sh --resume --ticket "$ticket" >log 2>&1; then exit 1; fi
grep -q 'Invalid attached repository' log
cmp original "$ticket/_run/timeline.md"
if bash beacon/scripts/pipeline/pipeline-finish.sh --repo . --commit-message test >log 2>&1; then exit 1; fi
grep -q 'direct child' log
test -z "$(git ls-files)"
git symbolic-ref HEAD refs/heads/fixture
git remote add origin "$tmp/beacon.git"
source beacon/scripts/roots.sh
[[ "$(beacon_framework_home)" == "$(pwd -P)" ]]
git remote add upstream "$tmp/another.git"
if beacon_framework_home; then exit 1; fi
echo 'layout: ok'
