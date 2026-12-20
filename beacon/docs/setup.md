# Setup — Agentic Workspace (`setup-agentic.sh`)

Canonical setup guide. Installed tooling comes from **`beacon/`**; IDE runtimes are generated.

## Prerequisites

- **Node.js ≥ 18** — hook scripts (`node` JSON helpers)
- **git ≥ 2.x**
- **Claude Code**, **Cursor** or **Antigravity**, plus Python 3 (install the IDE(s) you use)

For an existing workspace, follow the [migration guide](migration.md) first. Adapter guides stay in `beacon/adapters/<ide>/docs/`.

## Install a runtime

```bash
# from repo root
beacon/scripts/setup-agentic.sh claude        # → user plugin beacon-sdd + root CLAUDE.md
beacon/scripts/setup-agentic.sh cursor        # → .cursor/ (agents, hooks, rules, skills)
beacon/scripts/setup-agentic.sh antigravity   # → global plugin (~/.gemini/config/plugins/beacon-sdd) + root AGENTS.md
beacon/scripts/setup-agentic.sh all           # claude + cursor + antigravity
beacon/scripts/setup-agentic.sh cursor --dry-run
beacon/scripts/setup-agentic.sh cursor --keep-claude   # dual-IDE: keep Claude framework mirror
```

### Workspace files managed by setup and upgrade

Back up the workspace before migrating. Setup replaces unmarked AGENTS.md and, for Claude, CLAUDE.md. With one valid marker pair, it updates only the managed block. Incomplete or duplicate markers stop the update. CONTRIBUTING.md always comes from beacon/CONTRIBUTING.md. Keep team guidance in WORKSPACE.md. Setup preserves README.md and WORKSPACE.md and appends missing rules from beacon/templates/gitignore. Previous versions of changed files are saved under .beacon/backups/.

### Generated IDE files

| Runtime | Outputs |
|---------|---------|
| Claude | user plugin `beacon-sdd` (`/beacon-sdd:<name>`), root `CLAUDE.md`. Setup does not copy or link project skills, agents, or commands into `.claude/` |
| Cursor | framework content under `.cursor/{agents,hooks,rules,skills}/beacon/` (gitignored). `.cursor/hooks.json` is generated at the top level. Project files elsewhere under `.cursor/` stay tracked |
| Antigravity | global user plugin `~/.gemini/config/plugins/beacon-sdd/` (plugin.json, hooks.json, rules, skills, agents, hooks). Root `AGENTS.md` |


`.gitattributes` sets `.gitignore merge=union` so merging this SDD into a project keeps both ignore files. `beacon/scripts/setup-agentic.sh` restores that line if a merge removed it.

### What stays tracked

- `beacon/` — SDD source of truth
- project skills, agents, and commands, wherever the project keeps them — not installed or linked by setup
- `.mcp.json` — shared MCP baseline (optional; not generated yet)
- `docs/` — shared product/process docs (see `beacon/docs/README.md`)

## After install

**Claude Code:** open the repo; confirm root `CLAUDE.md` exists and `/beacon-sdd:prd` (etc.) resolve from the user plugin. Third-party import in Cursor stays off, or those commands also appear in Cursor.

**Cursor:** Settings → Rules (always-apply workspace rules); confirm agents under `.cursor/agents/beacon/` and skills under `.cursor/skills/beacon/` (anything outside `beacon/` in those directories is not part of the SDD framework); Hooks from `.cursor/hooks.json`. Leave **Include Third-Party Plugins, Skills, and Other Configs** off.

## Local action audit (per IDE)

Action/tool audit is **IDE-specific** — scripts and outputs are not shared.

| IDE | Hook source | Output |
|---|---|---|
| **Cursor** | `beacon/adapters/cursor/hooks/tool-audit.sh` | `.beacon/local/audit-cursor/<session>/` (chat → turns → actions) |
| **Claude** | not installed yet (`adapters/claude/hooks/README.md`) | `.beacon/local/audit-claude/` (future) |

Shared hooks under `beacon/hooks/` (shell gate, session-init, …) install for every IDE; audit overlays only from `beacon/adapters/<ide>/hooks/`.

### Cursor

Chat-centric layout under `.beacon/local/audit-cursor/<session_id>/`:

| File | Meaning |
|---|---|
| `summary.json` | Chat totals (`tokens_api_*` after sync; `tokens_est_*` fallback) |
| `turns.jsonl` | One record per user question |
| `actions.jsonl` | Task/subagent work nested under a turn |
| `billing.json` | Cursor Usage API events for this chat (+ child subagents) |

`tokens_est_*` = transcript `chars/4` (fallback). Real spend/tokens: run usage sync.

| Event | Role |
|---|---|
| `beforeSubmitPrompt` | Open a turn for the user question |
| `postToolUse` / `postToolUseFailure` | Turn tool counters + action progress |
| `subagentStop` | Finish an action (re-estimate from full subagent transcript) |
| `stop` | Close the current turn; refresh chat totals from parent transcript |

```bash
beacon/scripts/adapters/tool-audit-summary.sh --ide cursor
beacon/scripts/adapters/tool-audit-summary.sh --ide cursor <session-id>
beacon/scripts/adapters/tool-audit-backfill.sh --ide cursor
beacon/scripts/adapters/cursor-usage-sync.sh [--days 31] [session-id]
```

**Billing sync auth:** `cursor-usage-sync.sh` reads the Cursor session JWT from the local
`state.vscdb` **once per run into memory only** (same approach as the Cursor Usage extension).
It never writes the token under `.beacon/local/`. Cached artifacts are events only
(`.beacon/local/cursor-usage-cache/`).

Legacy `.beacon/local/action-audit-cursor.tsv` is no longer written; summary still reads it if no `audit-cursor/` chats exist.
### Claude

No audit hook until a Claude-specific strategy is added under `beacon/adapters/claude/hooks/` and wired in `settings.json`.

## Dual-IDE note

Default `cursor` install **deactivates** the managed Claude framework mirror under `.claude/` (only paths listed in `.claude/.agentic-managed`) so `/` is not duplicated. Use `--keep-claude` or `all` if you need both mirrors populated.

## Edit workflow

1. Change files under `beacon/` (or `beacon/adapters/...`)
2. Re-run `beacon/scripts/setup-agentic.sh <claude|cursor|all>`
3. Do **not** hand-edit generated trees (they will be overwritten)
