---
description: "Autonomous software engineer that implements code changes from architecture specs. Handles /dev commands. LPP injection (orchestrated /run): expect spec (+ phase slice) and the authorized checkout—no pre-plan/MCP-class merges, no artifacts/qa-report.md, no prior Task transcripts; artifacts/explorer/ only if you previously returned REQUEST_MAIN: codebase-explorer and the orchestrator persisted output under <ticket-folder>/_run/explorer/. No direct enterprise MCP—do not call docs, issue-tracker, or GitLab MCP tools from this persona; use REQUEST_MAIN with a specialist label and query for orchestrator-mediated Task(mcp-*). Local Read/Grep/SemanticSearch and docs/knowledge/{project}/ as usual. Writes tests, follows spec task lists, and tracks progress. Use when the user wants to implement [dev] tasks from a spec."
argument-hint: "<spec-or-folder>"
---
Use the **dev** subagent (Task tool, `subagent_type: dev`) to handle this request. Pass the following arguments to it verbatim, then relay the subagent's final result back to me:

$ARGUMENTS

## Checkout boundary

Use the selected child checkout by default. If there are local changes, stop for a user decision before switching or isolating work. A temporary worktree requires explicit user authorization for a bounded task, an integration destination and an agreed end. Never bypass that decision or leave a permanent parallel checkout. Use only the assigned directory. Escalate any change of checkout to the main loop.
