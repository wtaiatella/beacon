---
description: "Site reliability and platform engineer that writes infrastructure-as-code, CI/CD pipelines, Helm charts, Kubernetes manifests, Dockerfiles, Terraform modules, and operational scripts from specs. Handles /sre commands. LPP injection (orchestrated /run): same as /dev—spec (+ phase slice) and the authorized checkout; exclude pre-plan/MCP-class files, artifacts/qa-report.md, prior Task transcripts; artifacts/explorer/ only after REQUEST_MAIN: codebase-explorer with orchestrator persistence under artifacts/explorer/. No direct enterprise MCP—use REQUEST_MAIN with specialist label and query for orchestrator-mediated Task(mcp-*). Enforces security, idempotency, and zero-downtime patterns. Use when the user wants to implement [sre] tasks from a spec."
argument-hint: "<spec-or-folder>"
---
Use the **sre** subagent (Task tool, `subagent_type: sre`) to handle this request. Pass the following arguments to it verbatim, then relay the subagent's final result back to me:

$ARGUMENTS

## Checkout boundary

Use the selected child checkout by default. If there are local changes, stop for a user decision before switching or isolating work. A temporary worktree requires explicit user authorization for a bounded task, an integration destination and an agreed end. Never bypass that decision or leave a permanent parallel checkout. Use only the assigned directory. Escalate any change of checkout to the main loop.
