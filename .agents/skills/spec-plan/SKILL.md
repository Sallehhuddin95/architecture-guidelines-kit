---
name: spec-plan
description: "Plan an approved change into architecture slice, contracts, and inline ADR if needed, producing design only and writing no code. Use when a proposal is approved and needs a technical plan."
---

# /spec-plan - Technical Plan (Step 5)

Execute Step 5 of `docs/workflow/feature-development.md`. Design only: no implementation code.

## Required Behavior

1. Read the approved `proposal.md` and `spec-delta.md`. If status is not `Proposed` or `Planned`, stop.
2. Read `docs/architecture/ARCHITECTURE_GUIDELINE.md`, `module-boundaries.md`, `dependency-rules.md`, and the relevant stack guidelines.
3. Generate `design.md` per `specs/changes/README.md`: owning module, affected layers, ADR compliance, dependency direction check, contract changes with exact file paths, migrations, error handling.
4. Inline ADR rule (no deadlock): if the change departs from existing rules or ADRs, draft `docs/adr/NNNN-<slug>.md` with `Status: Proposed` inline and reference it in `design.md`.
5. Set bundle `## Status` to `Planned`.

## Hard Stop

Present `design.md` (and any proposed ADR) for confirmation. Only `spec-tasks` may proceed after confirmation.
