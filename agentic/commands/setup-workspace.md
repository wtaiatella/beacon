---
description: "Interactive workspace tool registry. Probes MCP servers declared in .mcp.json, discovers workspace-specific context (design project, docs space, tracker projects) via AI-driven exploration, classifies each server by capability (docs, issues, code-host, design, other), and writes docs/workspace-tools.md. Lists project skills and agents for the pre-plan stage and registers custom pre-plan specialists (--specialist <name>). Read by the /run main session during pre-plan routing. No args = all servers; with name = that server only; --reset = wipe and restart."
argument-hint: "[server-name ... | --specialist <name> | --reset]"
---
Invoke the `setup-workspace` skill (`beacon-sdd:setup-workspace` with the Skill tool, or Read `${CLAUDE_PLUGIN_ROOT}/skills/setup-workspace/SKILL.md`) and follow it exactly. Treat `$ARGUMENTS` as the skill's Trigger & Input.

$ARGUMENTS
