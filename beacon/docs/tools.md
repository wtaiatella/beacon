# Tool inventory

Paths are relative to beacon/. Scripts use scripts/roots.sh for the physical workspace and framework directories. Hooks in hooks/ implement IDE events and share lib/hook-protocol.js. Installation copies only runtime files. The source, pipeline and tests remain in the workspace.

| Directory | Files | Purpose and verification |
|---|---|---|
| scripts/ | setup-agentic.sh, setup-claude.sh, upgrade.sh, upgrade-manual.py | Install, check Claude and update consumers. See test-install.sh and test-upgrade.sh. |
| scripts/ | install-documents.py | Validate and back up workspace documents before setup or upgrade. See test-install.sh and test-upgrade.sh. |
| scripts/ | migrate-data.py | Manual preview and copy. See test-migration.sh. |
| scripts/pipeline/ | pipeline-init.sh, pre-plan-repo.sh | Initialize tickets and inspect selected children. See test-knowledge.sh and test-pre-plan-repo.sh. |
| scripts/pipeline/ | pipeline-commit.sh, pipeline-finish.sh | Authorized Git actions. Product writes require a child. Explicit --framework-home is reserved for maintenance on a feature branch of the Beacon origin without upstream. See test-layout.sh and test-pipeline-finish.sh. |
| scripts/adapters/ | cursor-project-hash.sh, cursor-usage-sync.sh | Resolve trace anchors and optionally synchronize billing. Use test-cursor-project-hash.sh. Billing requires separately authorized access. |
| scripts/adapters/ | tool-audit-backfill.sh, tool-audit-summary.sh | Manual historical audit reconstruction and summaries. Keep backfill available for existing installations. |
| scripts/tools/ | apply-models.sh, attach-project.sh, generate-code-workspace.sh, generate_code_workspace.py | Apply model settings to managed agents and select a child checkout for Cursor. Test with apply-models-manual-mode-selftest.sh, test-layout.sh and test-generate-code-workspace.sh. |
| scripts/tools/ | clone-repo.sh, sync-vscode-git-repos.sh | Register child repositories and refresh editor discovery. Check generated settings in a disposable workspace. |
| scripts/tools/ | session-memory.sh, session-handoff.sh, log-gate.sh, spec-status.sh | Timeline, investigation reports, gate history and ticket table. See test-session-memory-ordering.sh, test-session-handoff.sh and test-shell-encapsulation-scripts.sh. |
| scripts/tools/ | metrics.sh, audit-session-trace.py, query-transcript.py | Local metrics and trace queries. See test-local-data.sh, test-audit-session-trace.sh and test-query-transcript.sh. |
| scripts/tools/ | git-inspect.sh, git-diff-summary.sh, mr-description-from-spec.sh | Repository inspection, diff summaries and review descriptions. See test-git-inspect.sh and mr-description-selftest.sh. |
| scripts/tools/ | changelog.sh | Optional manual release notes from Git history. No automated caller required. |
| scripts/tools/ | sandbox-mock-override.js | Unconfirmed external mock dependency. Retained without automatic execution. Verify against the original sandbox before retirement. |
| scripts/tools/ | run-tests.sh, lint-check.sh, lint-subagent-prompt-patterns.py, lint-workspace-agents.sh | Test discovery, CI content and agent validation. Run the linter self-tests. |
| scripts/tools/ | check-nested-task-docs.sh, check-plan-segment-docs.sh | Historical warnings for documentation drift. Review warnings separately from blocking checks. |
| scripts/tools/ | verify-phased-implementation-checklist-links.sh, verify-preplan-orchestration-docs.sh, verify-qa-git-boundaries.sh, verify-taskdo-session-boundaries.sh | Blocking CI contract checks for phase links, handoff, Git and delegation. |
| tests/ | *.sh and fixtures/ | Run each shell test in a disposable checkout with its own HOME. Tests use synthetic data and local Git repositories. |

## Documentation redirects retired

At revision 26.12.2, the last change to the eight legacy pointers was b07e2e6. The workspace README, pipeline skill, adapter guide, setup and attachment instructions now refer to the sources directly. The old setup pointer resolves to [setup](setup.md), the Claude compatibility pointer to [runtime](../adapters/claude/docs/runtime.md), and the six Cursor pointers to the corresponding files listed in the [documentation map](README.md). Existing consumer copies require manual review before archival.
