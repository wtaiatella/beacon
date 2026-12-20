#!/usr/bin/env bash
# ROAD-48: Pick a project under WORKSPACE_ROOT, write session.code-workspace, open Cursor.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$(dirname "${BASH_SOURCE[0]}")/../roots.sh"
SM="$ROOT/beacon/scripts/tools/session-memory.sh"
GEN="$ROOT/beacon/scripts/tools/generate-code-workspace.sh"
usage() {
  cat <<'EOF'
Usage: attach-project.sh --ticket <docs/specs/...> [--no-cursor]

Select a direct child Git checkout for the ticket and write _run/attach-target.txt
and _run/session.code-workspace. Use --no-cursor to skip launching Cursor.
EOF
}

# Populated by collect_subdirs (global for Bash 3.2 select menu).
paths=()

collect_subdirs() {
  local base="$1"
  paths=()
  local d
  while IFS= read -r d; do
    if beacon_product_root "$d" >/dev/null; then paths+=("$d"); fi
  done < <(find "$base" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | LC_ALL=C sort)
}

NO_CURSOR=0
TICKET=""
while [ $# -gt 0 ]; do
  case "$1" in
    --ticket)
      [ $# -ge 2 ] || { echo "attach-project: --ticket requires a value" >&2; exit 1; }
      TICKET="$2"
      shift 2
      ;;
    --no-cursor) NO_CURSOR=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "attach-project: unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if [ -z "$TICKET" ]; then
  echo "attach-project: --ticket <docs/specs/...> is required" >&2
  usage >&2
  exit 1
fi
"$SM" --ticket "$TICKET" ensure >/dev/null

collect_subdirs "$WORKSPACE_ROOT"
if [ "${#paths[@]}" -eq 0 ]; then
  echo "attach-project: no product repositories under $WORKSPACE_ROOT" >&2
  exit 1
fi

names=()
for d in "${paths[@]}"; do
  names+=("$(basename "$d")")
done
names+=("Quit")

PS3="Select project (number): "
select choice in "${names[@]}"; do
  [ -n "${choice:-}" ] || continue
  if [ "$choice" = "Quit" ]; then
    echo "Aborted." >&2
    exit 0
  fi
  idx=$((REPLY - 1))
  if [ "$idx" -lt 0 ] || [ "$idx" -ge "${#paths[@]}" ]; then
    echo "Invalid selection." >&2
    continue
  fi
  TARGET_RAW="${paths[$idx]}"
  break
done

TARGET_ROOT="$(beacon_product_root "$TARGET_RAW")" || exit 1
ORCH_ROOT="$ROOT"

session_dir="$ROOT/$TICKET/_run"
out="$session_dir/session.code-workspace"

"$GEN" "$ORCH_ROOT" "$TARGET_ROOT" "$out"
printf '%s\n' "$TARGET_ROOT" >"$session_dir/attach-target.txt"

echo "Wrote: $out" >&2

if [ "$NO_CURSOR" -eq 1 ]; then
  exit 0
fi

if ! command -v cursor >/dev/null 2>&1; then
  echo "attach-project: 'cursor' not on PATH. Open the workspace manually:" >&2
  echo "  cursor $out" >&2
  exit 1
fi

exec cursor "$out"
