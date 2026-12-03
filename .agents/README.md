# Antigravity Rules & Skills

First-class Google Antigravity IDE and `agy` CLI support. No `.agents/workflows/` (deprecated October 2026): every repeatable procedure is a skill.

- `.agents/rules/` - auto-loaded rules. `constitution.md` (`always_on`) plus stack rules (`glob` triggers) that point at the canonical `docs/` guidelines.
- `.agents/skills/*/` - each skill is both an auto-triggered capability and a `/<skill-name>` slash command: `spec-propose`, `spec-plan`, `spec-tasks`, `spec-verify` (SDD workflow), plus role skills (`system-architect`, `code-reviewer`, `test-runner`, `refactor-guide`, `doc-writer`) and stack skills (`fastapi-`, `nextjs-`, `django-`, `express-`, `angular-`, `react-native-architect`).

Works in VS Code (Antigravity extension), Antigravity IDE, and `agy` CLI. `AGENTS.md` stays at the repository root and loads unconditionally. Keep skills under 200 lines / 24 KB; reference `docs/` by relative path instead of duplicating text. Never use symlinks inside `.agents/skills/`.
