# Cursor adapter

## Install targets (via `beacon/scripts/setup-agentic.sh cursor`)

| Canonical | Installed to | Why |
|-----------|----------------|-----|
| `beacon/agents/` | `.cursor/agents/beacon/` | Cursor subagent discovery (persona / Task entrypoints) |
| `beacon/skills/` | `.cursor/skills/beacon/` | Cursor skills path (`/`), kept inside `.cursor/` |
| `beacon/commands/` | *(not installed)* | Avoid duplicate `/` next to agents; Claude-only thin proxies |
| `beacon/hooks/` | `.cursor/hooks/beacon/` | Shared dual-protocol scripts (+ `lib/hook-protocol.js`) |
| `adapters/cursor/hooks/*` | `.cursor/hooks/beacon/` (overlay) | Cursor-only hooks (e.g. `tool-audit.sh`) |
| `adapters/cursor/hooks.json` | `.cursor/hooks.json` | Cursor hook events (top-level path Cursor requires; points into `.cursor/hooks/beacon/`) |
| `adapters/cursor/rules/*.mdc` | `.cursor/rules/beacon/` | Always-on context (**CLAUDE.md equivalent**) |
| `adapters/cursor/docs/` | `beacon/adapters/cursor/docs/` | Cursor platform reference (generated) |

All framework content installs under a `beacon/` subfolder inside each `.cursor/` directory it
uses — a structural, location-based rule: anything outside `beacon/` in `.cursor/agents/`,
`.cursor/skills/`, `.cursor/rules/`, `.cursor/hooks/` is not part of the SDD framework, regardless
of filename. There is no naming-prefix convention to maintain.

Manifest: `.cursor/.agentic-managed`. A leftover `.agents/.agentic-managed` is only read to
delete framework paths a previous install wrote there.
Generated runtimes are ignored. Maintain Cursor guides in `beacon/adapters/cursor/docs/`.
Project skills, agents, and commands are not installed or linked.

## Always-on context (CLAUDE.md → Cursor rules)

Claude Code loads root `CLAUDE.md`. Cursor loads project rules under `.cursor/rules/`.
This adapter ships three always-apply rules (source under `adapters/cursor/rules/`):

| Rule | Role |
|------|------|
| `00-workspace-router.mdc` | Identity, ticket folder, personas, flat orchestration, multi-repo |
| `run-pipeline-trigger.mdc` | `/run` → read/follow `run-pipeline` skill |
| `git-gitlab-mutations.mdc` | No silent commit/push/MR; `/rebase` may `--force-with-lease` after a clean rebase |

Edit the sources under `beacon/adapters/cursor/rules/`, then re-run `beacon/scripts/setup-agentic.sh cursor`.
Keep `CLAUDE.md` in sync for Claude Code users (same policies, Claude paths).

## Hooks (dual Claude + Cursor protocol)

Scripts under `beacon/hooks/` are **shared**. They detect the runtime from stdin shape
(`hook_event_name` / `cursor_version` / `workspace_roots` ⇒ Cursor) via
`hooks/lib/hook-protocol.js`:

| Concern | Claude | Cursor |
|---------|--------|--------|
| Shell gate | `PreToolUse` Bash → `.tool_input.command`; deny = exit 2 | `beforeShellExecution` → `.command`; deny = `{permission:"deny"}` |
| Read gate | `PreToolUse` Read → `.tool_input.file_path` | `beforeReadFile` → `.file_path` |
| Write gate | `PreToolUse` Write/Edit → file path | `preToolUse` matcher `Write` (wired in `hooks.json`) |
| Format | `PostToolUse` Write/Edit | `afterFileEdit` → `.file_path` |
| Session start | `{hookSpecificOutput.additionalContext}` | `{additional_context}` |
| Session end | fire-and-forget audit + verify | same scripts; field aliases (`conversation_id`, …) |
| Action audit | *(not installed — TBD under `adapters/claude/hooks/`)* | `adapters/cursor/hooks/tool-audit.sh` → `.beacon/local/audit-cursor/<session>/` |

Action/tool audit is **per-IDE** (separate scripts and TSV files). Do not put audit logic back into shared `beacon/hooks/`.

## Claude mirror deactivation (anti-duplicate `/`)

Default `beacon/scripts/setup-agentic.sh cursor` **deactivates** the managed Claude mirror
(`.claude/.agentic-managed` paths only). Other files under `.claude/` stay.

- Restore Claude: `beacon/scripts/setup-agentic.sh claude`
- Dual-IDE: `beacon/scripts/setup-agentic.sh cursor --keep-claude`
- `all` keeps Claude populated

## Adaptation (not a plain copy)

Path rewrites on install:

- `.claude/skills/<framework>/` → `.cursor/skills/beacon/<framework>/`
- `.claude/agents/` → `.cursor/agents/beacon/`
- `.claude/hooks/` → `.cursor/hooks/beacon/`

**No command→skill emission.** Personas live under `.cursor/agents/beacon/`; framework skills
under `.cursor/skills/beacon/` (including `/run`). The rewrite runs only inside those `beacon/`
trees. Project skills, agents, and commands are not copied or linked.

## Notes

- Hooks fail-open unless Cursor sets `failClosed: true` on a definition.
- `subagent-gate` must stay on a **pre**-write event (`preToolUse`); `afterFileEdit` cannot block.
