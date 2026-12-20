#!/usr/bin/env bash
# Exercise actual pipeline discovery and check the matching agent contracts offline.
set -eu
source "$(dirname "${BASH_SOURCE[0]}")/../scripts/roots.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/beacon-kb.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
ticket=docs/specs/2026-12-18-kb
mkdir -p "$tmp/$ticket" "$tmp/beacon" "$tmp/knowledge/api" "$tmp/home"
cp -R "$BEACON_ROOT/scripts" "$tmp/beacon/"
export HOME="$tmp/home"
unset APPLY_MODELS_SNAPSHOT
cd "$tmp"
printf 'legacy\n' > knowledge/api/_index.md
init() {
  bash "$tmp/beacon/scripts/pipeline/pipeline-init.sh" --ticket "$ticket" "$@" > result || { cat result >&2; exit 1; }
  grep -Fxq ok result
}
expect() {
  grep -Fq -- "$2" "$1" || { echo "Missing '$2' in $1" >&2; exit 1; }
}
init --targets api
expect result 'local-knowledge-index: none'
expect "$ticket/_run/timeline.md" 'KNOWLEDGE_SOURCES:'
test ! -e docs/knowledge
mkdir -p docs/knowledge/api
printf 'revision one\n' > docs/knowledge/api/_index.md
init --resume --targets api web
expect result 'local-knowledge-index: docs/knowledge/api/_index.md (present)'
if grep -Fq 'local-knowledge-index: docs/knowledge/web/' result; then exit 1; fi

# Simulate the incremental writer. Init must rediscover indexes and leave their contents intact.
mkdir -p docs/knowledge/web docs/knowledge/global-kb
printf 'revision two\n' >> docs/knowledge/api/_index.md
printf 'web\n' > docs/knowledge/web/_index.md
printf 'web -> api\n' > docs/knowledge/global-kb/_index.md
cp -R docs/knowledge expected
init --resume --targets api web
expect result "global-knowledge-index: docs/knowledge/global-kb/_index.md (present)"
init --resume --targets api web global-kb
for project in api web global-kb; do
  expect result "local-knowledge-index: docs/knowledge/$project/_index.md (present)"
done
diff -r expected docs/knowledge
expect knowledge/api/_index.md legacy

# KB authors and MCP registration are prompt-driven, so check their shared vocabulary.
cd "$BEACON_ROOT"
for skill in knowledge-base kb-refresh kb-concentrator; do
  expect "skills/$skill/SKILL.md" 'docs/knowledge/'
  expect "skills/$skill/SKILL.md" 'before writing'
done
expect skills/kb-refresh/SKILL.md 'last analyzed hash'
expect skills/kb-concentrator/SKILL.md 'docs/knowledge/global-kb/'
expect agents/prd.md 'docs/knowledge/global-kb/_index.md'
expect agents/prd.md 'docs/knowledge/<project>/_index.md'
for contract in skills/setup-workspace/SKILL.md agents/mcp-issues.md; do
  for field in docs/workspace-tools.md Capability 'Content format' Attachments WORKSPACE.md Method; do
    expect "$contract" "$field"
  done
done
expect skills/setup-workspace/SKILL.md 'Never store credentials'
expect skills/run-pipeline/SKILL.md 'docs/workspace-tools.md'
# Validate tracker sections independently from project-specific wording.
python3 - <<'PY'
from pathlib import Path
import re

for path in (Path('templates/WORKSPACE.md'), Path('../WORKSPACE.md')):
    if not path.is_file():
        raise SystemExit(f"Missing {path}. Follow step 8 in beacon/docs/migration.md.")
    text = re.sub(r'<!--.*?-->', '', path.read_text(), flags=re.S)
    text = re.sub(r'^```.*?^```[ \t]*$', '', text, flags=re.M | re.S)
    for heading in ('Content format', 'Attachment download'):
        if not re.search(r'^### ' + heading + r'[ \t]*$', text, re.M):
            raise SystemExit(f"Missing '### {heading}' in {path}. Follow step 8 in beacon/docs/migration.md.")
    section = re.split(r'^### Attachment download[ \t]*$', text, maxsplit=1, flags=re.M)[1]
    section = re.split(r'^#{1,3} ', section, maxsplit=1, flags=re.M)[0]
    if not re.search(r'^(?:#### Method|\*\*Method\*\*:?)[ \t]*$', section, re.M):
        print(f"WARN: No attachment Method in {path}. See step 8 in beacon/docs/migration.md.")
PY
expect agents/mcp-issues.md 'Ignore a block whose heading starts with **Example**'
echo 'ok: KB discovery, resume and registry contracts'
