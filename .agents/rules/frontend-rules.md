---
trigger: glob
globs: "**/*.ts, **/*.tsx, **/frontend/**"
---

# Frontend Rules (Pointer)

Next.js `app/api/**` BFF handlers are owned by the frontend boundary but must enforce shared transport and security rules.

Canonical sources (read before acting):
- `docs/frontend/FRONTEND_GUIDELINE.md`, `docs/frontend/ANGULAR_GUIDELINE.md`
- `docs/shared/api-contract.md`, `docs/shared/error-handling.md`, ADR-0004

Feature-driven structure, strict TypeScript, server vs client component decisions, TanStack Query hydration, error boundaries, layered testing.
