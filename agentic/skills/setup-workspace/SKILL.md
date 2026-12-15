---
name: setup-workspace
description: "Interactive workspace tool registry builder. Probes each MCP server declared in .mcp.json, discovers workspace-relevant context through AI-driven exploration, asks the user only what matters, and writes docs/workspace-tools.md. Classifies each server by capability (docs, issues, code-host, design, other) so the pre-plan can use any documentation or issue-tracker MCP without vendor-specific agents. Also lists project skills and project agents (outside the SDD framework) and lets the user register custom pre-plan specialists. Read by the /run main session during pre-plan routing."
---

# Workspace Tool Registry — Setup Skill

## Purpose

Build or incrementally update `docs/workspace-tools.md` — the workspace-level registry of
available MCP tools, their access status, and workspace-specific context (e.g. which Figma
space or folder holds the project's documents) and each server's **capability** — `docs`,
`issues`, `code-host`, `design`, or `other`. The capability is what makes the pre-plan
vendor-neutral: `mcp-docs` works with any server classified `docs` (a wiki, a notes app, a cloud
drive, an enterprise search index) and `mcp-issues` with any server classified `issues`.

The registry also holds any custom **pre-plan specialists** the team wants beyond the built-in
`flow-discovery` — e.g. a "payments-domain" or "tax-compliance" specialist specific to this
project — **and** the project's own skills and agents (a repro skill that already boots this
stack, an agent that knows that framework better than the generic one). Skills and agents are both
catalogued because they complement each other: a skill may prepare the environment while an agent
does the investigation. The `/run` main session reads this registry during pre-plan routing
(`agentic/skills/run-pipeline/references/pre-plan-routing.md`). Whether each skill or agent
complements or replaces a built-in is decided per ticket during routing, not at setup time.

## Execution context

Run this skill in the **main session** (no subagent delegation). Discovery needs interactive
back-and-forth with the user; subagents cannot hold mid-task conversations.

After completing the workflow, confirm to the user that `docs/workspace-tools.md` has been updated
and remind them to re-run `/setup-workspace <name>` when a tool's config changes.

## Trigger & Input

- **Trigger:** `/setup-workspace [server-name ... | --specialist <name>] [--reset]` — arrives as `$ARGUMENTS`.
- **No args:** run setup for **all** servers declared in `.mcp.json`.
- **With server names:** re-run only the listed servers (incremental update).
- **`--specialist <name>`:** register or update **one** custom pre-plan specialist instead of an MCP server — see **Step 2 — Custom pre-plan specialists**. May be combined with server names in the same invocation; each is handled by its own step.
- **`--reset`:** wipe the registry and start fresh for all servers **and** registered specialists.

## Toolbox

- **Read, Write, Bash** — read `~/.claude/mcp.json` (global MCPs) and `.mcp.json` (project MCPs); write `docs/workspace-tools.md`.
- **All available MCP tools** — for health checks and discovery. Use whatever tool is callable
  for each server; do not assume a fixed list.

## Core principle: AI-driven, not hardcoded

There is **no per-tool script**. For each server the AI reasons about what operations exist,
probes them, and decides what to ask the user — based on what the tool actually returns, not on
a pre-written recipe. Different tools will yield different questions and different registry shapes.
The only invariant is the entry structure (see **Registry format** below).

---

## Workflow

### Step 0 — Bootstrap

1. **Discover declared MCP servers** from two sources (merge both, project wins on conflict):

   | Source | Path | Scope |
   |--------|------|-------|
   | Global | `~/.claude/mcp.json` → key `mcpServers` | available in all workspaces |
   | Project | `.mcp.json` in workspace root → key `mcpServers` | this workspace only |

   Read both files. If a server name appears in both, the project entry takes precedence (its
   command/args override the global one). The merged map is the **effective server list**.

   > **Note:** `~/.claude/settings.json` does **not** contain `mcpServers` — global MCPs live in
   > the separate `~/.claude/mcp.json` file, which is what `claude mcp add --global` writes to.

   If **neither file exists or both are empty**, warn:
   > "No MCP servers found in `~/.claude/mcp.json` (global) or `.mcp.json` (project).
   > Register servers with `claude mcp add --global <name> <command>` (global) or
   > `claude mcp add <name> <command>` (project-only), then re-run `/setup-workspace`."
   and **continue** to Step 2 (specialists, if asked) and Step 2b (project skills and agents). Do not
   stop — a workspace with no MCP still has project skills and agents worth registering.

   If only one source has servers, note it inline (e.g. "Found 5 global servers, no project
   `.mcp.json`.") and continue normally.

2. Read `docs/workspace-tools.md` if it exists — to know which servers are already registered
   and their last status (for incremental update and change detection).

3. Determine **target servers**: if `$ARGUMENTS` named specific servers, scope to those; otherwise
   all servers in the merged effective list.

4. Announce the plan to the user in one line: "Setting up N tool(s): [names] (global: X, project: Y).
   I'll probe each and ask only where your choice matters."

---

### Step 1 — Per-server loop (sequential, one server at a time)

For each target server:

#### 1a. Health check

Identify the simplest callable, read-only operation for this server from its tool list. Prefer,
in order: an identity call (`whoami`, `me`, `user info`), a health call (`health_check`, `ping`),
a resource listing (`list spaces`, `list projects`, `list workspaces`), or a one-word `search`.
Use the server name and any metadata in `.mcp.json` only as hints — decide from the tools the
server actually exposes.

If **all attempts fail** (auth error, timeout, tool not found): mark `access: no`, record the
error message in a `**Note:**` field, and **move to the next server** — do not block the whole
setup on one inaccessible tool.

#### 1b. Discovery

If accessible, run **1–3 additional operations** to understand what workspace-relevant context
the tool exposes. The goal: find the things a user would need to choose or confirm before the
tool is useful in a pipeline. Examples of discovery logic (illustrative, not prescriptive):

- **A docs server** — list the spaces, folders, workspaces, or databases the user can see.
- **An issue tracker** — list visible projects and note their key format.
- **A code host** — get the authenticated user's namespace; optionally list recent projects.
- **A design tool** — list files/projects the user can see; count them.
- **A search index with no enumerable structure** — confirm the identity; nothing to choose.

#### 1b′. Classify capability

From the server's tool list (and what discovery returned), set `Capability` — one or more of:

| Capability | The server can… | Used by |
|---|---|---|
| `docs` | search documents and read a document's content | `mcp-docs` (pre-plan and mid-run `REQUEST_MAIN: Docs`) |
| `issues` | fetch an issue by key/number with its comments, and search issues | `mcp-issues` (ticket capture and `REQUEST_MAIN: Issues`) |
| `code-host` | read repositories, branches, merge/pull requests | `mcp-gitlab` (mid-run and §9 Finish) |
| `design` | read design files | personas that consume designs |
| `other` | anything else | not used by the pipeline by default |

One server may have several (a suite that serves both a wiki and a tracker is `docs, issues`).
For `docs` and `issues`, also record the tool names the agents should call: `Search tool` and
`Read tool` (docs), `Fetch tool` and `Search tool` (issues), plus `Key pattern` for issues (the
key format discovery showed, e.g. `[A-Z][A-Z0-9]+-[0-9]+` or `#[0-9]+`). When the tracker needs a
separate step to download attachments, the command itself (redirects, auth, quoted paths) is
written in `WORKSPACE.md` under **Attachment download** → **Method**. In the registry
`Attachments` field, name only which environment variables hold credentials — never their
values, and never the redirect flags. When the fetch tool can return markdown, set
`Content format` to the parameter the tool expects (the Jira Cloud example is in
`WORKSPACE.md`). Show the classification to the user in 1c.

Discovery is **bounded**: stop after 3 operations or when you have enough to present to the user.
Never dump raw API responses into the registry.

#### 1c. Present findings & ask

Show the user a short, plain-language summary of what was found. Then ask **only the questions
where the user's answer will change future behaviour**. Skip questions when:

- There is only one option (nothing to choose).
- The tool needs no workspace-specific config (e.g. a search index after confirming access).
- The entry already exists and nothing has changed (offer "unchanged — keep?" instead).

**Format for each question:**
> Found in [Tool]: [list of options].
> Which one(s) should I register as primary for this workspace? (or "all of them"?)

Wait for the user's answer before proceeding to 1d.

#### 1d. Write entry

Write or update the `## <server-name>` section in `docs/workspace-tools.md` with the
information gathered. See **Registry format** below for the required structure.

Print a one-line confirmation: "✓ [server-name] registered."

---

### Step 2 — Custom pre-plan specialists (optional, `--specialist <name>`)

Only runs when the user passes `--specialist <name>` (or asks, in conversation, to add a
project-specific pre-plan specialist). This has nothing to do with MCP servers — it registers a
**custom** agent the team wants available to the pre-plan stage alongside the built-in
`flow-discovery`. It runs after `flow-discovery`, with that brief's file map as its anchor.

1. **Ask what it's for**, in plain language: "What should the `<name>` specialist ground tickets
   in? (e.g. 'payments domain rules', 'tax compliance constraints')" — one short sentence is
   enough; this becomes `Suggested use`.
2. **Ask whether an agent file already exists** for it under `agentic/agents/<name>-specialist.md`
   (or a project overlay path). If not, tell the user this registry entry alone does **not**
   create the agent — it only tells pre-plan routing to consider it; the agent file itself must
   exist (point them at `flow-discovery.md` as a template: read-only, never proposes a solution,
   evidence labels, bounded output).
3. **Write the entry** — see **Registry format** below (`## specialist: <name>`).
4. Print: "✓ specialist `<name>` registered. pre-plan routing will consider it starting next `/run`."

### Step 2b — Project skills and agents (always)

Runs on every invocation, including a server-only or `--specialist` run, and after `--reset`
(the rescan repopulates both sections). This does **not** ask the user whether a skill or agent
complements or replaces a built-in — that is decided per ticket during pre-plan routing. Catalog
**both**. A skill and an agent are different things and often complement each other.

1. **Find skill files.** Look for `SKILL.md` in these places, skipping any path that does not
   exist:
   - `.agents/skills/<name>/SKILL.md`
   - `.cursor/skills/<name>/SKILL.md`
   - for each child-repo directory listed under the `# --- clone-managed entries below` marker
     in `.gitignore` (one relative path per non-comment line): `<repo>/.agents/skills/<name>/SKILL.md`,
     `<repo>/.cursor/skills/<name>/SKILL.md`, and `<repo>/.claude/skills/<name>/SKILL.md`
2. **Find agent files.** Look for `*.md` agent definitions (frontmatter `name` + `description`) in:
   - `.agents/agents/<name>.md`
   - `.cursor/agents/<name>.md` (files only — not the `beacon/` directory)
   - the same two paths inside each child repo above, plus `<repo>/.claude/agents/<name>.md`
3. **Skip the framework.** Do not register `agentic/skills/`, `agentic/agents/`,
   `.cursor/skills/beacon/`, `.cursor/agents/beacon/`, or any file whose directory is named
   `beacon`. Those are the SDD generics, not the project's.
4. **Dedupe.** If the same frontmatter `name` appears in more than one of the paths above,
   register it once and keep the `.agents/` path when that copy exists.
5. **Read each file's frontmatter** (`name`, `description`) and the first part of the body
   (role and what it reads and writes — stop before long templates). If `name` is missing, use the
   directory name (skills) or the filename without `.md` (agents). `Suggested use` is the
   description, trimmed to one sentence. `Context` is up to four sentences: what it needs as
   input, what it writes, and which generic job it resembles (`repro`, `flow-discovery`, `issue-capture`, or `none`).
   Do not decide `replace` or `complement`. That stays with pre-plan routing.
6. **Write one `## skill: <name>` section per skill and one `## agent: <name>` section per
   agent** (see **Registry format**). If a previously registered file is gone, drop that section
   and say so in the final report.
7. Print one line each: "✓ skill `<name>` registered (`<path>`)." and "✓ agent `<name>` registered
   (`<path>`)." If a kind has none, say "No project skills found." or "No project agents found."
   and leave no sections of that kind.

### Step 3 — Final report

After all servers and specialists, print a summary table:

```
| Tool / specialist | Kind       | Status      | Key config                  |
|--------------------|-----------|-------------|------------------------------|
| figma              | mcp       | verified ✓  | Project: "Checkout UI Design"|
| wiki               | mcp: docs | verified ✓  | Space: ENG                   |
| tracker            | mcp: issues | verified ✓ | Projects: ABC, OPS           |
| payments-domain    | specialist| registered  | Grounds tickets in payments  |
| reproduce-issue    | skill     | registered  | Boots this stack and reproduces |
| order-investigator | agent     | registered  | Investigates this framework's failures |
```

Then remind:
> "Registry saved to `docs/workspace-tools.md`. Re-run `/setup-workspace <name>` anytime to
> update a specific tool, or `/setup-workspace --specialist <name>` to update a specialist entry.
> Project skills and agents are refreshed on every run. The registry is read automatically by
> the `/run` main session during pre-plan routing."

---

## Registry format (`docs/workspace-tools.md`)

Free-form Markdown. The file starts with a header block, then one section per registered
**MCP server** (`## <server-name>`), registered **custom pre-plan specialist**
(`## specialist: <name>`), discovered **project skill** (`## skill: <name>`), or discovered
**project agent** (`## agent: <name>`). Required fields per section; everything else is free-form.

```markdown
# Workspace Tools Registry
_Last updated: <YYYY-MM-DD> · Updated by: /setup-workspace_

---

## <server-name>

- **Status:** verified ✓   ← or: not accessible ✗ / skipped
- **Access:** yes           ← or: no
- **Capability:** docs, issues   ← one or more of: docs | issues | code-host | design | other
- **Scope:** <space / folder / project the user selected, or "all">
- **Search tool:** <tool name>      ← docs and issues
- **Read tool:** <tool name>        ← docs
- **Fetch tool:** <tool name>       ← issues
- **Key pattern:** <regex>          ← issues
- **Attachments:** <variable names, "returned inline", or "not available — see WORKSPACE.md Method">   ← issues
- **Content format:** <parameter that requests markdown, or "as returned">   ← issues
- **Suggested use:** <one sentence: when the pre-plan should use this tool>

<Free-form discovered context. Examples:>
- Discovered files / projects / spaces (list only what's relevant)
- User's selected primary resource (name + URL/key if applicable)
- Any notes about scope or limitations

---

## specialist: <name>

- **Agent file:** agentic/agents/<name>-specialist.md   ← or a project overlay path
- **Suggested use:** <one sentence: when pre-plan routing should include this specialist>

---

## skill: <name>

- **Path:** .cursor/skills/<name>/SKILL.md   ← workspace-relative path to that SKILL.md
- **Suggested use:** <one sentence from the skill's description>
- **Context:** <up to four sentences: inputs, outputs, and which generic job it resembles>

---

## agent: <name>

- **Path:** .agents/agents/<name>.md   ← workspace-relative path to that agent file
- **Suggested use:** <one sentence from the agent's description>
- **Context:** <up to four sentences: inputs, outputs, and which generic job it resembles>
```

**Required field semantics (MCP server sections):**

| Field | Values | Purpose |
|---|---|---|
| `Status` | `verified ✓` / `not accessible ✗` / `skipped` | Health check result |
| `Access` | `yes` / `no` | Whether the tool responded |
| `Capability` | `docs` / `issues` / `code-host` / `design` / `other` (one or more) | Which generic agent may use this server (see **1b′**) |
| `Scope` | free text | Where `mcp-docs` / `mcp-issues` search first |
| `Search tool` / `Read tool` / `Fetch tool` | tool names | The calls `mcp-docs` / `mcp-issues` make; optional — the agent falls back to the tool list |
| `Key pattern` | regex | How pre-plan routing recognizes this tracker's keys in ticket text |
| `Attachments` | variable names, or "returned inline", or "not available" | Where credentials live. The download command, including redirect flags, is `WORKSPACE.md` **Method** |
| `Content format` | parameter name, or "as returned" | How `mcp-issues` asks the tracker for markdown |
| `Suggested use` | one sentence | Read during pre-plan routing |

**Required field semantics (specialist sections):**

| Field | Values | Purpose |
|---|---|---|
| `Agent file` | path | Where the orchestrator finds the agent to delegate `Task(...)` to |
| `Suggested use` | one sentence | Read during pre-plan routing to decide if this ticket needs it |

There is no `Status`/`Access` for a specialist entry — unlike MCP servers, there's nothing to
health-check; the entry either exists (and its agent file is assumed to exist) or it doesn't.

**Required field semantics (project skill and project agent sections):**

| Field | Values | Purpose |
|---|---|---|
| `Path` | workspace-relative path | Where the orchestrator finds the procedure (skill) or the persona (agent) |
| `Suggested use` | one sentence | Short label. Routing reads this with `Context`. |
| `Context` | up to four sentences | What it needs, what it writes, and which generic job it resembles. Pre-plan routing uses this to choose `replace`, `complement`, or `skip`. Setup does not make that choice. |

**Suggested use examples (adapt to what was discovered):**
- "Activate when PRD involves UI, screens, or component design in web-ui."
- "Activate when ticket involves webhook retry logic or order retention rules."
- "Search here for design docs and flow descriptions of the services in this workspace."
- *(specialist)* "Activate when the ticket touches payment processing or billing cycles."
- *(skill)* "Boots this project's services and reproduces the reported issue end to end."
- *(agent)* "Investigates failures in this project's framework once the environment is up."

---

## Guardrails

- **Never store credentials, tokens, or API keys** in the registry — only names, keys, and URLs.
- **Never overwrite a verified entry with a failed probe** without asking the user. If a tool
  that was `verified ✓` now fails, surface this explicitly: "Tool X was verified before but
  failed today — keep old entry or mark as not accessible?"
- **Full rewrite on write** — rewrite the whole `docs/workspace-tools.md` file (not append) to
  avoid stale partial entries from previous runs.
- **No assumptions about importance** — do not decide which tool is "primary" without asking.
- **Incremental by default** — if `$ARGUMENTS` names specific servers, touch only those entries;
  leave others unchanged.
- **If `docs/` does not exist**, create it before writing.
- **Source annotation** — in each registry entry, note whether the server came from `global` or `project` config. This helps the user know where to edit if they want to remove a server.
- **Specialist entries never fabricate an agent.** Registering `## specialist: <name>` only tells pre-plan routing to consider it; this skill does **not** create `agentic/agents/<name>-specialist.md` for the user. If the file doesn't exist yet, say so plainly and point at `flow-discovery.md` as a template.
- **Skill and agent entries are a catalog, not a routing decision.** Do not ask the user, and do not write, whether one complements or replaces a built-in. Record path and description only. Pre-plan routing decides that per ticket. Do not drop agents because skills were found, or the reverse — they are complementary.
