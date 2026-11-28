#!/bin/bash

set -euo pipefail

DRY_RUN=0
ASSUME_YES=0
FORCE=0
STAGE_DIR=""
BACKUP_DIR=""
CONFIG_CHANGED=0

usage() {
    printf '%s\n' \
        'Usage: ./setup.sh [--dry-run] [--yes] [--force]' \
        '' \
        '  --dry-run  Print the install plan without making any writes.' \
        '  --yes      Confirm prompts for noninteractive installation.' \
        '  --force    Back up and replace differing existing files.' \
        '  --help     Show this help text.' \
        '' \
        'Existing files are preserved by default. --yes does not enable overwrites.'
}

fail() {
    printf 'Error: %s\n' "$1" >&2
    exit 1
}

cleanup() {
    if [[ -n "$STAGE_DIR" && -d "$STAGE_DIR" ]]; then
        rm -rf "$STAGE_DIR"
    fi
}

destination_path() {
    local relative_path="$1"
    if [[ "$relative_path" == "config/openclaw.json" ]]; then
        printf '%s\n' "$CONFIG_PATH"
    else
        printf '%s/%s\n' "$OPENCLAW_DIR" "$relative_path"
    fi
}

copy_file() {
    local source_file="$1"
    local relative_path="$2"
    local destination
    local temporary
    destination="$(destination_path "$relative_path")"
    temporary="${destination}.setup-tmp.$$"

    mkdir -p "$(dirname "$destination")"
    if [[ -e "$temporary" || -L "$temporary" ]]; then
        printf 'Error: temporary destination already exists: %s\n' "$temporary" >&2
        return 1
    fi
    if ! cp -p "$source_file" "$temporary"; then
        printf 'Error: failed to copy %s to %s\n' "$source_file" "$destination" >&2
        rm -f "$temporary"
        return 1
    fi
    if ! mv "$temporary" "$destination"; then
        printf 'Error: failed to install %s\n' "$destination" >&2
        rm -f "$temporary"
        return 1
    fi
    if [[ "$relative_path" == "config/openclaw.json" ]]; then
        CONFIG_CHANGED=1
    fi
    printf 'Installed %s\n' "$relative_path"
}

replace_file() {
    local source_file="$1"
    local relative_path="$2"
    local destination
    local backup="$BACKUP_DIR/$relative_path"
    destination="$(destination_path "$relative_path")"

    mkdir -p "$(dirname "$backup")"
    if ! mv "$destination" "$backup"; then
        printf 'Error: failed to back up %s\n' "$destination" >&2
        return 1
    fi
    printf 'Backed up %s to %s\n' "$relative_path" "$backup"
    if ! copy_file "$source_file" "$relative_path"; then
        printf 'Error: restoring %s after the failed copy\n' "$relative_path" >&2
        mv "$backup" "$destination"
        return 1
    fi
}

while (( $# > 0 )); do
    case "$1" in
        --dry-run|-n)
            DRY_RUN=1
            ;;
        --yes|-y)
            ASSUME_YES=1
            ;;
        --force|-f)
            FORCE=1
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            printf 'Error: unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

[[ -n "${HOME:-}" ]] || fail 'HOME must be set.'

required_commands='git openclaw chmod cp date diff dirname find mkdir mktemp mv rm'
missing_commands=()
for command_name in $required_commands; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        missing_commands+=("$command_name")
    fi
done
if (( ${#missing_commands[@]} > 0 )); then
    printf 'Error: missing required commands: %s\n' "${missing_commands[*]}" >&2
    printf 'Install the missing prerequisites and rerun setup. OpenClaw: https://docs.openclaw.ai\n' >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPENCLAW_DIR="${OPENCLAW_STATE_DIR:-$HOME/.openclaw}"
WORKSPACE_DIR="$OPENCLAW_DIR/workspace"
CONFIG_PATH="$(openclaw config file)"
CONFIG_PATH="${CONFIG_PATH:-$OPENCLAW_DIR/openclaw.json}"
CONFIG_PATH="${CONFIG_PATH/#\~/$HOME}"
components=(workspace config crons)
for component in "${components[@]}"; do
    [[ -d "$SCRIPT_DIR/$component" ]] || fail "Missing source directory: $SCRIPT_DIR/$component"
done

trap cleanup EXIT

if (( DRY_RUN )); then
    PLAN_ROOT="$SCRIPT_DIR"
else
    STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/fork-my-stack-setup.XXXXXX")"
    for component in "${components[@]}"; do
        mkdir -p "$STAGE_DIR/$component"
        cp -R -p "$SCRIPT_DIR/$component/." "$STAGE_DIR/$component/"
        if ! diff -r "$SCRIPT_DIR/$component" "$STAGE_DIR/$component"; then
            fail "Staged $component files failed validation."
        fi
    done
    PLAN_ROOT="$STAGE_DIR"
fi

new_files=()
unchanged_files=()
preserved_files=()
replace_files=()
for component in "${components[@]}"; do
    while IFS= read -r -d '' source_file; do
        relative_path="${source_file#"$PLAN_ROOT"/}"
        destination="$(destination_path "$relative_path")"
        if [[ ! -e "$destination" && ! -L "$destination" ]]; then
            new_files+=("$relative_path")
        elif [[ -f "$destination" ]] && diff -q "$source_file" "$destination" >/dev/null 2>&1; then
            unchanged_files+=("$relative_path")
        elif (( FORCE )); then
            replace_files+=("$relative_path")
        else
            preserved_files+=("$relative_path")
        fi
    done < <(find "$PLAN_ROOT/$component" -type f -print0)
done

printf 'Plan: %d new, %d unchanged, %d preserved, %d to replace.\n' \
    "${#new_files[@]}" "${#unchanged_files[@]}" "${#preserved_files[@]}" "${#replace_files[@]}"

if (( DRY_RUN )); then
    if (( ${#new_files[@]} > 0 )); then
        for relative_path in "${new_files[@]}"; do
            printf 'Would install %s\n' "$relative_path"
        done
    fi
    if (( ${#preserved_files[@]} > 0 )); then
        for relative_path in "${preserved_files[@]}"; do
            printf 'Would preserve %s\n' "$relative_path"
        done
    fi
    if (( ${#replace_files[@]} > 0 )); then
        for relative_path in "${replace_files[@]}"; do
            printf 'Would back up and replace %s\n' "$relative_path"
        done
    fi
    printf 'Dry run complete. No files changed.\n'
    exit 0
fi

if (( ${#replace_files[@]} > 0 && ! ASSUME_YES )); then
    if [[ -t 0 && -t 1 ]]; then
        if ! read -r -p "Back up and overwrite ${#replace_files[@]} existing file(s)? (y/N) " REPLY; then
            printf '\nSetup cancelled. No files changed.\n'
            exit 0
        fi
        case "$REPLY" in
            y|Y|yes|Yes|YES)
                ;;
            *)
                printf 'Setup cancelled. No files changed.\n'
                exit 0
                ;;
        esac
    else
        fail 'Overwriting existing files in a noninteractive session requires --yes.'
    fi
fi

mkdir -p "$OPENCLAW_DIR"
chmod 700 "$OPENCLAW_DIR"

if (( ${#replace_files[@]} > 0 )); then
    BACKUP_DIR="$OPENCLAW_DIR/backups/setup-$(date +%Y%m%d_%H%M%S)-$$"
    [[ ! -e "$BACKUP_DIR" && ! -L "$BACKUP_DIR" ]] || fail "Backup path already exists: $BACKUP_DIR"
    mkdir -p "$BACKUP_DIR"
    for relative_path in "${replace_files[@]}"; do
        replace_file "$PLAN_ROOT/$relative_path" "$relative_path"
    done
fi

if (( ${#new_files[@]} > 0 )); then
    for relative_path in "${new_files[@]}"; do
        copy_file "$PLAN_ROOT/$relative_path" "$relative_path"
    done
fi

if (( CONFIG_CHANGED )); then
    openclaw config set agents.defaults.workspace "$WORKSPACE_DIR"
fi
openclaw config validate

printf 'Setup complete: %d installed, %d unchanged, %d preserved, %d replaced.\n' \
    "${#new_files[@]}" "${#unchanged_files[@]}" "${#preserved_files[@]}" "${#replace_files[@]}"
if [[ -n "$BACKUP_DIR" ]]; then
    printf 'Backups: %s\n' "$BACKUP_DIR"
fi
printf 'Next: configure models, channels, and gateway auth with openclaw onboard.\n'
