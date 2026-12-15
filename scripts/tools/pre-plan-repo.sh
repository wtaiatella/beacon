#!/usr/bin/env bash
# Pre-plan git helper for scope repos. One invocation, no chained shell.
#   sync    — fetch, refresh the remote HEAD, then checkout that branch when the tree is clean.
#   related — read-only search of branches and commits by issue key.
#              Also refreshes origin/HEAD so "default:" is not a stale local symref.
#              Does not fetch branch tips and does not checkout.
# Never creates a git worktree. Never rebases. Never stashes.
# Bash 3.2+ compatible.
set -euo pipefail
trap '' PIPE

usage() {
  cat <<'EOF'
Usage:
  pre-plan-repo.sh sync --repo <path>
  pre-plan-repo.sh related --repo <path> --key <KEY> [--key <KEY> ...]

sync prints one block. result is one of:
  already-current | updated | switched | dirty | switch-failed | pull-failed | fetch-failed
A dirty tree is left on its current branch. Checkout uses the existing working tree only.

related does not fetch branch tips and does not checkout. It does query origin
HEAD (and updates the local origin/HEAD symref) so default: matches the remote.
If that query fails, default: is the local origin/HEAD and default_note says so.
EOF
}

die() {
  echo "pre-plan-repo: $*" >&2
  exit 1
}

REPO=""
KEYS=()
CMD="${1:-}"
if [ -z "$CMD" ] || [ "$CMD" = "-h" ] || [ "$CMD" = "--help" ]; then
  usage
  if [ -z "$CMD" ]; then
    exit 1
  fi
  exit 0
fi
shift || true

while [ $# -gt 0 ]; do
  case "$1" in
    --repo)
      [ $# -ge 2 ] || die "--repo requires a value"
      REPO="$2"
      shift 2
      ;;
    --key)
      [ $# -ge 2 ] || die "--key requires a value"
      KEYS+=("$2")
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown argument: $1"
      ;;
  esac
done

[ -n "$REPO" ] || die "--repo is required"
[ -d "$REPO" ] || die "--repo path is not a directory: $REPO"
REPO="$(cd "$REPO" && pwd -P)"
git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a git working tree: $REPO"

LOCAL_DEFAULT_HOW=""
LOCAL_DEFAULT_NAME=""
REMOTE_DEFAULT_NAME=""
DEFAULT_NAME=""
DEFAULT_SOURCE=""
DEFAULT_NOTE=""

# Local guess only. Sets LOCAL_DEFAULT_NAME and LOCAL_DEFAULT_HOW (origin-head|candidate).
local_default_branch() {
  local ref candidate
  LOCAL_DEFAULT_HOW=""
  LOCAL_DEFAULT_NAME=""
  ref="$(git -C "$REPO" symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [ -n "$ref" ]; then
    LOCAL_DEFAULT_HOW="origin-head"
    LOCAL_DEFAULT_NAME="${ref#refs/remotes/origin/}"
    return 0
  fi
  for candidate in main master develop development; do
    if git -C "$REPO" show-ref --verify --quiet "refs/remotes/origin/$candidate" \
      || git -C "$REPO" show-ref --verify --quiet "refs/heads/$candidate"; then
      LOCAL_DEFAULT_HOW="candidate"
      LOCAL_DEFAULT_NAME="$candidate"
      return 0
    fi
  done
  return 1
}

# Ask the remote which branch HEAD is. Updates refs/remotes/origin/HEAD when it can.
# Sets REMOTE_DEFAULT_NAME. Returns 1 when the remote does not answer.
remote_default_branch() {
  local line name
  REMOTE_DEFAULT_NAME=""
  if git -C "$REPO" remote set-head origin -a >/dev/null 2>&1; then
    name="$(git -C "$REPO" symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null || true)"
    name="${name#refs/remotes/origin/}"
    if [ -n "$name" ]; then
      REMOTE_DEFAULT_NAME="$name"
      return 0
    fi
  fi
  line="$(git -C "$REPO" ls-remote --symref origin HEAD 2>/dev/null | awk '/^ref:/{print $2; exit}' || true)"
  case "$line" in
    refs/heads/*)
      name="${line#refs/heads/}"
      if git -C "$REPO" show-ref --verify --quiet "refs/remotes/origin/$name"; then
        git -C "$REPO" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$name" >/dev/null 2>&1 || true
      fi
      REMOTE_DEFAULT_NAME="$name"
      return 0
      ;;
  esac
  return 1
}

local_fallback_note() {
  local name="$1" why="$2"
  if [ "$LOCAL_DEFAULT_HOW" = "candidate" ]; then
    printf '%s\n' "${why}; used local branch ${name}"
  else
    printf '%s\n' "${why}; used local origin/HEAD (${name})"
  fi
}

# $1: remote (query the server), offline (network already failed), local-only (no origin).
# Sets DEFAULT_NAME, DEFAULT_SOURCE (remote|local|unknown), DEFAULT_NOTE.
resolve_default() {
  local allow_remote="$1"
  DEFAULT_NAME=""
  DEFAULT_SOURCE="unknown"
  DEFAULT_NOTE=""
  if [ "$allow_remote" = "remote" ]; then
    if remote_default_branch; then
      DEFAULT_NAME="$REMOTE_DEFAULT_NAME"
      DEFAULT_SOURCE="remote"
      return 0
    fi
    if local_default_branch; then
      DEFAULT_NAME="$LOCAL_DEFAULT_NAME"
      DEFAULT_SOURCE="local"
      DEFAULT_NOTE="$(local_fallback_note "$LOCAL_DEFAULT_NAME" "remote HEAD query failed")"
      return 0
    fi
    return 1
  fi
  if local_default_branch; then
    DEFAULT_NAME="$LOCAL_DEFAULT_NAME"
    DEFAULT_SOURCE="local"
    if [ "$allow_remote" = "offline" ]; then
      DEFAULT_NOTE="$(local_fallback_note "$LOCAL_DEFAULT_NAME" "remote HEAD unavailable")"
    fi
    return 0
  fi
  return 1
}

current_branch() {
  git -C "$REPO" rev-parse --abbrev-ref HEAD
}

is_dirty() {
  [ -n "$(git -C "$REPO" status --porcelain)" ]
}

emit_sync() {
  printf '%s\n' "=== pre-plan-sync ==="
  printf '%s\n' "repo: $REPO"
  printf '%s\n' "branch_before: $1"
  printf '%s\n' "default: $2"
  printf '%s\n' "default_source: ${DEFAULT_SOURCE:-unknown}"
  printf '%s\n' "result: $3"
  printf '%s\n' "branch_after: $4"
  printf '%s\n' "detail: $5"
}

cmd_sync() {
  local before default_name after result detail fetch_note allow_remote note_prefix
  before="$(current_branch)"

  fetch_note="ok"
  allow_remote="local-only"
  if git -C "$REPO" remote get-url origin >/dev/null 2>&1; then
    if ! git -C "$REPO" fetch origin >/dev/null 2>&1; then
      fetch_note="fetch failed; remote-tracking refs were not updated"
      allow_remote="offline"
    else
      allow_remote="remote"
    fi
  else
    fetch_note="no origin remote; used local refs"
  fi

  # Fetch does not move origin/HEAD. Query the remote after it, and only then
  # fall back to the local symref. A stale origin/HEAD must not choose the branch.
  if ! resolve_default "$allow_remote"; then
    emit_sync "$before" "unknown" "fetch-failed" "$before" "could not resolve the default branch from the remote HEAD or a local origin/HEAD, main, master, develop, or development branch. ${fetch_note}"
    exit 0
  fi
  default_name="$DEFAULT_NAME"
  note_prefix=""
  if [ -n "$DEFAULT_NOTE" ]; then
    note_prefix="${DEFAULT_NOTE}. "
  fi

  if is_dirty; then
    emit_sync "$before" "$default_name" "dirty" "$before" "${note_prefix}uncommitted changes; not switched. ${fetch_note}"
    exit 0
  fi

  after="$before"
  if [ "$before" != "$default_name" ]; then
    if git -C "$REPO" show-ref --verify --quiet "refs/heads/$default_name"; then
      if ! git -C "$REPO" checkout "$default_name" >/dev/null 2>&1; then
        emit_sync "$before" "$default_name" "switch-failed" "$before" "${note_prefix}checkout of $default_name failed. ${fetch_note}"
        exit 0
      fi
    elif git -C "$REPO" show-ref --verify --quiet "refs/remotes/origin/$default_name"; then
      if ! git -C "$REPO" checkout --track "origin/$default_name" >/dev/null 2>&1; then
        emit_sync "$before" "$default_name" "switch-failed" "$before" "${note_prefix}checkout --track origin/$default_name failed. ${fetch_note}"
        exit 0
      fi
    else
      emit_sync "$before" "$default_name" "switch-failed" "$before" "${note_prefix}no local or origin/$default_name branch to check out. ${fetch_note}"
      exit 0
    fi
    after="$(current_branch)"
  fi

  if git -C "$REPO" remote get-url origin >/dev/null 2>&1 && [ "$fetch_note" = "ok" ]; then
    if ! git -C "$REPO" pull --ff-only origin "$default_name" >/dev/null 2>&1; then
      emit_sync "$before" "$default_name" "pull-failed" "$after" "${note_prefix}on $default_name but fast-forward failed; not rebased"
      exit 0
    fi
    if [ "$before" != "$default_name" ]; then
      result="switched"
      detail="${note_prefix}checked out $default_name and fast-forwarded"
    else
      # pull --ff-only exits 0 both when it moved and when already up to date.
      result="updated"
      detail="${note_prefix}on $default_name; fast-forward pull finished"
    fi
  else
    if [ "$before" != "$default_name" ]; then
      result="switched"
      detail="${note_prefix}checked out $default_name. ${fetch_note}"
    else
      result="already-current"
      detail="${note_prefix}already on $default_name. ${fetch_note}"
    fi
  fi
  emit_sync "$before" "$default_name" "$result" "$after" "$detail"
}

valid_key() {
  printf '%s' "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]*$'
}

cmd_related() {
  local default_name key log_out branches branch tip merged allow_remote
  allow_remote="local-only"
  if git -C "$REPO" remote get-url origin >/dev/null 2>&1; then
    allow_remote="remote"
  fi
  if ! resolve_default "$allow_remote"; then
    default_name="HEAD"
    DEFAULT_SOURCE="unknown"
  else
    default_name="$DEFAULT_NAME"
  fi
  printf '%s\n' "=== pre-plan-related ==="
  printf '%s\n' "repo: $REPO"
  printf '%s\n' "default: $default_name"
  printf '%s\n' "default_source: ${DEFAULT_SOURCE:-unknown}"
  if [ -n "$DEFAULT_NOTE" ]; then
    printf '%s\n' "default_note: $DEFAULT_NOTE"
  fi
  if [ "${#KEYS[@]}" -eq 0 ]; then
    printf '%s\n' "keys: none"
    exit 0
  fi
  for key in "${KEYS[@]}"; do
    valid_key "$key" || die "key must be a ticket key, got: $key"
    printf '%s\n' "--- key: $key ---"
    log_out="$(git -C "$REPO" log --all --oneline -i --grep="$key" -n 15 2>/dev/null || true)"
    if [ -n "$log_out" ]; then
      printf '%s\n' "commits:"
      printf '%s\n' "$log_out"
    else
      printf '%s\n' "commits: none"
    fi
    branches="$(git -C "$REPO" branch -a 2>/dev/null | sed 's/^[* ]*//' | grep -i -- "$key" | grep -v 'HEAD ->' || true)"
    if [ -z "$branches" ]; then
      printf '%s\n' "branches: none"
      continue
    fi
    printf '%s\n' "branches:"
    printf '%s\n' "$branches"
    printf '%s\n' "$branches" | while IFS= read -r branch; do
      [ -n "$branch" ] || continue
      tip="$branch"
      case "$tip" in
        remotes/origin/*) tip="origin/${tip#remotes/origin/}" ;;
        remotes/*) tip="${tip#remotes/}" ;;
      esac
      merged="unknown"
      if git -C "$REPO" rev-parse --verify --quiet "$tip" >/dev/null 2>&1 \
        && git -C "$REPO" rev-parse --verify --quiet "origin/$default_name" >/dev/null 2>&1; then
        if git -C "$REPO" merge-base --is-ancestor "$tip" "origin/$default_name" >/dev/null 2>&1; then
          merged="yes"
        else
          merged="no"
        fi
      fi
      printf '%s\n' "branch: $tip"
      printf '%s\n' "merged: $merged"
      if [ "$merged" = "no" ] && git -C "$REPO" rev-parse --verify --quiet "origin/$default_name" >/dev/null 2>&1; then
        printf '%s\n' "stat:"
        git -C "$REPO" diff --stat "origin/$default_name...$tip" 2>/dev/null | head -n 40 || true
      fi
    done
  done
}

case "$CMD" in
  sync) cmd_sync ;;
  related) cmd_related ;;
  *)
    usage >&2
    exit 1
    ;;
esac
