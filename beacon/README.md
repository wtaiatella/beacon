# Agentic — canonical SDD framework source

This directory is the **single source of truth** for the SDD/agentic framework.
**No IDE should auto-discover it** (not `.claude/`, not `.cursor/`, not `.agents/`).

Membership rule: **if it lives here, it is framework.** Project skills, agents, and commands
stay outside this tree. Setup does not copy or link them.

## Layout

```text
beacon/
├── agents/                 # persona / helper / utility agent defs
├── skills/                 # SKILL.md packages
├── commands/               # thin slash proxies (IDE-agnostic intent)
├── hooks/                  # shared hook scripts (.sh) + lib/
├── scripts/                # pipeline, shared utilities and installation
├── tests/                  # isolated integration tests
├── examples/               # distributed ticket examples
├── docs/                   # shared setup + documentation map
└── adapters/
    ├── claude/             # CLAUDE.md + settings.json + docs/
    ├── cursor/             # hooks.json + rules/*.mdc + docs/
    └── antigravity/        # plugin.json + hooks.json + rules/ + docs/
```

## Install

```bash
beacon/scripts/setup-agentic.sh claude        # → user plugin (~/.claude/plugins/...) + root CLAUDE.md
beacon/scripts/setup-agentic.sh cursor        # → .cursor/ (agents, hooks, rules, skills)
beacon/scripts/setup-agentic.sh antigravity   # → global plugin (~/.gemini/config/plugins/beacon-sdd) + root AGENTS.md
beacon/scripts/setup-agentic.sh all           # claude + cursor + antigravity
```

**Generated (gitignored):** `.claude/` framework mirror, `.cursor/**/beacon/`, root managed sections of `CLAUDE.md` and `AGENTS.md`. **Tracked source:** `beacon/`. Project skills, agents, and commands are not
part of this install.

**Claude** copies framework verbatim and installs root `CLAUDE.md` from
`adapters/claude/CLAUDE.md`. **Cursor** adapts paths, installs `.cursor/rules/*.mdc` (always-on),
does **not** mirror commands as skills, and by default **deactivates** the managed Claude mirror
(only paths on `.claude/.agentic-managed`). Use `--keep-claude` for dual-IDE. See
`adapters/*/README.md` and `beacon/docs/README.md`.

Each runtime root gets an `.agentic-managed` manifest. Prune only removes managed paths that
disappeared from `beacon/`. Project skills, agents, and commands are not on that list.

Edit files **here**, then re-run setup for the IDE(s) you use.
