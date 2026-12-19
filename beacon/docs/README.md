# Beacon documentation

Start with [installation](setup.md) or [migration and recovery](migration.md). The [pipeline guide](run-pipeline-reference.md) explains the [orchestration contract](../skills/run-pipeline/SKILL.md). See also the [model catalog](model-catalog.md), [delegation audit](nested-task-audit.md) and [integration inventory](mcp-servers-inventory.md).

## IDE guides

- [Claude Code](../adapters/claude/docs/runtime.md)
- [Antigravity](../adapters/antigravity/docs/README.md)
- Cursor [agents](../adapters/cursor/docs/agents.md), [skills](../adapters/cursor/docs/skills.md), [rules](../adapters/cursor/docs/rules.md), [plugins](../adapters/cursor/docs/plugins.md), [hooks](../adapters/cursor/docs/hooks.md) and [MCP](../adapters/cursor/docs/mcp.md)
- Cursor workflows for [Atlassian](../adapters/cursor/docs/atlassian-cursor-workflow.md), [GitLab](../adapters/cursor/docs/gitlab-cursor-workflow.md) and [Glean](../adapters/cursor/docs/glean-cursor-workflow.md)

## Diagrams

Maintain the current flow in Mermaid in the [workspace README](../../README.md). The [Excalidraw layout](sdd-run-pipeline-flow.md) and [Draw.io chart](run-pipeline-flowchart.drawio) are historical visual studies. Keep each original editable file for reference. Treat PNG, SVG and PDF exports as derived files and regenerate them from their source.

See the [tool inventory](tools.md) for script consumers and manual checks.

## Workspace data

Keep project context in WORKSPACE.md, tool registrations in docs/workspace-tools.md and optional project and global indexes under docs/knowledge/. Keep tickets in docs/specs/ and telemetry in .beacon/ locally. The installer reads adapter guides in place.
