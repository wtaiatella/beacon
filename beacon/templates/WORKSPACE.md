# Project Workspace Contract & Architecture Reference

> **Canonical Workspace Reference for AI Agents & Developers**  
> Shared source of truth across all tools (**Antigravity IDE**, **Claude Code**, **Cursor**).  
> Defines target repositories, dev/prd environments, databases, ports, and architectural conventions.

---

## 1. Workspace Identity & Repositories

<!-- Describe the target repository layout.
Example:
- Monorepo or Multi-repo structure
- Directory paths of child repositories / sub-projects
- Primary git remotes
-->

---

## 2. Environments & Git Workflow

<!-- Define environments (e.g. dev, staging, production), branch strategy, and rules:
Example:
- Dev Environment: directory, active branch, database, execution commands.
- Prd Environment: directory, active branch, release process.
- Branch protections and git commit/merge rules.
-->

---

## 3. Network Ports & Services

<!-- Define ports used to avoid collisions with MCP servers and developer tools:
| Service | Port | Protocol | Purpose / Command |
| :--- | :--- | :--- | :--- |
| MCP / Tools | 3000 | HTTP / TCP | IDE MCP services (e.g., Excalidraw) |
| App Dev | 3100 | HTTP | Dev server (e.g., npm run dev) |
| App Start | 3200 | HTTP | Production build preview (npm start) |
-->

---

## 4. Tech Stack & Environment Variables

<!-- List core technologies, frameworks, databases, and required .env keys -->

---

## 5. Architectural Patterns & Coding Conventions for Agents

<!-- Document project-specific coding standards so AI agents follow existing conventions:
- API Route conventions (auth guards, validation schemas, error format)
- Service layer & ORM / database access rules
- Testing standards and test data cleanup conventions
- Background jobs / workers
-->

---

## 6. Issue tracker — content format and attachment download

Project-specific. The framework does not choose redirect flags, auth headers, or token types.
`mcp-issues` reads this section, downloads with the command under **Method**, then verifies
every file (declared size, and `unzip` when the name ends in `.zip`). A corrupt or unreadable
file is reported to the orchestrator, which asks the user how to continue.

Language for agent documents in this workspace: English, unless a later edit of this file says
otherwise. The pre-plan **At a glance** preface follows that sentence.

### Content format

Ask the tracker for markdown when it can return it. Record the parameter name here.

<!-- Example, Jira Cloud: pass responseContentFormat: "markdown" on the issue fetch and on comments. -->

### Attachment download

`mcp-issues` runs the fenced command under a heading named **Method**. A heading that starts
with **Example** is not run. Flags such as whether to follow redirects (`-L`) belong in that
command, not in the framework agent.

#### Method

Not configured. Replace this sentence only with the approved download command for this workspace.

#### Example — Jira Cloud

Basic auth. Follow redirects. Do not pass `--location-trusted` (the client must not resend the
credential to the media host). Quote the filename. Do not send `Authorization: Bearer` with an
API token. Compare the reported download size with the tracker's `size`.

```bash
curl -sS -L -u "$ATLASSIAN_EMAIL:$ATLASSIAN_API_TOKEN" -o "attachments/<filename>" "<content URL>" -w "%{http_code} %{size_download}\n"
```

Variables: `ATLASSIAN_EMAIL`, `ATLASSIAN_API_TOKEN`. Never write their values into the ticket folder.
