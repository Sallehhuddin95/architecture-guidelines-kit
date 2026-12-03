---
name: spec-verify
description: "Verify an implementation against its spec bundle and fold the delta into source-of-truth specs. Use when implementation is complete and needs verification before merge."
---

# /spec-verify - Verification and Fold-Back (Steps 8-9)

Execute Steps 8-9 of `docs/workflow/feature-development.md`.

## Required Behavior

1. Run `./scripts/validate-specs.sh` first; fix any failures before proceeding.
2. Compare the git diff against `proposal.md`, `spec-delta.md`, `design.md`, `tasks.md`.
3. Audit every modified file against `docs/architecture/dependency-rules.md`, `docs/architecture/module-boundaries.md`, and `docs/adr/0004-reject-client-tampering-of-protected-fields.md`.
4. Run configured linters (`.importlinter`, `.dependency-cruiser.cjs`) where present; treat boundary violations as failures.
5. Check unit/integration tests exist for every `REQ-XXX` and every `Given / When / Then` scenario.
6. Output a Verification Report with pass/fail for: Scope Compliance, Boundary Compliance, Test Coverage, Spec Drift.
7. If everything passes, fold the delta into all affected canonical `specs/` folders and set status to `Merged`. If anything fails, report precisely and stop: no partial fold-back.

## Rules

- Partial fold-back is spec drift. All affected folders or nothing.
- A bundle stays `Verified` (not `Merged`) until fold-back lands in the same pull request as the code.
