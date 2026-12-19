---
name: run
disable-model-invocation: true
description: Orchestrate the full SDD+GSD pipeline (PRD → Spectech → Tasks → implement → review → QA → summary) via the run-pipeline skill.
argument-hint: "<ticket-folder-or-jira-key> [idea] [flags]"
---

The user invoked `/run`. You are the ORCHESTRATOR in this main conversation loop — there is NO `run` subagent.

1. **Invoke the `run-pipeline` skill** (`beacon-sdd:run-pipeline` with the Skill tool, or Read `${CLAUDE_PLUGIN_ROOT}/skills/run-pipeline/SKILL.md`) and follow it as authoritative for the full workflow. Do not rely on memory alone on the first turn of a new `/run`.
2. Treat `$ARGUMENTS` as `<ticket-folder-or-jira-key> [idea] [flags]` (flags like `--review`, `--skip`, `--branch`, `--resume`, `--confidence N`, `--max-iterations N`, `--manual`, `--model-strategy`, `--budget`). The primary argument is a ticket-folder path (`docs/specs/{YYYY-MM-DD}-ticket-{slug}/`) or a Jira key that resolves to/creates one — never a single `spec.md` path.
3. Delegate each step with the Task tool: `Task(prd)`→`Task(spectech)`→`Task(tasks)` (the required front end — no `Task(plan)`), `Task(dev|sre|data)`, reviewers, `Task(qa)`, `Task(summary)`, `Task(scrum)`, and the pre-plan stage (`Task(flow-discovery)`, `Task(repro-specialist)`, `Task(pre-plan-reviewer)`, registry-driven `Task(mcp-docs|mcp-issues)`) — ONLY from this main session (flat orchestration; personas never nest Task).
4. Enforce branch consent, gates, and confidence thresholds per the skill. NEVER auto-commit/push/MR without explicit user consent (see the Git/GitLab guardrails in CLAUDE.md and the skill's §9 Finish).
5. Track gates in session memory (`beacon/scripts/tools/session-memory.sh`).
