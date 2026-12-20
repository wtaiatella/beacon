#!/usr/bin/env bash
# Upgrade the framework source from the upstream remote, then reinstall IDE copies.
# Requires a git remote named "upstream" (a consumer workspace).
#
# This does not merge the upstream branch and does not stash the worktree. Install
# trees (.cursor, .claude, .agents, plugins) and project skills outside beacon/
# are left to the installer. Only the framework source paths below are updated.
# A local backup/pre-upgrade-* branch guards a failed reinstall. A successful
# --apply deletes those branches.
#
# "Up to date" is the commit hash recorded in beacon/.upgrade-state after the
# last successful --apply, compared with upstream/<branch> (main by default).
# It is not a count of commits missing from this branch's history.
#
# An optional branch name applies an upstream branch other than main, for
# trying framework changes before they merge. Run --apply without a branch to
# go back to main.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/roots.sh"
UPDATER_DIR="$BEACON_ROOT/scripts"
if [[ "${1:-}" == --workspace ]]; then
  [[ -n "${2:-}" ]] || { echo "Expected workspace path" >&2; exit 2; }
  ROOT="$(cd "$2" && pwd -P)"
  BEACON_ROOT="$ROOT/beacon"
  shift 2
fi
cd "$ROOT"

MODE="default"
BRANCH="main"
BRANCH_SET=0
STATE_FILE="$ROOT/beacon/.upgrade-state"

# Only the distributed tree belongs to the upstream framework.
FRAMEWORK_PATHS=(beacon)

usage() {
  cat <<'EOF'
Usage: upgrade.sh [--workspace <path>] [option] [branch]

  Update framework source from the upstream remote, then reinstall IDE copies.
  [branch] is an upstream branch name (default: main). Use it to try a framework
  branch before it merges; run --apply without it to return to main.
  Does not merge the upstream branch and does not stash or commit the worktree.
  Setup refreshes managed documents and IDE integrations. Project code stays untouched.
  For tracked installations, local backup/pre-upgrade-* branches are removed on success. A failed
  reinstall keeps the backup created for that run.

  The applied version is the upstream/<branch> hash stored in
  beacon/.upgrade-state (gitignored, with the branch and the UTC time of the
  last successful --apply).

Options:
  --workspace <path>  Run this updater against a separate consumer checkout.
                      Manual copies must match a complete upstream revision.
                      Originals are kept in .beacon/backups/upgrade-*.
  (none)     Compare the stored hash with upstream/<branch> and list file changes
  --check    Exit 0 when the stored hash is upstream/<branch>, 1 otherwise
  --apply    Fetch, checkout framework paths when the hash differs, reinstall
  -h, --help Show this help

Examples:
  upgrade.sh --apply                          # upstream/main
  upgrade.sh --apply feat/pre-plan-flow-discovery
  upgrade.sh feat/pre-plan-flow-discovery     # preview the file changes only

Requires a git remote named "upstream" pointing at the Beacon repository.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check) MODE="check"; shift ;;
    --apply) MODE="apply"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*)
      echo "error: unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
    *)
      if [[ "$BRANCH_SET" -eq 1 ]]; then
        echo "error: only one branch name is accepted (got '$BRANCH' and '$1')" >&2
        exit 1
      fi
      BRANCH="${1#upstream/}"
      BRANCH_SET=1
      shift
      ;;
  esac
done

if ! git check-ref-format --branch "$BRANCH" >/dev/null 2>&1; then
  echo "error: invalid branch name: $BRANCH" >&2
  exit 1
fi
UPSTREAM_REF="upstream/${BRANCH}"

require_upstream_remote() {
  if ! git rev-parse --git-dir >/dev/null 2>&1; then
    echo "error: not a git repository (expected under $ROOT)" >&2
    exit 1
  fi
  if [[ "$(git rev-parse --show-toplevel)" != "$ROOT" || -L beacon || -L .gitignore || -L "$STATE_FILE" ]]; then
    echo "Expected a workspace Git root with ordinary framework paths." >&2
    exit 1
  fi
  if ! git remote get-url upstream >/dev/null 2>&1; then
    cat <<'EOF' >&2
No 'upstream' remote found. Add the Beacon repository:

  git remote add upstream <beacon-repo-url>
EOF
    exit 1
  fi
}

fetch_upstream() {
  if ! git fetch upstream "+refs/heads/${BRANCH}:refs/remotes/${UPSTREAM_REF}"; then
    echo "error: failed to fetch ${UPSTREAM_REF} (branch missing on upstream, network, or remote configuration)." >&2
    exit 1
  fi
  if ! git rev-parse --verify "${UPSTREAM_REF}^{commit}" >/dev/null 2>&1; then
    echo "error: ${UPSTREAM_REF} not found after fetch." >&2
    exit 1
  fi
}

ensure_state_ignored() {
  local line='beacon/.upgrade-state'
  if [[ -f .gitignore ]] && grep -qxF "$line" .gitignore; then
    return 0
  fi
  if [[ -f .gitignore && -s .gitignore && -n "$(tail -c 1 .gitignore)" ]]; then
    printf '\n' >> .gitignore
  fi
  printf '# Last upstream hash applied by beacon/scripts/upgrade.sh. Local to this checkout.\n%s\n' "$line" >> .gitignore
  echo "Added ${line} to .gitignore"
}

read_upgrade_state() {
  APPLIED_COMMIT=""
  APPLIED_DATE=""
  APPLIED_BRANCH=""
  [[ -f "$STATE_FILE" ]] || return 0
  APPLIED_COMMIT="$(sed -n 's/^commit=//p' "$STATE_FILE" | head -1)"
  if [[ -n "$APPLIED_COMMIT" && ! "$APPLIED_COMMIT" =~ ^[[:xdigit:]]{40}$ ]]; then
    echo "Invalid commit in $STATE_FILE" >&2
    exit 1
  fi
  APPLIED_DATE="$(sed -n 's/^date=//p' "$STATE_FILE" | head -1)"
  APPLIED_BRANCH="$(sed -n 's/^branch=//p' "$STATE_FILE" | head -1)"
  # State written before branch support always came from main.
  [[ -n "$APPLIED_COMMIT" && -z "$APPLIED_BRANCH" ]] && APPLIED_BRANCH="main"
  return 0
}

write_upgrade_state() {
  local sha="$1"
  local now
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  mkdir -p "$(dirname "$STATE_FILE")"
  printf 'commit=%s\nbranch=%s\ndate=%s\n' "$sha" "$BRANCH" "$now" > "$STATE_FILE"
}

upstream_has_path() {
  git cat-file -e "${UPSTREAM_REF}:$1" 2>/dev/null
}

# Content diff of framework paths between two commits. Not a history walk.
framework_content_diff() {
  local from="$1"
  local listed=0 p diff_out
  for p in "${FRAMEWORK_PATHS[@]}"; do
    git cat-file -e "${from}:${p}" 2>/dev/null || continue
    upstream_has_path "$p" || continue
    diff_out="$(git diff --name-status "$from" "$UPSTREAM_REF" -- "$p" 2>/dev/null || true)"
    if [[ -n "$diff_out" ]]; then
      printf '%s\n' "$diff_out"
      listed=1
    fi
  done
  [[ "$listed" -eq 1 ]]
}

print_version_status() {
  local upstream_sha="$1"
  echo "Applied:  ${APPLIED_COMMIT:-none}  ${APPLIED_BRANCH:+(${APPLIED_BRANCH})}  ${APPLIED_DATE:-}"
  echo "Upstream: ${upstream_sha}  (${BRANCH})"
  if [[ -n "$APPLIED_COMMIT" && "$APPLIED_COMMIT" == "$upstream_sha" ]]; then
    echo "Up to date"
    return 0
  fi
  echo "Framework source differs from ${UPSTREAM_REF}."
  echo ""
  echo "File content that checkout would update:"
  local from=""
  if [[ -n "$APPLIED_COMMIT" ]] && git cat-file -e "${APPLIED_COMMIT}^{commit}" >/dev/null 2>&1; then
    from="$APPLIED_COMMIT"
  elif git rev-parse --verify HEAD >/dev/null 2>&1; then
    from="HEAD"
    echo "(no applied hash in this clone; comparing the current HEAD tree)"
  fi
  if [[ -n "$from" ]]; then
    framework_content_diff "$from" || echo "(no framework file differences)"
  fi
  return 1
}

# git rm and git checkout take the index lock and abort at once when it is
# held. git diff does not, which is why a preview still prints. The holder is
# usually gone a moment later (an editor status refresh, or the previous git
# releasing the lock). Wait that out. Do not delete index.lock.
git_index() {
  local attempt=1 status errfile
  errfile="$(mktemp)"
  while true; do
    if "$@" 2>"$errfile"; then
      cat "$errfile" >&2
      rm -f "$errfile"
      return 0
    fi
    status=$?
    if grep -q 'index\.lock' "$errfile" && [[ "$attempt" -lt 40 ]]; then
      if [[ "$attempt" -eq 1 ]]; then
        echo "    index is busy; waiting for the other git process to release it..." >&2
      fi
      attempt=$((attempt + 1))
      sleep 0.25
      continue
    fi
    if grep -q 'index\.lock' "$errfile"; then
      echo "error: the git index stayed busy. Another process is using this repository." >&2
      echo "Close the editor's source control for this repo, or wait, then re-run." >&2
    fi
    cat "$errfile" >&2
    rm -f "$errfile"
    return "$status"
  done
}

# Copy one framework path from upstream/<branch> into the worktree and the index,
# including deletions. Does not commit.
sync_framework_path() {
  local p="$1"
  if ! upstream_has_path "$p"; then
    echo "    skip $p (not on ${UPSTREAM_REF})"
    return 0
  fi
  # Tree-to-tree, so listing deletions does not refresh or lock the index.
  local -a removed=()
  local f
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    removed+=("$f")
  done < <(git diff-tree -r --diff-filter=D --name-only --no-commit-id HEAD "$UPSTREAM_REF" -- "$p" || true)
  if [[ ${#removed[@]} -gt 0 ]]; then
    git_index git rm -q --ignore-unmatch -- "${removed[@]}"
  fi
  git_index git checkout "$UPSTREAM_REF" -- "$p"
}

# The backup points at HEAD from before the checkout. Checkout does not move
# HEAD, so -d is enough when the apply succeeded. Leave a branch that is not
# contained in HEAD. Rebase backups use another name and are not matched.
remove_upgrade_backups() {
  local name
  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    if git branch -d "$name" >/dev/null; then
      echo "Removed backup branch: ${name}"
    else
      echo "warning: left backup branch ${name}" >&2
    fi
  done < <(git for-each-ref --format='%(refname:short)' 'refs/heads/backup/pre-upgrade-*')
}

manual_install() {
  [[ -d beacon && -z "$(git ls-files -- beacon)" ]] || return 1
  ! git cat-file -e HEAD:beacon 2>/dev/null
}

run_apply() {
  fetch_upstream
  local required
  for required in roots.sh setup-agentic.sh install-documents.py; do
    upstream_has_path "beacon/scripts/$required" || {
      echo "Missing beacon/scripts/$required on $UPSTREAM_REF. Check the selected branch." >&2
      exit 1
    }
  done
  read_upgrade_state
  local upstream_sha
  upstream_sha="$(git rev-parse "${UPSTREAM_REF}^{commit}")"

  local backup_name="" manual=0
  if manual_install; then
    manual=1
    python3 "$UPDATER_DIR/upgrade-manual.py" "$upstream_sha" "$APPLIED_COMMIT" --apply
  else
    local dirty untracked
    dirty="$(git diff --name-only -- beacon)"
    if ! git diff --cached --quiet -- beacon && ! git diff --cached --quiet "$UPSTREAM_REF" -- beacon; then
      echo "error: staged framework edits, leaving index intact" >&2
      exit 1
    fi
    untracked="$(git ls-files --others --exclude-standard -- "${FRAMEWORK_PATHS[@]}" 2>/dev/null | grep -vx 'beacon/.upgrade-state' || true)"
    if [[ -n "$dirty" || -n "$untracked" ]]; then
      echo "error: framework paths have uncommitted changes. Upgrade will not overwrite them." >&2
      echo "Commit or set them aside, then re-run. Other dirty files are ignored." >&2
      [[ -n "$dirty" ]] && printf '%s\n' "$dirty" >&2
      [[ -n "$untracked" ]] && printf '%s\n' "$untracked" >&2
      exit 1
    fi

    if [[ "$APPLIED_COMMIT" == "$upstream_sha" ]]; then
      echo "Applied hash already matches ${UPSTREAM_REF} (${upstream_sha})."
      echo "Skipping checkout."
    else
      backup_name="backup/pre-upgrade-$(date +%Y%m%d)"
      if git show-ref --verify --quiet "refs/heads/${backup_name}"; then
        backup_name="backup/pre-upgrade-$(date +%Y%m%d-%H%M%S)"
      fi
      git branch "$backup_name"
      echo "Backup branch: ${backup_name}"
      echo "Updating framework source from ${UPSTREAM_REF} (${upstream_sha}):"
      local p
      for p in "${FRAMEWORK_PATHS[@]}"; do
        echo "  - $p"
        sync_framework_path "$p"
      done
    fi
  fi
  ensure_state_ignored

  # Refresh only IDE copies that already exist. `setup-agentic.sh all` also
  # writes the Antigravity plugin under ~/.gemini even when that app is absent.
  local -a targets=()
  if [[ -f "$ROOT/.cursor/.agentic-managed" || -f "$ROOT/.cursor/hooks.json" ]]; then
    targets+=(cursor)
  fi
  if [[ -d "$HOME/.claude/plugins/marketplaces/beacon-sdd-local" ]] \
    || { [[ -f "$HOME/.claude/plugins/installed_plugins.json" ]] \
      && grep -q 'beacon-sdd@beacon-sdd-local' "$HOME/.claude/plugins/installed_plugins.json"; }; then
    targets+=(claude)
  fi
  if [[ -d "$HOME/.gemini/config/plugins/beacon-sdd" ]]; then
    targets+=(antigravity)
  fi

  # Validate both contracts together before the first adapter writes anything.
  local -a doc_args=()
  if [[ -f "$ROOT/CLAUDE.md" || " ${targets[*]:-} " == *" claude "* ]]; then
    doc_args+=(--claude)
  fi
  python3 "$BEACON_ROOT/scripts/install-documents.py" ${doc_args[@]+"${doc_args[@]}"} || {
    echo "Document update failed. Applied hash was not updated." >&2
    exit 1
  }

  echo ""
  if [[ ${#targets[@]} -eq 0 ]]; then
    echo "No IDE install found. Framework source is updated."
    echo "Install once with: beacon/scripts/setup-agentic.sh cursor"
  else
    echo "Reinstalling: ${targets[*]} (project skills outside beacon/ are not touched)."
    local target
    for target in "${targets[@]}"; do
      if ! ./beacon/scripts/setup-agentic.sh "$target"; then
        echo "error: setup-agentic.sh ${target} failed. Applied hash was not updated." >&2
        [[ -n "$backup_name" ]] && echo "Backup branch: ${backup_name}" >&2
        exit 1
      fi
    done
  fi

  if [[ "$APPLIED_COMMIT" != "$upstream_sha" ]]; then
    write_upgrade_state "$upstream_sha"
    echo "Recorded ${upstream_sha} (${BRANCH}) in beacon/.upgrade-state"
  elif [[ "$APPLIED_BRANCH" != "$BRANCH" ]]; then
    write_upgrade_state "$upstream_sha"
  fi

  if [[ "$manual" == 0 ]]; then remove_upgrade_backups; fi

  echo ""
  echo "Upgrade complete. No commit was created."
  if [[ "$BRANCH" != "main" ]]; then
    echo "Applied branch ${BRANCH}, not main. Do not commit these framework paths to"
    echo "the project origin. Run beacon/scripts/upgrade.sh --apply to return to main."
  fi
  local stat
  stat="$(git diff --cached --stat -- "${FRAMEWORK_PATHS[@]}" 2>/dev/null || true)"
  if [[ -n "$stat" ]]; then
    echo ""
    echo "Framework paths staged from ${UPSTREAM_REF}:"
    printf '%s\n' "$stat"
  fi
}

require_upstream_remote

if [[ "$MODE" == "apply" ]]; then
  run_apply
  exit 0
fi

fetch_upstream
read_upgrade_state
upstream_sha="$(git rev-parse "${UPSTREAM_REF}^{commit}")"

if manual_install; then
  python3 "$UPDATER_DIR/upgrade-manual.py" "$upstream_sha" "$APPLIED_COMMIT"
  echo "Applied: ${APPLIED_COMMIT:-none}"
  echo "Upstream: $upstream_sha ($BRANCH)"
  if [[ "$MODE" == "check" ]]; then
    [[ "$APPLIED_COMMIT" == "$upstream_sha" ]] || exit 1
  fi
  exit 0
fi

if [[ "$MODE" == "check" ]]; then
  if print_version_status "$upstream_sha"; then
    exit 0
  fi
  exit 1
fi

print_version_status "$upstream_sha" || true
exit 0
