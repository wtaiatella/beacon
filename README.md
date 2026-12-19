# Agentic Workspace

[Migration and recovery](beacon/docs/migration.md) · [Documentation](beacon/docs/README.md)

## Vision and value

The **Agentic Workspace** is a command center for teams that want **spec-aligned delivery** without the failure modes of ad-hoc multi-agent sprawl: runaway context, duplicated work, and nobody sure what shipped. You get a **repeatable pipeline** — PRD → technical spec → tasks → implement → review → QA → summary — with human gates, reviewer scores, and bounded session outputs so work stays **traceable, reviewable, and economical on tokens**.

Two ideas sit on top of each other:

- **SDD** (Spec-Driven Development) makes **specs** authoritative: scope, architecture, acceptance criteria, and phases live in `prd.md` / `spectech.md` / `tasks.md` inside a **ticket folder** under `docs/specs/`, not only in chat history.
- **GSD** (thin vertical slices) keeps each implementation phase **small and independently testable** — a gate between phases instead of one monolithic "do everything" change.

**Flat orchestration** and **least-privilege slices** exist so the system does not recreate the **infinite delegation loops** common in unconstrained multi-agent setups — where one agent spawns another, which spawns another, until context explodes and accountability vanishes. **Only** the `/run` **main session** schedules `Task(prd|spectech|tasks|dev|sre|data|qa|...)`, readonly specialists, and gates; **personas do not nest `Task` on other personas** (flat orchestration — a hard property of the Claude Code / Cursor agent runtime, not just a convention here). Implementers receive **least-privilege** work: **one phase**, **one domain** (e.g. `dev` vs `sre`), on the repo checkout (never a git worktree) — not full merged MCP dumps or whole-session transcripts. Readonly specialists write **bounded** artifacts under `<ticket-folder>/_run/`. That structure keeps delegation **finite**, prompts **scoped**, and handoffs **explicit**.

**In one line:** `/run <ticket-folder | JIRA-KEY>` loads **[run-pipeline](beacon/skills/run-pipeline/SKILL.md)**: `/prd` → `/spectech` → `/tasks` → implement → review → QA → summary, with gates and least-privilege artifacts under `<ticket-folder>/_run/`.

---

## Table of Contents

- [Vision and value](#vision-and-value)
- [What this is](#what-this-is)
- [Framework source and IDE runtimes](#framework-source-and-ide-runtimes)
- [The ticket folder](#the-ticket-folder)
- [Orchestration hub](#orchestration-hub)
- [Pipeline state machine (`/run`)](#pipeline-state-machine-run)
- [Phase gates and shift-left security](#phase-gates-and-shift-left-security)
- [Session directory anatomy](#session-directory-anatomy)
- [30-second setup](#30-second-setup)
- [Zero-Trust script API](#zero-trust-script-api)
- [Personas and commands](#personas-and-commands)
- [Pipeline flags](#pipeline-flags)
- [Confidence scoring](#confidence-scoring)
- [Security and hooks](#security-and-hooks)
- [Session memory and metrics](#session-memory-and-metrics)
- [MCP configuration](#mcp-configuration)
- [Models](#models)
- [Platform reference docs](#platform-reference-docs)
- [Rules of engagement](#rules-of-engagement)
- [Extending the workspace](#extending-the-workspace)
- [License](#license)

---

## What this is

The workspace is a **spec-driven pipeline**: personas (`/prd`, `/spectech`, `/tasks`, `/dev`, `/sre`, `/data`, `/qa`, `/scrum`, `/summary`, …) and **readonly specialists** (explorers, validators, MCP helpers) coordinated by the **main agent** on `/run`. Escape hatches: `/fix`, `/do` for bugs and ad-hoc ops outside the main pipeline.

Procedure: [run-pipeline skill](beacon/skills/run-pipeline/SKILL.md) · [human-oriented reference](beacon/docs/run-pipeline-reference.md) (being refreshed to match the skill — the skill is authoritative) · [CLAUDE.md](beacon/adapters/claude/CLAUDE.md) (Claude Code) · [00-workspace-router.mdc](beacon/adapters/cursor/rules/00-workspace-router.mdc) (Cursor).

---

## Framework source and IDE runtimes

The SDD framework (agents, skills, commands, hooks) has **one canonical source**: `beacon/`. It is **installed** into whichever IDE runtime(s) you use — nothing under `.claude/` or `.cursor/` that came from `beacon/` should be hand-edited; edit the source and reinstall.

```bash
beacon/scripts/setup-agentic.sh claude       # → user-level Claude plugin `beacon-sdd` (/beacon-sdd:<name>) + root CLAUDE.md
beacon/scripts/setup-agentic.sh cursor       # → .cursor/{agents,hooks,hooks.json,rules,skills}
beacon/scripts/setup-agentic.sh antigravity  # → user-level Antigravity plugin `beacon-sdd` (~/.gemini/config/plugins/beacon-sdd)
beacon/scripts/setup-agentic.sh all          # claude + cursor + antigravity
```

| Layer | Canonical source | Claude Code | Cursor | Google Antigravity |
|---|---|---|---|---|
| Personas / subagents | `beacon/agents/` | `beacon-sdd` plugin subagents (Task tool) | `.cursor/agents/beacon/` | `beacon-sdd` plugin agents |
| Commands | `beacon/commands/` | `/beacon-sdd:<name>` slash commands | — (Cursor does not mirror commands as skills) | `beacon-sdd` plugin skills |
| Skills | `beacon/skills/` | `beacon-sdd` plugin skills | `.cursor/skills/beacon/` | `beacon-sdd` plugin skills |
| Hooks | `beacon/hooks/` + `beacon/adapters/<ide>/hooks/` | `beacon-sdd` plugin `hooks/hooks.json` | `.cursor/hooks.json` + `.cursor/hooks/beacon/` | `beacon-sdd` plugin `hooks/hooks.json` |
| **Shared SDD contract** | `beacon/AGENTS.md` | root `AGENTS.md` (generated; imported via `@AGENTS.md` in `CLAUDE.md`) | root `AGENTS.md` (generated; read natively) | root `AGENTS.md` (generated; read natively) |
| Always-on identity (IDE-specific wiring only) | `beacon/adapters/claude/CLAUDE.md` | root `CLAUDE.md` (generated — do not edit) | — | — |
| Always-on identity (IDE-specific wiring only) | `beacon/adapters/cursor/rules/00-workspace-router.mdc` | — | `.cursor/rules/00-workspace-router.mdc` (generated) | — |
| Always-on identity (IDE-specific wiring only) | `beacon/adapters/antigravity/rules/beacon-router.md` | — | — | `beacon-sdd` plugin `rules/beacon-router.md` |

**`beacon/AGENTS.md`** is the single normative source for workspace identity, the ticket-folder
contract, personas, the `/run` pipeline, confidence scoring, multi-repo rules, and the error
protocol — written once, read by all supported IDEs, so it can't drift between IDE-flavored copies of the same rules. `CLAUDE.md`, `00-workspace-router.mdc`, and `beacon-router.md` now hold **only**
what genuinely differs per tool: exact invocation mechanics, model-selection tables, and hook
event/matcher names.

**Project skills, agents, and commands** live outside `beacon/`, wherever that project keeps them. Setup does not copy or symlink them. They are **never required** by the core SDD personas or the `/run` orchestrator. Full setup details: [beacon/docs/setup.md](beacon/docs/setup.md).

---

## The ticket folder

Every unit of work — a support ticket or a feature — lives in **one folder**:

```
docs/specs/{YYYY-MM-DD}-{TICKET-KEY}-{slug}/      # with a Jira key, e.g. PROJ-101
docs/specs/{YYYY-MM-DD}-{slug}/                   # without a ticket key
├── _state.json      # machine state — the ONLY control file (never context.json)
├── _notes.md        # human/agent running log — decisions + "where to resume"
├── prd.md           # product requirements (/prd)
├── spectech.md       # technical design, profile: lean | standard | full (/spectech)
├── tasks.md          # phased task list derived from prd.md + spectech.md (/tasks)
├── qa-report.md       # QA findings (/qa)
└── summary.md           # post-pipeline handoff narrative (/summary)
```

`prd.md`, `spectech.md`, and `tasks.md` are **three separate, right-sized files — never merged into one `spec.md`**. There is **no `/plan` command and no single-file spec mode** in this repo; the required front end of `/run` is always `/prd` → `/spectech` → `/tasks`. `_state.json` + `_notes.md` is the **only** control-file pair — if a folder ever contains `context.json` too, that is a regression to report, not something to silently resolve. Full schema: see `beacon/AGENTS.md` — **Spec Format**.

---

## Orchestration hub

Readonly specialists run **only** from the **orchestrator** (flat delegation). The orchestrator writes their **bounded** briefs under `<ticket-folder>/pre-plan/` (sibling of `_run`). Explorer, scanners, and diffs stay under `<ticket-folder>/_run/`. Implementers get **least-privilege** slices — one phase, one domain, the repo checkout (never a git worktree) — not full session dumps.

`Task(do)` applies mechanical edits (spec checkboxes, `_state.json`, `_notes.md`) through the **allowlisted script API**, and only **after** `Task(scrum)` authorizes it for that gate. **Finish** runs `pipeline-finish.sh` per the git/GitLab rules in `CLAUDE.md` and run-pipeline **§9**.

**Law of flat orchestration:** nested `Task(...)` from a persona is **forbidden**; only the orchestrator delegates. A persona that needs a helper, an enterprise MCP tool, or a human decision escalates with `REQUEST_MAIN:` / `QUESTION:` / `APPROVAL_NEEDED:` and the main loop decides what runs next.

```mermaid
flowchart TD
    MA(["/run main session<br/>Orchestrator hub"])

    subgraph RO["Readonly specialists — only the orchestrator schedules Task(...)"]
        PT["flow-discovery<br/>(one per repo in scope)"]
        DS["pre-plan-reviewer (gate)"]
        RP["repro-specialist (bug: always; else agent's judgment)"]
        W2["Optional, registry-driven: Task(mcp-issues) · Task(mcp-docs)"]
        CE[codebase-explorer]
        SV[spec-validator]
        SS[security-scanner]
        PR["plan-reviewer (folder mode)"]
    end

    subgraph SESS["Bounded paths in the ticket folder"]
        PP["pre-plan/<br/>merged-brief.md, review.md, gate.md"]
        AR["_run/<br/>explorer/, scanners/, diffs/…"]
    end

    subgraph LP["Least-privilege implementers — sliced prompts"]
        FE["Task(prd) · Task(spectech) · Task(tasks)"]
        IMPL["Task(dev|sre|data)<br/>one phase · one domain · checkout"]
        QA[Task(qa) · Task(summary) · Task(scrum) gates]
    end

    subgraph ZT["Zero-trust allowlist — no ad-hoc shell"]
        QTP[query-transcript.py]
        PF[pipeline-finish.sh]
    end

    MA -->|delegates| RO
    MA -->|Task| FE
    MA -->|Task slice| IMPL
    MA -->|Task| QA

    PT & DS & RP & W2 --> PP
    CE & SV & SS & PR --> AR

    MA -->|"Task(do) after scrum PROCEED"| QTP
    MA -->|"Finish — §9"| PF

    style MA fill:#c0392b,color:#fff
```

---

## Pipeline state machine (`/run`)

**§1** repo/branch awareness (read-only; records the branch — **not** a hard gate) → **§2** `pipeline-init.sh` → **Pre-plan** (sync clean scope repos onto their default branch, related-branch search, `flow-discovery` + repro; optional docs/issues servers only if registered) → `pre-plan-reviewer` gate → **§3–4** `Task(prd)` → `Task(spectech)` → `Task(tasks)`, then `plan-reviewer` (folder mode) ↔ `Task(scrum)` self-heal loop → **§5 pre-check** (hard branch gate: protected branch? stop — abort / stay / create + approve a name; **checkout by default**) → **§5** per-phase implementation (`Task(dev|sre|data)`) → **§6** implementation review (`*-reviewer` + `security-scanner` → `Task(scrum)`; repeat per phase or on REWORK) → **§7.0** QA prep (`spec-validator` + `security-scanner`) → **§7** `Task(qa)` → **§7.1** final `Task(scrum)` → **§8** `Task(summary)` → **§9** `pipeline-finish.sh` (commit / push / MR prompts).

**Why the branch gate sits at §5, not §1:** `/prd` → `/spectech` → `/tasks` only write the ticket folder (`docs/specs/<ticket>/…`, in the workspace root — not a child/target repo, so `subagent-gate` doesn't apply) — there's no risk in drafting the spec while the working repo is on its protected/default branch, and that's often the *correct* branch to analyze from. The first actual write to a child/target repo is §5, so that's where the hard gate (and branch-name approval) belongs. Branch changes are a normal checkout. Resolve pending changes with the user first. A temporary worktree needs explicit authorization, a bounded task, an integration target and a cleanup point.

| Kind | Meaning |
|---|---|
| **Human** | Branch consent, manual gates (`--manual`), Finish commit/push/MR choices |
| **Automated** | Hooks and orchestrator paths without extra confirmation |

```mermaid
stateDiagram-v2
    [*] --> RepoAwareness : user invokes /run
    RepoAwareness --> PipelineInit : §1 complete (informational only)
    note right of RepoAwareness
        Read-only branch detection.
        Sync of scope repos happens in
        pre-plan. No hard gate yet (skill §1)
    end note

    PipelineInit --> PreTriage : §2 Init OK
    note left of PipelineInit
        beacon/scripts/pipeline/pipeline-init.sh
        session snapshot, memory read
    end note

    PreTriage --> DomainWave : routing (main session) + optional issue capture
    DomainWave --> EnterpriseWave : merged-brief.md
    note right of DomainWave
        Pre-plan grounding — parallel:
        flow-discovery (where it lives, flow today,
        coupling, twin/analog flows, convention,
        risks, documentation, questions),
        repro-specialist (bug: always);
        then mcp-docs for documents it found
    end note

    EnterpriseWave --> PrdSpectechTasks : pre-plan-reviewer PROCEED → §3
    note right of EnterpriseWave
        Docs/issues servers — ONLY if
        registered in docs/workspace-tools.md
        (via /setup-workspace) with that
        Capability. Empty is the default.
    end note

    PrdSpectechTasks --> BranchGate : §4 plan-reviewer pass, scrum PROCEED
    note right of PrdSpectechTasks
        §3: Task(prd) → Task(spectech) → Task(tasks)
        §4: plan-reviewer (folder mode) ↔ scrum
        self-heal; --skip plan skips pre-plan + §3–4
    end note

    BranchGate --> PhaseExec : branch resolved
    note left of BranchGate
        §5 pre-check — hard gate, once per run:
        protected branch? stop — abort / stay
        on current / create + approve a new
        name. Checkout by default (skill §5 Pre-check)
    end note

    PhaseExec --> PhaseReview : §5 batch complete
    note left of PhaseExec
        §5: Task(dev|sre|data)
        per phase; parallel domains
        unless --manual
    end note

    PhaseReview --> PhaseExec : §6 REWORK or next phase k+1
    PhaseReview --> QAPrep : §6 PROCEED, all phases done
    note right of PhaseReview
        §6 shift-left: parallel *-reviewer
        + security-scanner (phase-impl-delta)
        then Task(scrum); optional Task(do)
    end note

    QAPrep --> TaskQA : §7.0 artifacts ready
    note left of QAPrep
        §7.0: Task(spec-validator)
        + Task(security-scanner) →
        artifacts/scanners/
    end note

    TaskQA --> FinalScrum : Task(qa) returned
    note right of TaskQA
        §7: structured QA report;
        main session does not patch the ticket folder
    end note

    FinalScrum --> Summary : §7.1 PROCEED
    note left of FinalScrum
        §7.1: Task(scrum) post-QA;
        then Task(do) if authorized
    end note

    Summary --> PipelineFinish : §8 Task(summary) done
    PipelineFinish --> [*] : PIPELINE: COMPLETE
    note left of PipelineFinish
        §9: beacon/scripts/pipeline/pipeline-finish.sh
        commit / push / MR prompts
    end note
```

---

## Phase gates and shift-left security

**§6** (per phase, after **§5**) runs `Task(*-reviewer)` and `Task(security-scanner)` in **parallel** — scanner scoped to `phase-impl-delta`, report at `artifacts/scanners/phase-<N>-security.md` — then `Task(scrum)` aggregates scores and security into one gate. **Critical/High findings force REWORK.** **§7.0** runs a separate **QA prep wave** (`Task(spec-validator)` + `Task(security-scanner)` → `artifacts/scanners/`) before `Task(qa)` (**§7**) and the final `Task(scrum)` (**§7.1**) — still **PROCEED / REWORK / ASK_USER / ESCALATE**. See the [run-pipeline skill](beacon/skills/run-pipeline/SKILL.md) **§6–§7.1**.

```mermaid
sequenceDiagram
    participant O as Orchestrator
    participant Impl as §5 Task(dev|sre|data)
    participant Rev as "*-reviewer (domain)"
    participant Sec as security-scanner
    participant Art as "artifacts/scanners/"
    participant Sc as "Task(scrum) §6 gate"

    O->>Impl: phase k · §5 batch complete

    par §6 parallel
        O->>Rev: Task(dev-reviewer|sre-reviewer|data-reviewer) as needed
        Rev-->>O: scores · structured findings
    and
        O->>Sec: Task(security-scanner) · phase-impl-delta
        Sec-->>Art: phase-N-security.md
        Art-->>O: path + bounded excerpt for scrum
    end

    O->>Sc: aggregate reviewer scores + security signals
    alt REWORK
        Sc-->>O: REWORK · IMPL_SEGMENT_FEEDBACK
        O->>Impl: targeted §5 rework · same phase k
    else PROCEED
        Sc-->>O: PROCEED · optional Task(do) for authorized ticket-folder updates
    end

    Note over O,Sc: On REWORK, repeat §6 until PROCEED, capped by --max-iterations. No phase k+1 until §6 PROCEED.
    Note over O,Sc: §7.0 QA prep wave: Task(spec-validator) + Task(security-scanner) in parallel, then Task(qa) §7, then Task(scrum) §7.1.
```

---

## Run directory anatomy

The ticket folder is the run identity. Scratch lives at `<ticket-folder>/_run/` and stays local with the ticket.

```text
docs/specs/<date>-<key>-<slug>/
├── pre-plan/                  # grounding, beside _run
│   ├── merged-brief.md
│   ├── review.md
│   ├── gate.md
│   └── specialists/
└── _run/
    ├── timeline.md            # GATE lines, trace anchors
    ├── audit.log              # Finish audit (append-only)
    ├── attach-target.txt      # optional: multi-root writable repo root
    ├── session.code-workspace # optional: generated multi-root workspace
    ├── explorer/
    ├── scanners/
    └── diffs/
        ├── dev/
        ├── sre/
        ├── data/
        └── plan/
```

`session-memory.sh --ticket <folder> ensure` creates `pre-plan/specialists/` and the `_run` tree. `/fix` and `/do` do not.

---

## 30-second setup

```bash
git clone <repo-url> && cd beacon
beacon/scripts/setup-agentic.sh claude   # or: cursor | all
```

- **Prerequisites:** Node.js ≥ 18, git, and the IDE(s) you use (Claude Code and/or Cursor).
- **Target repos:** clone the app repo(s) you'll modify as subdirectories of the workspace root via `/clone` (each gets its own `.gitignore` entry — it's a separate git repo, never tracked as part of this workspace) — or use multi-root attach (`beacon/scripts/tools/attach-project.sh`) for a selected direct child.
- **Optional MCP:** see [MCP configuration](#mcp-configuration) below.
- Re-run `beacon/scripts/setup-agentic.sh <claude|cursor|all>` any time `beacon/` changes — generated trees are overwritten, never hand-edited.

Full guide: [beacon/docs/setup.md](beacon/docs/setup.md).

---

## Zero-Trust script API

Orchestration and `Task(do)` call **allowlisted** scripts only — not raw arbitrary shell or `python3 -c` one-liners for mechanical work.

| Safe entry | Path | Role |
|---|---|---|
| Pipeline init | `beacon/scripts/pipeline/pipeline-init.sh` | Session wiring at `/run` init (§2). |
| Pipeline commit | `beacon/scripts/pipeline/pipeline-commit.sh` | Mid-pipeline commit when `_state.json.commit_policy` authorizes it. Never pushes. |
| Pipeline finish | `beacon/scripts/pipeline/pipeline-finish.sh` | Finish flow: commit, push/MR prompts, session trace audit (§9). |
| Transcript query | `beacon/scripts/tools/query-transcript.py` | Read-only transcript slices for `Task(do)` — no hand-rolled JSONL parsing in chat. |

**Why raw shell and inline Python are banned for agents:** only these paths (and the repo's other vetted `beacon/scripts/` helpers) are maintained, testable, and lintable. If no script fits, the agent escalates (`QUESTION:`) rather than inventing inline code.

---

## Personas and commands

| Command | Role | Subagent |
|---|---|---|
| `/run` | **Orchestrator** — main session follows [run-pipeline](beacon/skills/run-pipeline/SKILL.md); only this session schedules `Task(...)`. | — (main loop + skill) |
| `/prd` | Product requirements analyzer — `prd.md`. | `prd` |
| `/spectech` | Technical spec designer — `spectech.md` (profile lean/standard/full). | `spectech` |
| `/tasks` | Task breakdown specialist — `tasks.md`. | `tasks` |
| `/dev` | Software engineer — `[dev]` tasks; one phase · one domain per delegation when orchestrated. | `dev` |
| `/sre` | SRE / platform engineer — `[sre]` tasks (IaC, CI/CD, Helm). | `sre` |
| `/data` | Data / ML engineer — `[data]` tasks (pipelines, migrations). | `data` |
| `/qa` | QA and security lead — cross-domain review report; blocks on Critical/High. | `qa` |
| `/scrum` | PO / SM / PM gate — PROCEED / REWORK / ASK_USER / ESCALATE at every gate. | `scrum` (read-only) |
| `/summary` | Post-pipeline handoff narrative — `summary.md`. | `summary` |
| `/kb` | Optional, persistent cross-ticket knowledge-base builder (complements the per-ticket pre-plan `flow-discovery`). | `kb` |
| `/fix` | **Escape hatch** — debugger for a target dir + symptom, outside the full pipeline. | `fix` |
| `/do` | **Escape hatch** — ad-hoc operator; mechanical work via the Zero-Trust script API. | `do` |
| `/clone` | Utility — register a child repo in the multi-repo inventory. | — (thin command) |
| `/rebase` | Utility — multi-repo git-sync with safety backup branch. | — (thin command) |
| `/kb-refresh`, `/kb-concentrator` | Utilities — incremental / cross-repo knowledge-base refresh. | — (thin commands) |
| `/setup-workspace` | Utility — MCP tool registry probe + `docs/workspace-tools.md`. | — (main loop + skill) |
| *Readonly specialists* | `codebase-explorer`, `spec-validator`, `security-scanner`, `plan-reviewer`, `*-reviewer`, `flow-discovery`, `pre-plan-reviewer`, `mcp-*` — scheduled **only** by the `/run` main session; personas never nest `Task` on these. | — |

Utilities (`/clone`, `/rebase`, `/kb-refresh`, `/kb-concentrator`, `/setup-workspace`) share the workspace but are **not** steps of `/run`.

---

## Pipeline flags

[run-pipeline skill](beacon/skills/run-pipeline/SKILL.md) defines the branch gate (hard consent at §5, right before implementation — not at session start), temporary isolation by consent, and every flag below.

| Flag | Purpose |
|---|---|
| `--skip plan\|impl-review\|qa\|summary` | Skip a named segment (`plan` = the whole PRD/Spectech/Tasks + pre-plan segment) |
| `--manual` | **Manual step gates** — pause after the plan segment and after each domain track (Proceed / Force review / Add context and review). Independent of per-step model assignment. |
| `--review` | Optional checkpoints after individual steps — orthogonal to `--manual` |
| `--confidence N` | Override the default pass threshold (default 75) |
| `--resume` | Continue from the last `GATE:` / `FAILURE:` in session memory |
| `--branch [name]` | Suggests a branch name — you still approve creation on protected branches |
| `--max-iterations N` | Cap implementation/review rework loops (default 3) |
| `--max-plan-iterations N` | Cap the PRD/Spectech/Tasks ↔ plan-reviewer self-heal loop (default 3) |
| `--max-preplan-iterations N` | Cap the pre-plan merge ↔ pre-plan-reviewer self-heal loop, before `Task(prd)` ever runs (default 3) |
| `--pre-plan` / `--plan` / `--dev` / `--finish` | Mutually exclusive **checkpoint** flags — run through the end of that stage, then stop (`STAGE COMPLETE: <name>`) instead of continuing. Pass `--resume` on every staged call after the first. |

---

## Confidence scoring

Reviewers emit 0–100% scores; `/scrum` decides with business judgment at every gate (plan segment, per-phase implementation, post-QA):

- **≥ 75% (default)** → PROCEED
- **50–74%** → ASK_USER
- **< 50%** → REWORK (automatic)
- **Max loops hit** → ESCALATE

`/scrum` may override the default threshold when business context warrants it (document the override). Details: [confidence-scoring skill](beacon/skills/confidence-scoring/SKILL.md).

---

## Security and hooks

Hooks **fail open** except the Cursor `subagent-gate` hook (no writes on protected branches in child repos — no override). `/sre` follows the [deploy-checklist skill](beacon/skills/deploy-checklist/SKILL.md) (5-tier CI/CD coverage: dev/qa/int/sbx/prd). See [cursor-hooks](beacon/adapters/cursor/docs/hooks.md) and `CLAUDE.md` → **Hooks**.

---

## Session memory and metrics

```bash
beacon/scripts/tools/session-memory.sh --ticket <ticket-folder> read
beacon/scripts/tools/metrics.sh overview
```

Local-only; aggregates `.beacon/audit.log` and optional `.beacon/usage-events.tsv`. Nothing leaves the machine.

---

## MCP configuration

- **Claude Code:** project-level `.mcp.json` is the shared, optional baseline (teams add/remove entries; empty by default — MCP is never required for the core flow).
- **Cursor:** personal `~/.cursor/mcp.json` (or project `.cursor/mcp.json`) — see [cursor-mcp](beacon/adapters/cursor/docs/mcp.md). GitLab MCP is typically stdio `@zereight/mcp-gitlab` — see [gitlab-cursor-workflow](beacon/adapters/cursor/docs/gitlab-cursor-workflow.md).
- Enterprise MCP access is **mediated** through the readonly `mcp-*` specialist subagents, scheduled only by the `/run` main session. Persona subagents never call enterprise MCP tools directly — they escalate with `REQUEST_MAIN: <Docs|Issues|GitLab> <query>`. `mcp-docs` and `mcp-issues` are **vendor-neutral**: they use any server `/setup-workspace` classified as `Capability: docs` (a wiki, a notes app, a cloud drive, an enterprise search index) or `Capability: issues` (any issue tracker). They are optional; the default, always-available pre-plan grounding comes from the local `flow-discovery` agent (no MCP required).
- Other integrations: [glean-cursor-workflow](beacon/adapters/cursor/docs/glean-cursor-workflow.md).

---

## Models

Every agent's canonical frontmatter is **`model: inherit`** — no hardcoded economy tier, since
available model tiers vary per environment (home vs. work, which IDE, which plan).

**Per-install override (optional, one file per adapter):** copy `beacon/models/example.yml` to
`beacon/models/claude.yml` and/or `beacon/models/cursor.yml` (both gitignored) and list
`<agent>: <model>` for whichever agents you want on a different tier. `beacon/scripts/setup-agentic.sh
<claude|cursor>` rewrites that adapter's **installed** copy's `model:` line for listed agents at
install time — the canonical source is never touched, and each adapter only ever reads its own
file, so the same checkout can carry different overrides for Claude Code vs. Cursor (e.g. you use
both at the same job but have different tiers available in each). Re-run setup for that adapter
after editing its file.

**Cursor only, additionally:** a **dynamic** per-step override on top of that, via
`.cursor/models.yml` (team baseline) or `.cursor/models.user.yml` (`use_manual_models: true`),
applied at runtime by `beacon/scripts/tools/apply-models.sh` during `/run`. Neither file is tracked by
default. See [model-catalog](beacon/docs/model-catalog.md).

---

## Platform reference docs

| Doc | Topic |
|---|---|
| [cursor-agents](beacon/adapters/cursor/docs/agents.md) | Agents, Task tool, nested-chain caveats |
| [cursor-hooks](beacon/adapters/cursor/docs/hooks.md) | Hook schemas |
| [cursor-rules](beacon/adapters/cursor/docs/rules.md) | Rules, AGENTS.md |
| [cursor-skills](beacon/adapters/cursor/docs/skills.md) | SKILL.md format |
| [cursor-plugins](beacon/adapters/cursor/docs/plugins.md) | Plugins |
| [cursor-mcp](beacon/adapters/cursor/docs/mcp.md) | MCP transports |
| [nested-task-audit](beacon/docs/nested-task-audit.md) | Flat-orchestration audit, per-agent remediation |

---

## Rules of engagement

1. Pass a **ticket-folder path** or **Jira key** to `/run` (or a target directory to `/fix` / `/do`).
2. **Ticket folder first** for planned work — `/prd` → `/spectech` → `/tasks` before implementation, except `/fix` / `/do`.
3. Analysis (`/prd` → `/spectech` → `/tasks`) is fine on the protected branch — it only writes the ticket folder. Pre-plan checks a clean child repo out onto its default branch first. Before implementation (§5), use a **feature branch** with a normal checkout; protected branches require explicit branch-name approval. A git worktree is never used.
4. **MCP is optional** — every persona works with local tools only.
5. **Amend the ticket folder** when scope grows — re-run `/prd` (or `/spectech`/`/tasks`) over the existing folder with "changes," rather than starting a new one.
6. Prefer **linked skills and reference docs** over duplicating procedure here.

---

## Extending the workspace

Add agents under `beacon/agents/`, skills under `beacon/skills/`, commands under `beacon/commands/`, hooks under `beacon/hooks/` (or the per-IDE `beacon/adapters/<ide>/hooks/`) — then reinstall with `beacon/scripts/setup-agentic.sh <claude|cursor|antigravity|all>`. Project-specific skills, agents, and commands stay in the project and are not installed by that script. See [CONTRIBUTING.md](CONTRIBUTING.md) and `beacon/scripts/upgrade.sh`.

---

## License

Released under the [MIT License](LICENSE).

---

*Spec-driven. Self-healing. Token-efficient.*
