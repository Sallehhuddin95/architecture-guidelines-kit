---
trigger: glob
globs: "**/*.py, **/api/**, **/backend/**"
---

# Backend Rules (Pointer)

Server owns trust. Never accept client-supplied values for protected fields (see ADR-0004).

Canonical sources (read before acting):
- `docs/backend/BACKEND_GUIDELINE.md` (FastAPI), `DJANGO_GUIDELINE.md`, `EXPRESS_GUIDELINE.md`
- `docs/backend/security.md`, `docs/backend/api-design.md`, `docs/backend/database.md`
- `docs/adr/0004-reject-client-tampering-of-protected-fields.md`

Layered boundaries (route, schema, service, repository, model), server-side auth/ownership checks, Pydantic/serializer contracts, Alembic/migration discipline, pytest coverage for auth and contract behavior.
