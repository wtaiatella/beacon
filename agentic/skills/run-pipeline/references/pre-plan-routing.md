# Pre-plan routing (main session)

Read by the `/run` main session at step 1 of **Pre-plan context** in `run-pipeline/SKILL.md`. Routing
is reasoning over the ticket text and two files — it needs no subagent. The main session writes the
record below and uses it to schedule the rest of the pre-plan stage.

## Inputs

- The ticket goal/description passed to `/run` (and `ticket.md` when it already exists).
- `docs/workspace-tools.md`, when it exists (written by `/setup-workspace`).
- The clone-managed marker in `.gitignore` (`# --- clone-managed entries below`): each following
  non-comment `/<dir>/` line is a child repository; it is cloned when that directory exists.

## Rules

**`ticket_type`** — error messages, stack traces, "broken", "fails", "regression", "not working",
"bug" → `bug`. "Add", "implement", "new", "as a user I want" → `feature`. Refactor, chore, docs-only,
or genuinely ambiguous → `other` (do not silently default to `feature`).

**`project_maturity`** — `brownfield` by default. `greenfield` only when the ticket's area has no
existing code or convention to ground in (empty repository, or the ticket says "new project",
"bootstrap", "scaffold", "from scratch"). A new feature in an existing codebase is `brownfield`.

**`scope`** — the child repositories the ticket touches: named in the ticket, implied by its
symbols, or the only cloned repo. One `flow-discovery` instance runs per entry. When it is unclear,
use one entry covering every cloned child repo and let `flow-discovery` say where the code lives.

**`repro`** — `true` for every `bug`. For `feature`/`other` set `true` as well; `repro-specialist`
itself decides whether reproducing the current behavior is useful. Set `false` only when a project
skill or agent with `role: replace, covers: repro` is selected.

**Project skills and agents** — every `## skill: <name>` and `## agent: <name>` section in the
registry becomes one item with `role` and `covers`:

| `role` | Meaning |
|---|---|
| `complement` | Runs in addition to the built-in it relates to. Use when unsure. |
| `replace` | Runs instead of the built-in named in `covers`. Only when its `Context` clearly does that job for this stack (for example, a repro procedure that boots the real services). |
| `skip` | Does not run; stays listed so the decision is visible. `covers: none`. |

`covers` is `repro`, `flow-discovery`, or `none`. Judge from `Context` first, then `Suggested use`;
never from the name alone. If the child repo it needs is not cloned, `skip` and say why. A skill is a
procedure the main session follows; an agent is a persona it delegates to. Both may run together.

**Custom specialists** — every `## specialist: <name>` registry section is a candidate. Include it in
`custom_specialists` when its `Suggested use` matches the ticket. It runs after `flow-discovery`,
with the file map from that brief.

**Sources** — only servers registered with `Access: yes`:

- `issue_capture`: when the ticket text contains an issue key or issue URL **and** a server with
  `Capability` including `issues` is registered (match the key against the entry's `Key pattern`
  when present). Value: `{server, key}`. Otherwise `null`.
- `docs_early`: servers with `Capability` including `docs`, **only** when the ticket text itself
  references a document (a URL on that server's domain, a page title, "see the design doc"). Value:
  list of `{server, request}`. Documents found during the investigation are requested later by
  `flow-discovery` through `REQUEST_MAIN: Docs …`.

A workspace with no `docs/workspace-tools.md` routes no sources. That is the expected default.

## Record (persist as `pre-plan/specialists/routing.md`)

```yaml
ticket_type: bug              # bug | feature | other
project_maturity: brownfield  # brownfield | greenfield
scope: [app-backend]          # one flow-discovery per entry
repro: true
issue_capture: {server: tracker, key: "ABC-123"}   # or null
docs_early: []                # [{server: wiki, request: "Order checkout design"}]
custom_specialists: []        # [{name, agent_file, reason}]
project_skills: []            # every ## skill: entry: {name, path, role, covers, reason}
project_agents: []            # every ## agent: entry: same shape
intent_summary: "one line"
notes: ""
```
