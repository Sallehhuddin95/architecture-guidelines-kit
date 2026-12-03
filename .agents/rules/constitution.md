---
trigger: always_on
---

# Constitution (Non-Negotiable Principles)

Always follow repository governance before generic best practice.

1. Reality over aspiration - docs describe what the target project actually follows.
2. One concern, one source of truth - no competing descriptions of the same rule.
3. Explicit boundaries over convenience - keep architecture, contracts, responsibilities clear.
4. Small, durable rules over broad vague advice.
5. Shared concerns (auth, contracts, errors, versioning, testing) governed once, never redefined ad hoc.
6. Specs and ADRs reduce drift, not create ceremony - use them when they clarify real behavior.
7. Prefer latest stable dependencies when compatible.
8. If local project guidance is authoritative, it wins.

Source-of-truth order: CONSTITUTION.md > ADRs > architecture/shared docs > stack docs > specs > workflow docs > agents.

Full text: `CONSTITUTION.md`, `docs/architecture/dependency-rules.md`.
