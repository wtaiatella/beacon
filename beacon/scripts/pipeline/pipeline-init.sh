#!/usr/bin/env bash
# run-pipeline §2 Init — ensure <ticket>/_run (unless --resume only checks it), trace anchors,
# apply-models --snapshot, timeline read, optional knowledge-source note (local KB).
# v1: workspace root only; stable stdout section headers (=== ... ===).
# Bash 3.2+ compatible.
set -euo pipefail
trap '' PIPE

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$(dirname "${BASH_SOURCE[0]}")/../roots.sh"
SM="$ROOT/beacon/scripts/tools/session-memory.sh"
AM="$ROOT/beacon/scripts/tools/apply-models.sh"

usage() {
  cat <<'EOF'
Usage: pipeline-init.sh --ticket <docs/specs/...> [--resume] [--targets <dir> ...]

  --ticket     Ticket folder (workspace-relative). Required. Run state is <ticket>/_run/.
  --resume     Do not mint trace anchors; the timeline must already exist.
  --targets    Optional workspace-relative dirs for docs/knowledge/<dir>/_index.md checks (§2).

Hard failures (non-zero): missing ticket, ensure, write-trace-anchors, apply-models --snapshot, or
session-memory write for the optional KNOWLEDGE_SOURCES line.

Stdout: one report with fixed === section headers.

Environment:
  APPLY_MODELS_SNAPSHOT  Snapshot path override (default .beacon/local/.model-snapshot via apply-models).
EOF
}

RESUME=0
TICKET=""
TARGETS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --resume) RESUME=1; shift ;;
    --ticket)
      [ $# -ge 2 ] || { echo "pipeline-init: --ticket requires a value" >&2; exit 1; }
      TICKET="$2"
      shift 2
      ;;
    --slug)
      echo "pipeline-init: --slug is gone; the ticket folder is the run identity" >&2
      exit 1
      ;;
    --targets)
      shift
      while [ $# -gt 0 ] && [ "${1#-}" = "$1" ]; do
        TARGETS+=("$1")
        shift
      done
      ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "pipeline-init: unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ -z "$TICKET" ]; then
  echo "pipeline-init: --ticket <docs/specs/...> is required" >&2
  exit 1
fi

section() {
  # Closed stdout (e.g. cmd | head) must not fail the script under set -e.
  printf '%s\n' "$1" || true
}

section "=== pipeline-init ==="
section "=== flags ==="
if [ "$RESUME" -eq 1 ]; then
  section "resume: yes"
else
  section "resume: no"
fi

cd "$ROOT"

attachment="$TICKET/_run/attach-target.txt"
if [[ -f "$attachment" ]]; then
  target=$(awk 'NF {print; exit}' "$attachment")
  if [[ "$target" != /* ]] || ! beacon_product_root "$target" >/dev/null; then
    echo "Invalid attached repository. Select a direct child with attach-project.sh." >&2
    exit 1
  fi
fi

section "=== run-dir ==="
if [ "$RESUME" -eq 0 ]; then
  RUN_REL="$("$SM" --ticket "$TICKET" ensure)" || exit 1
  section "ensure: ok"
  section "run-dir: $RUN_REL"
else
  if ! "$SM" --ticket "$TICKET" active-path >/dev/null 2>&1; then
    echo "pipeline-init: --resume but $TICKET/_run/timeline.md is missing" >&2
    exit 1
  fi
  section "ensure: skipped (--resume)"
  section "run-dir: $TICKET/_run"
fi

section "=== trace-anchors ==="
if [ "$RESUME" -eq 1 ]; then
  "$SM" --ticket "$TICKET" write-trace-anchors --resume || exit 1
else
  "$SM" --ticket "$TICKET" write-trace-anchors || exit 1
fi
section "write-trace-anchors: ok"
THR=$("$SM" --ticket "$TICKET" trace-hash-root) || exit 1
section "trace-hash-root: $THR"

section "=== model-mode ==="
MSRC=$("$AM" --show-source 2>&1) || exit 1
printf '%s\n' "$MSRC" || true

section "=== apply-models-snapshot ==="
SNAPSHOT_OUT="${APPLY_MODELS_SNAPSHOT:-$ROOT/.beacon/local/.model-snapshot}"
SNAPSHOT_MSG=$("$AM" --snapshot 2>&1) || exit 1
printf '%s\n' "$SNAPSHOT_MSG" || true
section "snapshot-path: $SNAPSHOT_OUT"

section "=== session-memory-read ==="
READ_OUT=$("$SM" --ticket "$TICKET" read 2>&1) || exit 1
LINE_COUNT=$(printf '%s\n' "$READ_OUT" | wc -l | tr -d ' ')
section "session-memory-lines: $LINE_COUNT"
printf '%s\n' "$READ_OUT" | tail -n 80 || true

section "=== knowledge-sources ==="
# Generic pre-plan grounding comes from the flow-discovery agent;
# /kb's local docs/knowledge/<dir>/ tree is the only fallback this check considers.
KB_HIT=0
if [[ -f "$ROOT/docs/knowledge/global-kb/_index.md" ]]; then
  section "global-knowledge-index: docs/knowledge/global-kb/_index.md (present)"
fi
# Bash 3.2 + set -u: "${TARGETS[@]}" is "unbound" when the array is empty — guard the loop.
if [ "${#TARGETS[@]}" -gt 0 ]; then
  for t in "${TARGETS[@]}"; do
    t="${t#/}"
    if [ -f "$ROOT/docs/knowledge/$t/_index.md" ]; then
      KB_HIT=1
      section "local-knowledge-index: docs/knowledge/${t}/_index.md (present)"
    fi
  done
fi
if [ "${#TARGETS[@]}" -eq 0 ]; then
  section "local-knowledge-index: (no --targets; skipped)"
elif [ "$KB_HIT" -eq 0 ]; then
  section "local-knowledge-index: none of the listed targets have docs/knowledge/<dir>/_index.md"
fi

if [ "${#TARGETS[@]}" -gt 0 ] && [ "$KB_HIT" -eq 0 ]; then
  WARN_MSG="KNOWLEDGE_SOURCES: no docs/knowledge/<dir>/_index.md for checked targets — run /kb to build one, or rely on pre-plan flow-discovery for per-ticket grounding instead."
  "$SM" --ticket "$TICKET" write "$WARN_MSG" || exit 1
  section "session-memory-write: KNOWLEDGE_SOURCES (warning line appended)"
elif [ "${#TARGETS[@]}" -eq 0 ]; then
  section "knowledge-warning: not emitted (no --targets to evaluate local KB)"
else
  section "knowledge-warning: not emitted (local KB satisfied)"
fi

section "=== pipeline-init-status ==="
section "ok"

exit 0
