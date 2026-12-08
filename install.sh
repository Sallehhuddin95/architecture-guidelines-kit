#!/usr/bin/env bash

set -euo pipefail

CONFIG_FILE_NAME=".guidelines-kit.json"

SOURCE_REPO_EXPLICIT=false
BRANCH_EXPLICIT=false
OVERWRITE_EXPLICIT=false
UPDATE_FLAG=false
OVERWRITE_FLAG=""

if [ -n "${SOURCE_REPO:-}" ]; then
    SOURCE_REPO_EXPLICIT=true
fi
if [ -n "${BRANCH:-}" ]; then
    BRANCH_EXPLICIT=true
fi
if [ -n "${OVERWRITE:-}" ]; then
    OVERWRITE_EXPLICIT=true
    case "$(printf '%s' "$OVERWRITE" | tr '[:upper:]' '[:lower:]')" in
        1|true|yes|y) OVERWRITE_FLAG="true" ;;
        0|false|no|n) OVERWRITE_FLAG="false" ;;
        *) echo "Invalid OVERWRITE value: $OVERWRITE" >&2; exit 1 ;;
    esac
fi
if [ -n "${UPDATE:-}" ]; then
    case "$(printf '%s' "$UPDATE" | tr '[:upper:]' '[:lower:]')" in
        1|true|yes|y) UPDATE_FLAG=true ;;
        0|false|no|n) UPDATE_FLAG=false ;;
        *) echo "Invalid UPDATE value: $UPDATE" >&2; exit 1 ;;
    esac
fi

SOURCE_REPO="${SOURCE_REPO:-Sallehhuddin95/architecture-guidelines-kit}"
BRANCH="${BRANCH:-main}"
TARGET_PATH="${TARGET_PATH:-.}"

TEMP_ROOT=""
cleanup() {
    if [ -n "${TEMP_ROOT:-}" ] && [ -d "$TEMP_ROOT" ]; then
        rm -rf "$TEMP_ROOT"
    fi
}
trap cleanup EXIT

added=()
updated=()
unchanged=()
skipped=()
paths_to_copy=()
files_to_sync=()

cfg_found=false
cfg_source_repo=""
cfg_branch=""
cfg_source_commit=""
cfg_install_mode="existing"
cfg_project_type="generic"
cfg_frontend_frameworks=()
cfg_backend_frameworks=()
cfg_setup_level="minimal"
cfg_include_agents="false"
cfg_include_workflow="false"
cfg_include_specs="true"
cfg_include_mobile="false"
cfg_include_adr_starters="false"

section() {
    echo ""
    printf '\033[36m%s\033[0m\n' "$1"
}

prompt_yellow() {
    printf '\033[33m%s\033[0m\n' "$1" >&2
}

warn() {
    printf '\033[31m%s\033[0m\n' "$1" >&2
}

ok() {
    printf '\033[32m%s\033[0m\n' "$1"
}

cyan() {
    printf '\033[36m%s\033[0m\n' "$1"
}

muted() {
    printf '\033[90m%s\033[0m\n' "$1"
}

test_installer_source_root() {
    [ -f "$1/CONSTITUTION.md" ] && [ -d "$1/docs" ] && [ -d "$1/specs" ]
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --update)
                UPDATE_FLAG=true
                shift
                ;;
            --overwrite)
                OVERWRITE_EXPLICIT=true
                OVERWRITE_FLAG="true"
                shift
                ;;
            --no-overwrite)
                OVERWRITE_EXPLICIT=true
                OVERWRITE_FLAG="false"
                shift
                ;;
            --source-repo)
                [ $# -ge 2 ] || { warn "Missing value for --source-repo"; exit 1; }
                SOURCE_REPO="$2"
                SOURCE_REPO_EXPLICIT=true
                shift 2
                ;;
            --branch)
                [ $# -ge 2 ] || { warn "Missing value for --branch"; exit 1; }
                BRANCH="$2"
                BRANCH_EXPLICIT=true
                shift 2
                ;;
            --target-path)
                [ $# -ge 2 ] || { warn "Missing value for --target-path"; exit 1; }
                TARGET_PATH="$2"
                shift 2
                ;;
            -h|--help)
                cat <<'EOF'
Usage: install.sh [OPTIONS]

Options:
  --update               Update using saved .guidelines-kit.json (or prompt once if missing)
  --overwrite            Overwrite existing files that differ from upstream
  --no-overwrite         Keep existing files that differ from upstream
  --source-repo REPO     GitHub owner/repo (default: Sallehhuddin95/architecture-guidelines-kit)
  --branch BRANCH        Git branch to install/update from (default: main)
  --target-path PATH     Target repository path (default: .)
  -h, --help             Show this help message
EOF
                exit 0
                ;;
            *)
                warn "Unknown argument: $1"
                exit 1
                ;;
        esac
    done
}

json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

format_json_array() {
    local first=true
    local item
    printf '['
    for item in "$@"; do
        [ -n "$item" ] || continue
        if [ "$first" = true ]; then
            first=false
        else
            printf ', '
        fi
        printf '"%s"' "$(json_escape "$item")"
    done
    printf ']'
}

write_kit_config() {
    local target_root="$1"
    local config_path="$target_root/$CONFIG_FILE_NAME"
    local fe_json be_json
    fe_json="$(format_json_array ${frontend_frameworks[@]+"${frontend_frameworks[@]}"})"
    be_json="$(format_json_array ${backend_frameworks[@]+"${backend_frameworks[@]}"})"

    cat > "$config_path" <<EOF
{
  "schemaVersion": 1,
  "sourceRepo": "$(json_escape "$SOURCE_REPO")",
  "branch": "$(json_escape "$BRANCH")",
  "sourceCommit": "$(json_escape "$source_commit")",
  "installMode": "$(json_escape "$install_mode")",
  "projectType": "$(json_escape "$project_type")",
  "frontendFrameworks": $fe_json,
  "backendFrameworks": $be_json,
  "setupLevel": "$(json_escape "$setup_level")",
  "includeAgents": $include_agents,
  "includeWorkflow": $include_workflow,
  "includeSpecs": $include_specs,
  "includeMobile": $include_mobile,
  "includeAdrStarters": $include_adr_starters
}
EOF
}

parse_kit_config_awk() {
    local config_path="$1"
    awk '
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
    {
        gsub(/\r/, "")
        text = text " " $0
    }
    END {
        keys[1] = "sourceRepo";          types[1] = "str"
        keys[2] = "branch";              types[2] = "str"
        keys[3] = "sourceCommit";        types[3] = "str"
        keys[4] = "installMode";         types[4] = "str"
        keys[5] = "projectType";         types[5] = "str"
        keys[6] = "setupLevel";          types[6] = "str"
        keys[7] = "includeAgents";       types[7] = "bool"
        keys[8] = "includeWorkflow";     types[8] = "bool"
        keys[9] = "includeSpecs";        types[9] = "bool"
        keys[10] = "includeMobile";      types[10] = "bool"
        keys[11] = "includeAdrStarters"; types[11] = "bool"
        keys[12] = "frontendFrameworks"; types[12] = "arr"
        keys[13] = "backendFrameworks";  types[13] = "arr"

        for (i = 1; i <= 13; i++) {
            k = keys[i]
            t = types[i]
            pat = "\"" k "\"[[:space:]]*:[[:space:]]*"
            if (match(text, pat)) {
                rest = substr(text, RSTART + RLENGTH)
                if (t == "str") {
                    if (match(rest, /^"([^"\\]|\\.)*"/)) {
                        val = substr(rest, 2, RLENGTH - 2)
                        gsub(/\\"/, "\"", val)
                        gsub(/\\\\/, "\\", val)
                        printf "%s=%s\n", k, val
                    }
                } else if (t == "bool") {
                    if (match(rest, /^(true|false)/)) {
                        printf "%s=%s\n", k, substr(rest, 1, RLENGTH)
                    }
                } else if (t == "arr") {
                    if (match(rest, /^\[[^\]]*\]/)) {
                        inner = substr(rest, 2, RLENGTH - 2)
                        out = ""
                        while (match(inner, /"([^"\\]|\\.)*"/)) {
                            item = substr(inner, RSTART + 1, RLENGTH - 2)
                            gsub(/\\"/, "\"", item)
                            gsub(/\\\\/, "\\", item)
                            if (out != "") out = out ","
                            out = out item
                            inner = substr(inner, RSTART + RLENGTH)
                        }
                        printf "%s=%s\n", k, out
                    }
                }
            }
        }
    }
    ' "$config_path"
}

read_kit_config() {
    local target_root="$1"
    local config_path="$target_root/$CONFIG_FILE_NAME"
    if [ ! -f "$config_path" ]; then
        return 0
    fi

    local parsed_lines=""
    if command -v python3 >/dev/null 2>&1; then
        if ! parsed_lines="$(python3 - "$config_path" <<'PY'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as fh:
    data = json.load(fh)
if not isinstance(data, dict):
    sys.exit(1)
def s(key, default=""):
    val = data.get(key, default)
    return "" if val is None else str(val)
def b(key, default=False):
    val = data.get(key, default)
    return "true" if bool(val) else "false"
def a(key):
    val = data.get(key, [])
    if isinstance(val, str):
        val = [val]
    if not isinstance(val, list):
        return ""
    return ",".join(str(x).strip() for x in val if str(x).strip())
print("sourceRepo=" + s("sourceRepo"))
print("branch=" + s("branch"))
print("sourceCommit=" + s("sourceCommit"))
print("installMode=" + s("installMode", "existing"))
print("projectType=" + s("projectType", "generic"))
print("setupLevel=" + s("setupLevel", "minimal"))
print("includeAgents=" + b("includeAgents", False))
print("includeWorkflow=" + b("includeWorkflow", False))
print("includeSpecs=" + b("includeSpecs", True))
print("includeMobile=" + b("includeMobile", False))
print("includeAdrStarters=" + b("includeAdrStarters", False))
print("frontendFrameworks=" + a("frontendFrameworks"))
print("backendFrameworks=" + a("backendFrameworks"))
PY
        )"; then
            prompt_yellow "Warning: Could not parse $CONFIG_FILE_NAME. Falling back to interactive setup."
            return 0
        fi
    else
        if ! grep -q '"projectType"' "$config_path" 2>/dev/null; then
            prompt_yellow "Warning: Could not parse $CONFIG_FILE_NAME. Falling back to interactive setup."
            return 0
        fi
        parsed_lines="$(parse_kit_config_awk "$config_path")"
    fi

    cfg_frontend_frameworks=()
    cfg_backend_frameworks=()

    local line key val item
    while IFS= read -r line; do
        line="${line%$'\r'}"
        [ -n "$line" ] || continue
        key="${line%%=*}"
        val="${line#*=}"
        case "$key" in
            sourceRepo) cfg_source_repo="$val" ;;
            branch) cfg_branch="$val" ;;
            sourceCommit) cfg_source_commit="$val" ;;
            installMode) [ -n "$val" ] && cfg_install_mode="$val" ;;
            projectType) [ -n "$val" ] && cfg_project_type="$val" ;;
            setupLevel) [ -n "$val" ] && cfg_setup_level="$val" ;;
            includeAgents) [ -n "$val" ] && cfg_include_agents="$val" ;;
            includeWorkflow) [ -n "$val" ] && cfg_include_workflow="$val" ;;
            includeSpecs) [ -n "$val" ] && cfg_include_specs="$val" ;;
            includeMobile) [ -n "$val" ] && cfg_include_mobile="$val" ;;
            includeAdrStarters) [ -n "$val" ] && cfg_include_adr_starters="$val" ;;
            frontendFrameworks)
                if [ -n "$val" ]; then
                    local -a tmp_fe=()
                    IFS=',' read -ra tmp_fe <<< "$val"
                    for item in ${tmp_fe[@]+"${tmp_fe[@]}"}; do
                        [ -n "$item" ] && cfg_frontend_frameworks+=("$item")
                    done
                fi
                ;;
            backendFrameworks)
                if [ -n "$val" ]; then
                    local -a tmp_be=()
                    IFS=',' read -ra tmp_be <<< "$val"
                    for item in ${tmp_be[@]+"${tmp_be[@]}"}; do
                        [ -n "$item" ] && cfg_backend_frameworks+=("$item")
                    done
                fi
                ;;
        esac
    done <<< "$parsed_lines"

    cfg_found=true
}

show_kit_config_summary() {
    local stacks="" fe_joined="" be_joined=""
    if [ ${#cfg_frontend_frameworks[@]} -gt 0 ]; then
        fe_joined="$(IFS=', '; printf '%s' "${cfg_frontend_frameworks[*]}")"
        stacks="frontend: $fe_joined"
    fi
    if [ ${#cfg_backend_frameworks[@]} -gt 0 ]; then
        be_joined="$(IFS=', '; printf '%s' "${cfg_backend_frameworks[*]}")"
        if [ -n "$stacks" ]; then
            stacks="$stacks; backend: $be_joined"
        else
            stacks="backend: $be_joined"
        fi
    fi
    local stack_text=""
    if [ -n "$stacks" ]; then
        stack_text=" ($stacks)"
    fi

    local a_txt="no" w_txt="no" s_txt="no" m_txt="no" adr_txt="no"
    [ "$cfg_include_agents" = "true" ] && a_txt="yes"
    [ "$cfg_include_workflow" = "true" ] && w_txt="yes"
    [ "$cfg_include_specs" = "true" ] && s_txt="yes"
    [ "$cfg_include_mobile" = "true" ] && m_txt="yes"
    [ "$cfg_include_adr_starters" = "true" ] && adr_txt="yes"

    echo ""
    cyan "Found saved configuration in $CONFIG_FILE_NAME:"
    echo "  Project: ${cfg_project_type}${stack_text} | Level: ${cfg_setup_level}"
    echo "  Modules: agents=${a_txt}, workflow=${w_txt}, specs=${s_txt}, mobile=${m_txt}, adrStarters=${adr_txt}"
    if [ -n "$cfg_source_commit" ]; then
        local short_sha="${cfg_source_commit:0:7}"
        echo "  Source:  ${cfg_source_repo}@${cfg_branch} (last synced: ${short_sha})"
    fi
}

read_choice() {
    local prompt="$1" default_key="$2"
    local -a keys=() labels=()
    shift 2
    while [ $# -gt 0 ]; do
        keys+=("$1")
        labels+=("$2")
        shift 2
    done

    local default_display="$default_key"
    local i
    for ((i = 0; i < ${#keys[@]}; i++)); do
        if [ "${keys[$i]}" = "$default_key" ]; then
            default_display="$((i + 1))"
            break
        fi
    done

    while true; do
        echo "" >&2
        prompt_yellow "$prompt"
        for ((i = 0; i < ${#keys[@]}; i++)); do
            echo "$((i + 1)). ${labels[$i]}" >&2
        done
        local raw
        read -rp "Choose 1-${#keys[@]} [${default_display}]: " raw
        raw="${raw%$'\r'}"
        if [ -z "$raw" ]; then
            raw="$default_display"
        fi
        if [[ "$raw" =~ ^[0-9]+$ ]]; then
            local idx=$((raw - 1))
            if [ "$idx" -ge 0 ] && [ "$idx" -lt ${#keys[@]} ]; then
                echo "${keys[$idx]}"
                return 0
            fi
        fi
        for ((i = 0; i < ${#keys[@]}; i++)); do
            if [ "$raw" = "${keys[$i]}" ]; then
                echo "${keys[$i]}"
                return 0
            fi
        done
        warn "Invalid choice. Try again."
    done
}

read_multi_choice() {
    local prompt="$1" default_keys_csv="$2"
    local -a keys=() labels=() selected=() default_nums=()
    shift 2
    while [ $# -gt 0 ]; do
        keys+=("$1")
        labels+=("$2")
        shift 2
    done

    local i
    if [ -n "$default_keys_csv" ]; then
        local -a def_keys=()
        IFS=',' read -ra def_keys <<< "$default_keys_csv"
        local dk
        for dk in ${def_keys[@]+"${def_keys[@]}"}; do
            for ((i = 0; i < ${#keys[@]}; i++)); do
                if [ "${keys[$i]}" = "$dk" ]; then
                    default_nums+=("$((i + 1))")
                fi
            done
        done
    fi

    local default_csv="" prompt_line="Choose numbers separated by commas (e.g. 1,2): "
    if [ ${#default_nums[@]} -gt 0 ]; then
        default_csv="$(IFS=','; printf '%s' "${default_nums[*]}")"
        prompt_line="Choose numbers separated by commas (e.g. 1,2) [${default_csv}]: "
    fi

    while true; do
        echo "" >&2
        prompt_yellow "$prompt"
        for ((i = 0; i < ${#keys[@]}; i++)); do
            echo "$((i + 1)). ${labels[$i]}" >&2
        done
        local raw
        read -rp "$prompt_line" raw
        raw="${raw%$'\r'}"
        if [ -z "$raw" ] && [ -n "$default_csv" ]; then
            raw="$default_csv"
        fi

        selected=()
        local valid=true
        local -a parts=()
        IFS=',' read -ra parts <<< "$raw"
        local part
        for part in ${parts[@]+"${parts[@]}"}; do
            part="$(printf '%s' "$part" | tr -d ' ')"
            if [[ "$part" =~ ^[0-9]+$ ]]; then
                local idx=$((part - 1))
                if [ "$idx" -ge 0 ] && [ "$idx" -lt ${#keys[@]} ]; then
                    local key="${keys[$idx]}"
                    local found=false existing
                    for existing in ${selected[@]+"${selected[@]}"}; do
                        if [ "$existing" = "$key" ]; then
                            found=true
                        fi
                    done
                    if [ "$found" = false ]; then
                        selected+=("$key")
                    fi
                else
                    valid=false
                fi
            elif [ -n "$part" ]; then
                valid=false
            fi
        done
        if [ "$valid" = true ] && [ ${#selected[@]} -gt 0 ]; then
            printf '%s\n' "${selected[@]}"
            return 0
        fi
        warn "Invalid choice. Try again."
    done
}

read_yes_no() {
    local prompt="$1" default="$2"
    local token
    if [ "$default" = "true" ]; then
        token="Y/n"
    else
        token="y/N"
    fi

    while true; do
        local raw
        read -rp "${prompt} [${token}]: " raw
        raw="${raw%$'\r'}"
        if [ -z "$raw" ]; then
            echo "$default"
            return 0
        fi
        case "$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')" in
            y|yes) echo "true"; return 0 ;;
            n|no) echo "false"; return 0 ;;
            *) warn "Please answer yes or no." ;;
        esac
    done
}

add_unique_path() {
    local path="$1" existing
    for existing in ${paths_to_copy[@]+"${paths_to_copy[@]}"}; do
        if [ "$existing" = "$path" ]; then
            return 0
        fi
    done
    paths_to_copy+=("$path")
}

add_unique_file() {
    local path="${1#./}" existing
    for existing in ${files_to_sync[@]+"${files_to_sync[@]}"}; do
        if [ "$existing" = "$path" ]; then
            return 0
        fi
    done
    files_to_sync+=("$path")
}

expand_selection_files() {
    local relative="$1"
    local source_path="$source_root/$relative"

    if [ ! -e "$source_path" ]; then
        echo "Missing source path: $relative" >&2
        exit 1
    fi

    if [ -d "$source_path" ]; then
        local file_rel
        while IFS= read -r file_rel; do
            [ -n "$file_rel" ] || continue
            add_unique_file "$file_rel"
        done < <(cd "$source_root" && find "$relative" -type f | LC_ALL=C sort)
    else
        add_unique_file "$relative"
    fi
}

sync_file() {
    local relative="$1"
    local source_file="$source_root/$relative"
    local dest_file="$target_path/$relative"

    if [ ! -f "$source_file" ]; then
        echo "Missing source file: $relative" >&2
        exit 1
    fi

    if [ ! -e "$dest_file" ]; then
        mkdir -p "$(dirname "$dest_file")"
        cp "$source_file" "$dest_file"
        if [ -x "$source_file" ]; then
            chmod +x "$dest_file" || true
        fi
        added+=("$relative")
        return 0
    fi

    if [ -d "$dest_file" ]; then
        echo "Destination path is a directory, expected a file: $relative" >&2
        exit 1
    fi

    if cmp -s "$source_file" "$dest_file"; then
        unchanged+=("$relative")
        return 0
    fi

    if [ "$overwrite_existing" = "true" ]; then
        cp "$source_file" "$dest_file"
        if [ -x "$source_file" ]; then
            chmod +x "$dest_file" || true
        fi
        updated+=("$relative")
    else
        skipped+=("$relative")
    fi
}

get_source_commit() {
    local root="$1"
    if [ -d "$root/.git" ]; then
        git -C "$root" rev-parse HEAD 2>/dev/null | tr -d '\r' || true
    fi
}

main() {
    parse_args "$@"

    target_path="$(cd "$TARGET_PATH" && pwd)"

    section "Architecture Guidelines Kit Installer"
    echo "Target repo: $target_path"

    read_kit_config "$target_path"

    local is_update_run=false
    local use_saved_selections=false
    local use_defaults=false
    local install_mode="existing"
    local project_type="generic"
    local -a frontend_frameworks=() backend_frameworks=()
    local setup_level="minimal"
    local include_agents="false"
    local include_workflow="false"
    local include_specs="true"
    local include_mobile="false"
    local include_adr_starters="false"
    local overwrite_existing="false"

    if [ "$cfg_found" = true ]; then
        show_kit_config_summary

        local action
        if [ "$UPDATE_FLAG" = true ]; then
            action="use_saved"
        else
            action="$(read_choice "What would you like to do?" "use_saved" \
                "use_saved" "Update guidelines using saved settings" \
                "reconfigure" "Change settings and update guidelines" \
                "fresh" "Fresh install (ignore saved settings)")"
        fi

        if [ "$action" = "use_saved" ]; then
            is_update_run=true
            use_saved_selections=true
            install_mode="$cfg_install_mode"
            project_type="$cfg_project_type"
            frontend_frameworks=(${cfg_frontend_frameworks[@]+"${cfg_frontend_frameworks[@]}"})
            backend_frameworks=(${cfg_backend_frameworks[@]+"${cfg_backend_frameworks[@]}"})
            setup_level="$cfg_setup_level"
            include_agents="$cfg_include_agents"
            include_workflow="$cfg_include_workflow"
            include_specs="$cfg_include_specs"
            include_mobile="$cfg_include_mobile"
            include_adr_starters="$cfg_include_adr_starters"
        elif [ "$action" = "reconfigure" ]; then
            is_update_run=true
            use_defaults=true
            install_mode="$cfg_install_mode"
        fi

        if [ "$action" != "fresh" ]; then
            if [ "$SOURCE_REPO_EXPLICIT" = false ] && [ -n "$cfg_source_repo" ]; then
                SOURCE_REPO="$cfg_source_repo"
            fi
            if [ "$BRANCH_EXPLICIT" = false ] && [ -n "$cfg_branch" ]; then
                BRANCH="$cfg_branch"
            fi
        fi
    else
        local setup_action default_setup_action="new"
        if [ -f "$target_path/CONSTITUTION.md" ]; then
            default_setup_action="update"
        fi

        if [ "$UPDATE_FLAG" = true ]; then
            setup_action="update"
        else
            setup_action="$(read_choice "What are you setting up?" "$default_setup_action" \
                "new" "New project repo" \
                "existing" "Existing project repo (first-time adoption)" \
                "update" "Update existing guidelines in this repo")"
        fi

        if [ "$setup_action" = "update" ]; then
            is_update_run=true
            echo ""
            cyan "No $CONFIG_FILE_NAME found yet. Answer the setup questions once and your choices will be saved for future updates."
            if [ -f "$target_path/NEW_PROJECT_BOOTSTRAP.md" ] && [ ! -f "$target_path/EXISTING_PROJECT_ADOPTION.md" ]; then
                install_mode="new"
            else
                install_mode="existing"
            fi
        else
            install_mode="$setup_action"
        fi
    fi

    if [ "$use_saved_selections" = false ]; then
        if [ "$use_defaults" = false ] && [ "$is_update_run" = false ] && [ "$cfg_found" = true ]; then
            install_mode="$(read_choice "What are you setting up?" "new" \
                "new" "New project repo" \
                "existing" "Existing project repo")"
        fi

        local default_project_type="mobile"
        [ "$use_defaults" = true ] && default_project_type="$cfg_project_type"

        project_type="$(read_choice "What kind of project is this?" "$default_project_type" \
            "frontend" "Frontend only" \
            "backend" "Backend only" \
            "mobile" "Mobile only (React Native/Expo)" \
            "fullstack" "Full stack" \
            "generic" "Generic or undecided")"

        frontend_frameworks=()
        backend_frameworks=()

        if [ "$project_type" = "frontend" ] || [ "$project_type" = "fullstack" ]; then
            local default_fe_csv=""
            if [ "$use_defaults" = true ] && [ ${#cfg_frontend_frameworks[@]} -gt 0 ]; then
                default_fe_csv="$(IFS=','; printf '%s' "${cfg_frontend_frameworks[*]}")"
            fi
            local line
            while IFS= read -r line; do
                [ -n "$line" ] && frontend_frameworks+=("$line")
            done < <(read_multi_choice "Which frontend framework(s)?" "$default_fe_csv" \
                "nextjs" "Next.js" \
                "angular" "Angular (standalone)")
        fi

        if [ "$project_type" = "backend" ] || [ "$project_type" = "fullstack" ]; then
            local default_be_csv=""
            if [ "$use_defaults" = true ] && [ ${#cfg_backend_frameworks[@]} -gt 0 ]; then
                default_be_csv="$(IFS=','; printf '%s' "${cfg_backend_frameworks[*]}")"
            fi
            local line
            while IFS= read -r line; do
                [ -n "$line" ] && backend_frameworks+=("$line")
            done < <(read_multi_choice "Which backend framework(s)?" "$default_be_csv" \
                "fastapi" "FastAPI" \
                "django" "Django + DRF" \
                "express" "Express + TypeScript")
        fi

        local default_setup_level="minimal"
        [ "$use_defaults" = true ] && default_setup_level="$cfg_setup_level"

        setup_level="$(read_choice "How much guidance do you want?" "$default_setup_level" \
            "minimal" "Minimal core guidance" \
            "full" "Full governance setup")"

        local agents_default workflow_default specs_default mobile_default adr_default
        if [ "$use_defaults" = true ]; then
            agents_default="$cfg_include_agents"
            workflow_default="$cfg_include_workflow"
            specs_default="$cfg_include_specs"
            mobile_default="$cfg_include_mobile"
            adr_default="$cfg_include_adr_starters"
        else
            if [ "$setup_level" = "full" ]; then
                agents_default="true"
                workflow_default="true"
                adr_default="true"
            else
                agents_default="false"
                workflow_default="false"
                adr_default="false"
            fi
            specs_default="true"
            if [ "$project_type" = "mobile" ]; then
                mobile_default="true"
            else
                mobile_default="false"
            fi
        fi

        include_agents="$(read_yes_no "Include custom agents (Copilot, opencode, and Antigravity)?" "$agents_default")"
        include_workflow="$(read_yes_no "Include workflow guides?" "$workflow_default")"
        include_specs="$(read_yes_no "Include spec templates and spec guides?" "$specs_default")"
        include_mobile="$(read_yes_no "Also include mobile (React Native/Expo) guidance?" "$mobile_default")"
        include_adr_starters="$(read_yes_no "Include starter ADR files?" "$adr_default")"
    fi

    if [ "$OVERWRITE_EXPLICIT" = true ]; then
        overwrite_existing="$OVERWRITE_FLAG"
    elif [ "$UPDATE_FLAG" = true ] && [ "$use_saved_selections" = true ]; then
        overwrite_existing="true"
    else
        local overwrite_default="false"
        [ "$is_update_run" = true ] && overwrite_default="true"
        overwrite_existing="$(read_yes_no "Overwrite existing files that differ from upstream?" "$overwrite_default")"
    fi

    local source_root script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

    if test_installer_source_root "$script_dir"; then
        source_root="$script_dir"
        section "Using local source repo"
        echo "$source_root"
    else
        TEMP_ROOT="$(mktemp -d)"
        local cloned_source_root="$TEMP_ROOT/source"
        local repo_clone_url="https://github.com/${SOURCE_REPO}.git"

        section "Cloning source repo"
        echo "$repo_clone_url (branch: $BRANCH)"
        git clone --depth 1 --branch "$BRANCH" "$repo_clone_url" "$cloned_source_root" >/dev/null

        if ! test_installer_source_root "$cloned_source_root"; then
            echo "Failed to clone a usable source repo from $repo_clone_url (branch: $BRANCH)" >&2
            exit 1
        fi
        source_root="$cloned_source_root"
    fi

    local source_commit
    source_commit="$(get_source_commit "$source_root")"

    if [ "$is_update_run" = true ] && [ "$cfg_found" = true ] && [ -n "$source_commit" ]; then
        local new_short="${source_commit:0:7}"
        if [ -n "$cfg_source_commit" ]; then
            local old_short="${cfg_source_commit:0:7}"
            if [ "$cfg_source_commit" = "$source_commit" ]; then
                muted "Upstream commit: ${new_short} (same commit as last sync; verifying files)"
            else
                cyan "Updating guidelines: ${old_short} -> ${new_short}"
            fi
        else
            cyan "Upstream commit: ${new_short}"
        fi
    fi

    add_unique_path "CONSTITUTION.md"
    add_unique_path "AGENTS.md"
    add_unique_path "docs/architecture"
    add_unique_path "docs/shared"
    add_unique_path "docs/adr/README.md"
    add_unique_path "scripts/validate-specs.sh"
    add_unique_path "scripts/sync-agents.sh"
    add_unique_path "templates/linters"

    if [ "$install_mode" = "new" ]; then
        add_unique_path "NEW_PROJECT_BOOTSTRAP.md"
    else
        add_unique_path "EXISTING_PROJECT_ADOPTION.md"
    fi

    local framework
    for framework in ${frontend_frameworks[@]+"${frontend_frameworks[@]}"}; do
        case "$framework" in
            nextjs)
                add_unique_path "docs/frontend/FRONTEND_GUIDELINE.md"
                add_unique_path "docs/frontend/naming.md"
                add_unique_path "docs/frontend/testing.md"
                ;;
            angular)
                add_unique_path "docs/frontend/ANGULAR_GUIDELINE.md"
                ;;
        esac
    done

    for framework in ${backend_frameworks[@]+"${backend_frameworks[@]}"}; do
        case "$framework" in
            fastapi)
                add_unique_path "docs/backend/BACKEND_GUIDELINE.md"
                add_unique_path "docs/backend/api-design.md"
                add_unique_path "docs/backend/database.md"
                add_unique_path "docs/backend/migrations.md"
                add_unique_path "docs/backend/naming.md"
                add_unique_path "docs/backend/security.md"
                add_unique_path "docs/backend/testing.md"
                ;;
            django)
                add_unique_path "docs/backend/DJANGO_GUIDELINE.md"
                ;;
            express)
                add_unique_path "docs/backend/EXPRESS_GUIDELINE.md"
                ;;
        esac
    done

    if [ "$include_mobile" = "true" ]; then
        add_unique_path "docs/mobile"
    fi

    if [ "$include_workflow" = "true" ]; then
        add_unique_path "docs/workflow"
    fi

    if [ "$include_specs" = "true" ]; then
        add_unique_path "specs"
    fi

    if [ "$include_adr_starters" = "true" ]; then
        add_unique_path "docs/adr/0003-use-server-managed-sessions.md"
        add_unique_path "docs/adr/0004-reject-client-tampering-of-protected-fields.md"

        for framework in ${frontend_frameworks[@]+"${frontend_frameworks[@]}"}; do
            case "$framework" in
                nextjs)
                    add_unique_path "docs/adr/0001-adopt-feature-driven-frontend.md"
                    ;;
                angular)
                    add_unique_path "docs/adr/0006-adopt-angular-standalone-frontend.md"
                    ;;
            esac
        done

        for framework in ${backend_frameworks[@]+"${backend_frameworks[@]}"}; do
            case "$framework" in
                fastapi)
                    add_unique_path "docs/adr/0002-adopt-layered-fastapi-backend.md"
                    ;;
                django)
                    add_unique_path "docs/adr/0007-adopt-django-drf-backend.md"
                    ;;
                express)
                    add_unique_path "docs/adr/0008-adopt-express-typescript-backend.md"
                    ;;
            esac
        done

        if [ "$include_mobile" = "true" ]; then
            add_unique_path "docs/adr/0005-adopt-react-native-expo-for-mobile.md"
        fi
    fi

    if [ "$include_agents" = "true" ]; then
        add_unique_path ".github/agents/README.md"
        add_unique_path ".github/prompts"
        add_unique_path ".github/agents/architect.agent.md"
        add_unique_path ".github/agents/reviewer.agent.md"
        add_unique_path ".github/agents/tester.agent.md"
        add_unique_path ".github/agents/refactor.agent.md"
        add_unique_path ".github/agents/documentation.agent.md"

        add_unique_path ".opencode/README.md"
        add_unique_path ".opencode/opencode.json"
        add_unique_path ".opencode/commands"
        add_unique_path ".opencode/agents/architect.md"
        add_unique_path ".opencode/agents/reviewer.md"
        add_unique_path ".opencode/agents/tester.md"
        add_unique_path ".opencode/agents/refactor.md"
        add_unique_path ".opencode/agents/documentation.md"

        # Antigravity (.agents/): rules + core SDD/role skills, physical files only.
        add_unique_path ".agents/README.md"
        add_unique_path ".agents/rules/constitution.md"
        add_unique_path ".agents/skills/spec-propose/SKILL.md"
        add_unique_path ".agents/skills/spec-plan/SKILL.md"
        add_unique_path ".agents/skills/spec-tasks/SKILL.md"
        add_unique_path ".agents/skills/spec-verify/SKILL.md"
        add_unique_path ".agents/skills/system-architect/SKILL.md"
        add_unique_path ".agents/skills/code-reviewer/SKILL.md"
        add_unique_path ".agents/skills/test-runner/SKILL.md"
        add_unique_path ".agents/skills/refactor-guide/SKILL.md"
        add_unique_path ".agents/skills/doc-writer/SKILL.md"

        for framework in ${frontend_frameworks[@]+"${frontend_frameworks[@]}"}; do
            case "$framework" in
                nextjs)
                    add_unique_path ".github/agents/expert-nextjs-developer.agent.md"
                    add_unique_path ".opencode/agents/nextjs-architect.md"
                    add_unique_path ".agents/skills/nextjs-architect/SKILL.md"
                    ;;
                angular)
                    add_unique_path ".github/agents/expert-angular-developer.agent.md"
                    add_unique_path ".opencode/agents/angular-architect.md"
                    add_unique_path ".agents/skills/angular-architect/SKILL.md"
                    ;;
            esac
        done
        if [ ${#frontend_frameworks[@]} -gt 0 ]; then
            add_unique_path ".github/instructions/FRONTEND_INSTRUCTIONS.md"
            add_unique_path ".agents/rules/frontend-rules.md"
        fi

        for framework in ${backend_frameworks[@]+"${backend_frameworks[@]}"}; do
            case "$framework" in
                fastapi)
                    add_unique_path ".github/agents/expert-fastapi-developer.agent.md"
                    add_unique_path ".opencode/agents/fastapi-architect.md"
                    add_unique_path ".agents/skills/fastapi-architect/SKILL.md"
                    ;;
                django)
                    add_unique_path ".github/agents/expert-django-developer.agent.md"
                    add_unique_path ".opencode/agents/django-architect.md"
                    add_unique_path ".agents/skills/django-architect/SKILL.md"
                    ;;
                express)
                    add_unique_path ".github/agents/expert-express-developer.agent.md"
                    add_unique_path ".opencode/agents/express-architect.md"
                    add_unique_path ".agents/skills/express-architect/SKILL.md"
                    ;;
            esac
        done
        if [ ${#backend_frameworks[@]} -gt 0 ]; then
            add_unique_path ".github/instructions/BACKEND_INSTRUCTIONS.md"
            add_unique_path ".agents/rules/backend-rules.md"
        fi

        if [ "$include_mobile" = "true" ]; then
            add_unique_path ".github/agents/expert-react-native-developer.agent.md"
            add_unique_path ".opencode/agents/react-native-architect.md"
            add_unique_path ".agents/skills/react-native-architect/SKILL.md"
            add_unique_path ".github/instructions/MOBILE_INSTRUCTIONS.md"
            add_unique_path ".agents/rules/mobile-rules.md"
        fi
    fi

    local relative
    for relative in ${paths_to_copy[@]+"${paths_to_copy[@]}"}; do
        expand_selection_files "$relative"
    done

    if [ "$is_update_run" = true ]; then
        section "Syncing selected files"
    else
        section "Copying selected files"
    fi

    local file_rel
    for file_rel in ${files_to_sync[@]+"${files_to_sync[@]}"}; do
        sync_file "$file_rel"
    done

    write_kit_config "$target_path"

    if [ "$is_update_run" = true ]; then
        section "Update summary"
    else
        section "Install summary"
    fi

    local entry
    ok "Added (new): ${#added[@]}"
    for entry in ${added[@]+"${added[@]}"}; do
        echo "  + $entry"
    done

    if [ ${#updated[@]} -gt 0 ] || [ "$is_update_run" = true ]; then
        cyan "Updated: ${#updated[@]}"
        for entry in ${updated[@]+"${updated[@]}"}; do
            echo "  ~ $entry"
        done
    fi

    if [ ${#unchanged[@]} -gt 0 ]; then
        muted "Unchanged (already up to date): ${#unchanged[@]}"
    fi

    if [ ${#skipped[@]} -gt 0 ]; then
        prompt_yellow "Skipped (existing differs): ${#skipped[@]}"
        for entry in ${skipped[@]+"${skipped[@]}"}; do
            echo "  ! $entry" >&2
        done
        prompt_yellow "Tip: Re-run and choose overwrite ('y') to pull upstream updates for skipped files."
    fi

    echo ""
    cyan "Saved selection manifest to $CONFIG_FILE_NAME for 1-step future updates."

    if [ ${#updated[@]} -gt 0 ]; then
        prompt_yellow "Run 'git diff' to review updated guideline files and restore any project-specific customizations."
    fi

    if [ "$is_update_run" = false ]; then
        section "Read these first"
        echo "1. CONSTITUTION.md"
        echo "2. docs/architecture/ARCHITECTURE_GUIDELINE.md"
        echo "3. docs/shared/"
        if [ ${#frontend_frameworks[@]} -gt 0 ]; then
            echo "4. the copied frontend framework doc(s) in docs/frontend/"
        fi
        if [ ${#backend_frameworks[@]} -gt 0 ]; then
            echo "4. the copied backend framework doc(s) in docs/backend/"
        fi
        if [ "$include_mobile" = "true" ]; then
            echo "4. docs/mobile/"
        fi

        echo ""
        cyan "Trim or rewrite anything that does not match the target repo before real feature work starts."
    fi
}

main "$@"
