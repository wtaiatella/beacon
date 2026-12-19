# Claude Code adapter

## Install targets (via `beacon/scripts/setup-agentic.sh claude`)

| Canonical | Installed to |
|-----------|----------------|
| `beacon/adapters/claude/CLAUDE.md` | `CLAUDE.md` (repo root, **generated**) |
| `beacon/{agents,skills,commands,hooks}` | user plugin `beacon-sdd` (`~/.claude/plugins/marketplaces/beacon-sdd-local/beacon-sdd`) |
| `adapters/claude/settings.json` | plugin `hooks/hooks.json` (`${CLAUDE_PLUGIN_ROOT}`) |
| `adapters/claude/docs/` | `beacon/adapters/claude/docs/` |

Managed framework paths are recorded in `.claude/.agentic-managed`. Prune only touches that list.
Setup does not copy or link project skills, agents, or commands.

## Always-on context

Edit **`beacon/adapters/claude/CLAUDE.md`**, then re-run setup. Do not edit the generated root `CLAUDE.md`.

## Hooks

Scripts under `beacon/hooks/` are dual-protocol (Claude Code + Cursor). Claude wiring is
event names + matchers in `settings.json`; Cursor wiring is `adapters/cursor/hooks.json`.
Shared payload/response normalization lives in `hooks/lib/hook-protocol.js`.

## Project skills, agents, and commands

Anything **not** installed from `beacon/` is left untouched. Keep it in the project;
do not add it under `beacon/`. Setup does not symlink it into an IDE runtime.
