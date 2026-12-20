#!/usr/bin/env bash
# Exercise local storage in an isolated workspace from an unrelated cwd.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../scripts/roots.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
ticket=docs/specs/example
tools="$tmp/beacon/scripts/tools"
mkdir -p "$tools" "$tmp/$ticket" "$tmp/.cursor/hooks/beacon"
cp "$BEACON_ROOT/scripts/roots.sh" "$tools/.."
cp "$BEACON_ROOT/scripts/tools/"{session-memory,metrics}.sh "$tools/"
cp -R "$BEACON_ROOT/hooks/lib" "$BEACON_ROOT/hooks/audit-log.sh" "$tmp/.cursor/hooks/beacon/"
cp "$WORKSPACE_ROOT/.gitignore" "$tmp/"
git -C "$tmp" init -q
cd /
memory() { bash "$tools/session-memory.sh" --ticket "$ticket" "$@"; }
memory read >/dev/null
memory phase-security-path 1 >/dev/null
[[ ! -d "$tmp/$ticket/_run" ]]
memory write 'DECISION: base abc123'
memory ensure >/dev/null
memory read | grep -q abc123
[[ "$(find "$tmp/$ticket" -type d | wc -l)" -eq 2 ]]
mkdir "$tmp/$ticket/attachments"
echo sample >"$tmp/$ticket/attachments/file.txt"
git -C "$tmp" check-ignore -q "$ticket/attachments/file.txt"
touch "$tmp/$ticket/"{_state,context}.json
if memory write unsafe 2>/dev/null; then exit 1; fi

unset CLAUDE_PROJECT_DIR HOOK_ROOT
echo '{"session_id":"sample"}' | bash "$tmp/.cursor/hooks/beacon/audit-log.sh" >/dev/null
grep -q sample "$tmp/.beacon/audit.log"
git -C "$tmp" check-ignore -q .beacon/audit.log
{
  printf 'session_id\ttokens_in\ttokens_out\tnotes\n'
  printf 'private-run\t3\t4\tprivate-note\nprivate-run\t5\t\tother\nother-run\t99\t99\tother\n'
} > "$tmp/.beacon/usage-events.tsv"
bash "$tools/metrics.sh" export private-run private-case private-project |
  python3 -c 'import json,sys
summary=json.load(sys.stdin)
assert "private" not in json.dumps(summary)
assert summary["tokens_in"] == 8 and summary["tokens_out"] is None and summary["events"] == 2
assert all(len(summary[k]) == 64 for k in ("run", "scenario", "project"))'
if bash "$tools/metrics.sh" export missing case project 2>/dev/null; then exit 1; fi
echo ok
