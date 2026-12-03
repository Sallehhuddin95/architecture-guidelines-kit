---
name: spec-tasks
description: "Decompose a planned change into test-first atomic tasks mapped to requirements. Use when a design is confirmed and needs a task breakdown."
---

# /spec-tasks - Task Breakdown (Steps 5-6 bridge)

Bridge Steps 5 and 6 of `docs/workflow/feature-development.md`. Task list only: no implementation code.

## Required Behavior

1. Read `proposal.md`, `spec-delta.md`, `design.md`. If status is not `Planned`, stop.
2. Generate `tasks.md` per `specs/changes/README.md`: small dependency-ordered test-first tasks (`T1.1`, ...) in three phases (contracts and failing tests, core implementation, verification and spec sync).
3. Map every task to at least one `REQ-XXX` ID via `(Refs: REQ-XXX)`. Unmapped tasks are rejected.
4. Set bundle `## Status` to `In Progress`.

## Rules

- One task, one layer. Never combine layers in a single unverified step.
- Tests before implementation in every phase.
