#!/usr/bin/env bash
# Blocking doc checks for /run pre-plan: flat orchestration, main-session
# routing, flow-discovery grounding, registry-driven docs/issues sources
# (empty by default), merge + review gate before Task(prd), merged brief
# handoff. See beacon/agents/flow-discovery.md and
# beacon/skills/run-pipeline/references/pre-plan-routing.md.
# Run from repo root: ./beacon/scripts/tools/verify-preplan-orchestration-docs.sh
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../roots.sh"
cd "$ROOT"

SKILL="beacon/skills/run-pipeline/SKILL.md"
ROUTER="beacon/adapters/cursor/rules/00-workspace-router.mdc"
AGENTS_MD="beacon/AGENTS.md"
REF="beacon/docs/run-pipeline-reference.md"

echo "verify-preplan-orchestration-docs: repo root=$ROOT"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

test -f "$SKILL" || fail "missing $SKILL"
test -f "$ROUTER" || fail "missing $ROUTER"
test -f "$AGENTS_MD" || fail "missing $AGENTS_MD"
test -f "$REF" || fail "missing $REF"

# --- run-pipeline SKILL: forbid plan-nested Task(mcp-*) for /run pre-plan ---
grep -q 'nested' "$SKILL" || fail "SKILL must discuss nested vs flat pre-plan MCP"
grep -q 'Task(prd)' "$SKILL" || fail "SKILL must mention Task(prd) in pre-plan context"
grep -qE '`Task\(mcp-\*\)`|Task\(mcp-' "$SKILL" || fail "SKILL must mention Task(mcp-*) or Task(mcp-…) for pre-plan"
grep -qE 'not nested inside|must not.*nest|/prd` must not' "$SKILL" \
  || fail "SKILL must forbid nesting Task(mcp-*) inside Task(prd) for /run pre-plan"

# --- Routing and grounding ---
ROUTING="beacon/skills/run-pipeline/references/pre-plan-routing.md"
test -f "$ROUTING" || fail "missing $ROUTING"
test -f beacon/agents/flow-discovery.md || fail "missing beacon/agents/flow-discovery.md"
grep -q 'references/pre-plan-routing.md' "$SKILL" || fail "SKILL must route pre-plan via references/pre-plan-routing.md"
grep -q 'Task(flow-discovery)' "$SKILL" || fail "SKILL must delegate Task(flow-discovery) in pre-plan"

# --- Optional sources are registry-driven and absent by default ---
grep -qE 'Capability' "$SKILL" || fail "SKILL must gate docs/issues sources on the registry Capability"
grep -q 'Task(mcp-docs)' "$SKILL" || fail "SKILL must name Task(mcp-docs) for documentation sources"
grep -q 'Task(mcp-issues)' "$SKILL" || fail "SKILL must name Task(mcp-issues) for issue sources"
grep -qE 'zero\*\* optional sources|registry is the common case' "$SKILL" \
  || fail "SKILL must document that no optional source runs without a registry"

# --- merge + review gate before Task(prd) ---
grep -q 'Task(pre-plan-reviewer)' "$SKILL" || fail "SKILL must run Task(pre-plan-reviewer) before Task(prd)"

# --- merged-brief.md and summarized Pre-plan context for Task(prd) ---
grep -q 'merged-brief.md' "$SKILL" || fail "SKILL must reference pre-plan/merged-brief.md"
grep -qE 'summar' "$SKILL" || fail "SKILL must require summarized (not raw) Pre-plan context for Task(prd)"
grep -q 'Unverified premises' "$SKILL" || fail "SKILL must require Unverified premises for inferred scope claims"
grep -q 'Human check' "$SKILL" || fail "SKILL must stop for a human check when a scope premise cannot be confirmed"
grep -q 'Need from you' "$SKILL" || fail "SKILL must say what the human must return before the flow continues"
grep -q 'write-handoff review' "$SKILL" || fail "SKILL must persist the pre-plan review under pre-plan/"
grep -q 'write-handoff gate' "$SKILL" || fail "SKILL must persist the pre-plan gate under pre-plan/"
if grep -q '_run/pre-plan' "$SKILL" "$REF"; then
  fail "pre-plan documents must live beside _run, not under it"
fi

# --- workspace router: flat orchestration lives here; pre-plan MCP detail lives in AGENTS.md (not duplicated) ---
grep -q 'Flat orchestration' "$ROUTER" || fail "router must document Flat orchestration"
grep -qE 'Pre-plan grounding|mcp-docs.*mcp-issues|REQUEST_MAIN' "$AGENTS_MD" \
  || fail "AGENTS.md must document pre-plan grounding / MCP specialists (router defers here by design)"

# --- run-pipeline-reference: nested vs flat section ---
grep -q 'Nested vs flat' "$REF" || fail "beacon/docs/run-pipeline-reference.md must contain Nested vs flat"

echo "OK: pre-plan orchestration doc checks passed"
