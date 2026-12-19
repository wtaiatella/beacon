#!/usr/bin/env bash
# Source this file from canonical scripts, regardless of the caller's cwd.
BEACON_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)" || return 1
WORKSPACE_ROOT="$(cd "$BEACON_ROOT/.." && pwd -P)" || return 1
ROOT="$WORKSPACE_ROOT"

# Resolve physical paths before permitting any Git operation with side effects.
beacon_product_root() {
  local dir top
  dir="$(cd "$1" && pwd -P)" || return 1
  [[ "${dir%/*}" == "$WORKSPACE_ROOT" && "$dir" != "$BEACON_ROOT" ]] || return 1
  [[ -e "$dir/.git" ]] || return 1
  top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || return 1
  [[ "$(cd "$top" && pwd -P)" == "$dir" ]] || return 1
  printf '%s\n' "$dir"
}

# Explicit maintenance is available only in the framework's own checkout.
beacon_framework_home() {
  local origin branch
  origin=$(git -C "$WORKSPACE_ROOT" remote get-url origin) || return 1
  case "${origin%.git}" in */beacon|*:beacon) ;; *) return 1 ;; esac
  if git -C "$WORKSPACE_ROOT" remote get-url upstream >/dev/null 2>&1; then return 1; fi
  branch=$(git -C "$WORKSPACE_ROOT" symbolic-ref --short HEAD) || return 1
  case "$branch" in main|master|develop|development|release/*) return 1 ;; esac
  printf '%s\n' "$WORKSPACE_ROOT"
}
