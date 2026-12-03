---
name: spec-propose
description: "Propose a scoped change with EARS requirements and acceptance scenarios, producing proposal files only and writing no code. Use when starting a new change bundle."
---

# /spec-propose - Change Proposal (Steps 1-4)

Execute Steps 1-4 of `docs/workflow/feature-development.md`. Specification only: no application code, no implementation plan.

## Required Behavior

1. Read `CONSTITUTION.md`, `docs/adr/README.md`, and `specs/README.md`.
2. Inspect `specs/features/` for existing behavior. State explicitly in the Delta Summary if the change modifies existing behavior.
3. If scope boundaries, actors, error states, or security constraints are missing, ask up to 3 targeted clarifying questions. Never guess on trust boundaries.
4. Generate `specs/changes/<YYYY-MM-DD-slug>/proposal.md` and `spec-delta.md` per `specs/changes/README.md`: `proposal.md` uses `## Status`, `## Goal`, `## In Scope`, `## Out of Scope`, `## Delta Summary` with `### ADDED` / `### MODIFIED` / `### REMOVED`; `spec-delta.md` uses EARS (`THE SYSTEM SHALL`) with `REQ-XXX` IDs and `Given / When / Then` scenarios. Set `## Status` to `Proposed`.

## Hard Stop

No code or plans in this stage. The user reviews and approves first; only `spec-plan` may proceed after approval.
