#!/usr/bin/env bash
#
# Sync .opencode/agents/ from .github/agents/ (canonical source of truth).
# Conversion: keep frontmatter description, replace `name:` with `mode: all`.
# Then verify .agents/rules/ and .agents/skills/ frontmatter (Antigravity spec).
# Run from the repository root. Fails closed on any missing source file
# or any invalid .agents frontmatter.
set -euo pipefail

SRC_DIR=".github/agents"
DST_DIR=".opencode/agents"

declare -A MAP=(
  ["architect.agent.md"]="architect.md"
  ["documentation.agent.md"]="documentation.md"
  ["refactor.agent.md"]="refactor.md"
  ["reviewer.agent.md"]="reviewer.md"
  ["tester.agent.md"]="tester.md"
  ["expert-angular-developer.agent.md"]="angular-architect.md"
  ["expert-django-developer.agent.md"]="django-architect.md"
  ["expert-express-developer.agent.md"]="express-architect.md"
  ["expert-fastapi-developer.agent.md"]="fastapi-architect.md"
  ["expert-nextjs-developer.agent.md"]="nextjs-architect.md"
  ["expert-react-native-developer.agent.md"]="react-native-architect.md"
)

[ -d "$SRC_DIR" ] || { echo "Missing $SRC_DIR" >&2; exit 1; }
mkdir -p "$DST_DIR"

synced=0
for src in "${!MAP[@]}"; do
  dst="${MAP[$src]}"
  [ -f "$SRC_DIR/$src" ] || { echo "Missing source $SRC_DIR/$src" >&2; exit 1; }
  awk '
    BEGIN { n = 0 }
    /^---$/ { n++; print; next }
    n == 1 && /^name: / { print "mode: all"; next }
    { print }
  ' "$SRC_DIR/$src" > "$DST_DIR/$dst"
  synced=$((synced + 1))
done

echo "Synced $synced agent files ($SRC_DIR -> $DST_DIR)."

# --- Antigravity .agents verification (fails closed) ---
RULES_DIR=".agents/rules"
SKILLS_DIR=".agents/skills"

[ -d "$RULES_DIR" ] || { echo "Missing $RULES_DIR" >&2; exit 1; }
[ -d "$SKILLS_DIR" ] || { echo "Missing $SKILLS_DIR" >&2; exit 1; }

rule_count=0
for rule in "$RULES_DIR"/*.md; do
  fm="$(awk '/^---$/{n++; next} n==1{print} n==2{exit}' "$rule")"
  trigger="$(printf '%s\n' "$fm" | grep -E '^trigger:' | head -1 | sed 's/^trigger:[[:space:]]*//')"
  case "$trigger" in
    always_on|glob|model_decision|manual) ;;
    *) echo "Invalid trigger in $rule: '${trigger}'" >&2; exit 1 ;;
  esac
  if [ "$trigger" = "glob" ]; then
    globs="$(printf '%s\n' "$fm" | grep -E '^globs:' | head -1 | sed 's/^globs:[[:space:]]*//')"
    [ -n "$globs" ] || { echo "Missing globs in $rule" >&2; exit 1; }
    case "$globs" in
      "["*|"- "*|*" - "*) echo "globs must be a comma-separated string in $rule" >&2; exit 1 ;;
    esac
  fi
  rule_count=$((rule_count + 1))
done

skill_count=0
for skill_file in "$SKILLS_DIR"/*/SKILL.md; do
  skill_dir="$(basename "$(dirname "$skill_file")")"
  fm="$(awk '/^---$/{n++; next} n==1{print} n==2{exit}' "$skill_file")"
  sname="$(printf '%s\n' "$fm" | grep -E '^name:' | head -1 | sed 's/^name:[[:space:]]*//')"
  sdesc="$(printf '%s\n' "$fm" | grep -E '^description:' | head -1 | sed 's/^description:[[:space:]]*//')"
  [ "$sname" = "$skill_dir" ] || { echo "name mismatch in $skill_file: '${sname}' != '${skill_dir}'" >&2; exit 1; }
  [ -n "$sdesc" ] || { echo "Missing description in $skill_file" >&2; exit 1; }
  size="$(wc -c < "$skill_file")"
  [ "$size" -lt 24576 ] || { echo "SKILL.md over 24 KB: $skill_file" >&2; exit 1; }
  skill_count=$((skill_count + 1))
done

echo "Verified $rule_count Antigravity rules and $skill_count skills (.agents/)."
