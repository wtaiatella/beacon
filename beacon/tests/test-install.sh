#!/usr/bin/env bash
# Disposable installs only. Stub the user-level Claude registration boundary.
set -euo pipefail
source "$(dirname "$0")/../scripts/roots.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/claude" <<'CLI'
#!/usr/bin/env bash
echo '"beacon-sdd@beacon-sdd-local"' > "$HOME/.claude/plugins/installed_plugins.json"
CLI
chmod +x "$tmp/bin/claude"
export PATH="$tmp/bin:$PATH"
for ide in cursor claude antigravity; do
  # A clean workspace has no runtime, project instructions or prior manifest.
  clean="$tmp/clean-$ide"
  mkdir -p "$clean" "$tmp/fresh-$ide"
  cp -R "$BEACON_ROOT" "$clean/beacon"
  git init -q "$clean"
  HOME="$tmp/fresh-$ide" bash "$clean/beacon/scripts/setup-agentic.sh" "$ide" > "$tmp/log"
  test -f "$clean/AGENTS.md"
  test ! -e "$clean/docs/adapters"
  git init -q "$clean/api"
  bash "$clean/beacon/scripts/pipeline/pre-plan-repo.sh" related --repo "$clean/api" --key QA-1 > "$tmp/related"
  grep -q 'pre-plan-related' "$tmp/related"
  export HOME="$tmp/home-$ide"
  ws="$tmp/work space-$ide"
  mkdir -p "$HOME" "$ws"
  cp -R "$BEACON_ROOT" "$ws/beacon"
  git init -q "$ws"
  cd "$ws"
  git init -q child
  mkdir -p docs/specs/local docs/knowledge/app .cursor/skills/project
  for file in AGENTS.md CLAUDE.md WORKSPACE.md docs/specs/local/_state.json docs/knowledge/app/_index.md child/file .cursor/skills/project/SKILL.md; do
    echo original > "$file"
  done
  echo '{"version":1,"hooks":{"stop":[{"command":"project-hook"}]}}' > .cursor/hooks.json
  echo '{}' > .mcp.json
  echo original > CONTRIBUTING.md
  echo '/child/' > .gitignore
  echo 'legacy link [run](agentic/skills/run-pipeline/SKILL.md)' > README.md
  git add WORKSPACE.md
  echo local >> WORKSPACE.md
  before=$(git ls-files -s)
  setup="$ws/beacon/scripts/setup-agentic.sh"
  case "$ide" in
    cursor) runtime="$ws/.cursor";;
    claude) runtime="$HOME/.claude/plugins/marketplaces/beacon-sdd-local/beacon-sdd";;
    antigravity) runtime="$HOME/.gemini/config/plugins/beacon-sdd";;
  esac
  if [[ "$ide" == cursor ]]; then
    mkdir -p .cursor/agents/beacon .cursor/docs "$tmp/outside"
    bash beacon/tests/test-layout.sh > "$tmp/layout" 2>&1
    grep -q 'layout: ok' "$tmp/layout"
    if bash beacon/tests/test-knowledge.sh > "$tmp/knowledge" 2>&1; then exit 1; fi
    grep -q 'step 8' "$tmp/knowledge"
    echo custom > .cursor/agents/beacon/dev.md
    echo guide > .cursor/docs/guide.md
    echo docs/guide.md > .cursor/.agentic-managed
    if bash "$setup" cursor > "$tmp/log" 2>&1; then exit 1; fi
    grep -q "Unmanaged collision" "$tmp/log"
    grep -qx custom .cursor/agents/beacon/dev.md
    [[ ! -e .cursor/agents/beacon/data.md ]]
    mv .cursor/agents .cursor/saved
    ln -s "$tmp/outside" .cursor/agents
    if bash "$setup" cursor > "$tmp/log" 2>&1; then exit 1; fi
    grep -q "Refusing symlink" "$tmp/log"
    [[ -L .cursor/agents && ! -e "$tmp/outside/beacon" ]]
    unlink .cursor/agents
    mkdir -p .cursor/agents/beacon
    cp beacon/agents/dev.md .cursor/agents/beacon/dev.md
    [[ "$(cat AGENTS.md)" == original ]]
  fi
  if [[ "$ide" == claude ]]; then
    for invalid in '<!-- beacon:begin -->' '<!-- beacon:end -->' '<!-- beacon:end --><!-- beacon:begin -->' '<!-- beacon:begin --><!-- beacon:begin --><!-- beacon:end -->'; do
      echo "$invalid" > CLAUDE.md
      if bash "$setup" "$ide" > "$tmp/log" 2>&1; then exit 1; fi
      grep -q 'Check Beacon markers' "$tmp/log"
      grep -qx original AGENTS.md
      grep -qx original CONTRIBUTING.md
    done
    echo original > CLAUDE.md
  fi
  bash "$setup" "$ide" --dry-run > "$tmp/log"
  grep -qx original AGENTS.md
  [[ ! -e .beacon/backups ]]
  # Force interruption at runtime creation, then remove only the fixture obstacle.
  mkdir -p "$(dirname "$runtime")"
  obstacle="$runtime/hooks"
  mkdir -p "$runtime"
  echo obstacle > "$obstacle"
  if bash "$setup" "$ide" > "$tmp/log" 2>&1; then echo "unexpected success: $ide"; exit 1; fi
  unlink "$obstacle"
  bash "$setup" "$ide" > "$tmp/log"
  cmp beacon/CONTRIBUTING.md CONTRIBUTING.md
  grep -qx original .beacon/backups/*/CONTRIBUTING.md
  grep -qx original .beacon/backups/*/AGENTS.md
  if grep -qx original AGENTS.md; then exit 1; fi
  grep -qx '/child/' .gitignore
  grep -qx '/.beacon/' .gitignore
  grep -q 'legacy link' README.md
  if [[ "$ide" == claude ]]; then
    grep -qx original .beacon/backups/*/CLAUDE.md
    if grep -qx original CLAUDE.md; then exit 1; fi
    echo team >> CLAUDE.md
  else
    grep -qx original CLAUDE.md
  fi
  # A previous installation may have left real project notes before the block.
  { echo intro; cat AGENTS.md; } > saved
  mv saved AGENTS.md
  echo team >> AGENTS.md
  cp .gitignore "$tmp/ignore"
  cp "$runtime/.agentic-managed" "$tmp/manifest"
  cp AGENTS.md "$tmp/agents"
  cp CLAUDE.md "$tmp/claude"
  echo extension > "$runtime/skills/custom.md"
  bash "$setup" "$ide" > "$tmp/log"
  cmp "$runtime/.agentic-managed" "$tmp/manifest"
  cmp .gitignore "$tmp/ignore"
  cmp AGENTS.md "$tmp/agents"
  [[ $(grep -c '<!-- beacon:begin -->' AGENTS.md) == 1 ]]
  [[ $(find .beacon/backups -mindepth 1 -maxdepth 1 -type d | wc -l) -eq 1 ]]
  cmp CLAUDE.md "$tmp/claude"
  grep -qx extension "$runtime/skills/custom.md"
  [[ "$(git ls-files -s)" == "$before" && ! -e docs/adapters ]]
  grep -qx local WORKSPACE.md
  for file in WORKSPACE.md docs/specs/local/_state.json docs/knowledge/app/_index.md child/file .cursor/skills/project/SKILL.md; do
    grep -qx original "$file"
  done
  grep -q project-hook .cursor/hooks.json
  if [[ "$ide" == cursor ]]; then grep -qx guide .cursor/docs/guide.md; fi
  if [[ "$ide" == claude ]]; then
    bash "$ws/beacon/scripts/setup-claude.sh" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  fi
  echo "$ide: ok"
done
