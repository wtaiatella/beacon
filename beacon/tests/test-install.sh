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
  # Force interruption at runtime creation, then remove only the fixture obstacle.
  mkdir -p "$(dirname "$runtime")"
  obstacle="$runtime/hooks"
  mkdir -p "$runtime"
  echo obstacle > "$obstacle"
  if bash "$setup" "$ide" > "$tmp/log" 2>&1; then echo "unexpected success: $ide"; exit 1; fi
  unlink "$obstacle"
  bash "$setup" "$ide" > "$tmp/log"
  cp "$runtime/.agentic-managed" "$tmp/manifest"
  cp AGENTS.md "$tmp/agents"
  cp CLAUDE.md "$tmp/claude"
  echo extension > "$runtime/skills/custom.md"
  bash "$setup" "$ide" > "$tmp/log"
  cmp "$runtime/.agentic-managed" "$tmp/manifest"
  cmp AGENTS.md "$tmp/agents"
  cmp CLAUDE.md "$tmp/claude"
  grep -qx extension "$runtime/skills/custom.md"
  [[ "$(git ls-files -s)" == "$before" && ! -e docs/adapters ]]
  grep -qx local WORKSPACE.md
  for file in AGENTS.md CLAUDE.md WORKSPACE.md docs/specs/local/_state.json docs/knowledge/app/_index.md child/file .cursor/skills/project/SKILL.md; do
    grep -qx original "$file"
  done
  grep -q project-hook .cursor/hooks.json
  if [[ "$ide" == cursor ]]; then grep -qx guide .cursor/docs/guide.md; fi
  if [[ "$ide" == claude ]]; then
    bash "$ws/beacon/scripts/setup-claude.sh" > "$tmp/log" || { cat "$tmp/log"; exit 1; }
  fi
  echo "$ide: ok"
done
