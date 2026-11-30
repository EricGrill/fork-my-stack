#!/bin/bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SETUP_SCRIPT="$REPO_ROOT/setup.sh"
SCRIPT_BIN="$(command -v script)"
SCRIPT_COMMAND_STRING=0
if "$SCRIPT_BIN" -q -e -c true /dev/null >/dev/null 2>&1; then
    SCRIPT_COMMAND_STRING=1
fi
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/fork-my-stack-tests.XXXXXX")"
TEST_TMP="$TEST_ROOT/tmp"
PASSED=0
STATUS=0
OUTPUT=""

mkdir -p "$TEST_TMP"
trap 'rm -rf "$TEST_ROOT"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    if [[ -n "$OUTPUT" ]]; then
        printf 'Setup output:\n%s\n' "$OUTPUT" >&2
    fi
    exit 1
}

pass() {
    PASSED=$((PASSED + 1))
    printf 'ok %d - %s\n' "$PASSED" "$1"
}

assert_status() {
    local expected="$1"
    [[ "$STATUS" -eq "$expected" ]] || fail "expected exit $expected, got $STATUS"
}

assert_file() {
    [[ -f "$1" ]] || fail "expected file: $1"
}

assert_no_path() {
    [[ ! -e "$1" && ! -L "$1" ]] || fail "expected no path: $1"
}

assert_content() {
    local expected="$2"
    local actual
    assert_file "$1"
    actual="$(<"$1")"
    [[ "$actual" == "$expected" ]] || fail "unexpected content in $1"
}

assert_file_contains() {
    local actual
    assert_file "$1"
    actual="$(<"$1")"
    [[ "$actual" == *"$2"* ]] || fail "$1 does not contain: $2"
}

assert_output_contains() {
    case "$OUTPUT" in
        *"$1"*)
            ;;
        *)
            fail "output does not contain: $1"
            ;;
    esac
}

assert_empty_tmp() {
    local first_entry
    first_entry="$(find "$TEST_TMP" -mindepth 1 -print -quit)"
    [[ -z "$first_entry" ]] || fail "setup left temporary output: $first_entry"
}

make_tools() {
    local tool_dir="$1"
    local missing="${2:-}"
    local tool
    local target

    mkdir -p "$tool_dir"
    for tool in git openclaw chmod cp date diff dirname find mkdir mktemp mv rm; do
        if [[ "$tool" == "$missing" ]]; then
            continue
        fi
        case "$tool" in
            git)
                printf '#!/bin/bash\nexit 0\n' >"$tool_dir/$tool"
                chmod +x "$tool_dir/$tool"
                ;;
            openclaw)
                # shellcheck disable=SC2016
                printf '%s\n' \
                    '#!/bin/bash' \
                    'printf "%s\n" "$*" >>"$HOME/openclaw-calls.log"' \
                    'if [[ "${1:-}" == "config" && "${2:-}" == "file" ]]; then' \
                    '    printf "%s\n" "${OPENCLAW_CONFIG_PATH:-$HOME/.openclaw/openclaw.json}"' \
                    'fi' \
                    'exit 0' >"$tool_dir/$tool"
                chmod +x "$tool_dir/$tool"
                ;;
            *)
                target="$(command -v "$tool")"
                ln -s "$target" "$tool_dir/$tool"
                ;;
        esac
    done
}

run_setup() {
    local home="$1"
    local tool_dir="$2"
    shift 2

    mkdir -p "$home"
    set +e
    OUTPUT="$(HOME="$home" PATH="$tool_dir" TMPDIR="$TEST_TMP" /bin/bash "$SETUP_SCRIPT" "$@" 2>&1)"
    STATUS=$?
    set -e
}

run_setup_pty() {
    local home="$1"
    local tool_dir="$2"
    local reply="$3"
    local command_line
    local -a setup_command
    local -a script_arguments
    shift 3

    setup_command=(/usr/bin/env HOME="$home" PATH="$tool_dir" TMPDIR="$TEST_TMP" /bin/bash "$SETUP_SCRIPT" "$@")
    if (( SCRIPT_COMMAND_STRING )); then
        printf -v command_line '%q ' "${setup_command[@]}"
        script_arguments=(-q -e -c "$command_line" /dev/null)
    else
        script_arguments=(-q /dev/null "${setup_command[@]}")
    fi

    mkdir -p "$home"
    set +e
    OUTPUT="$({ printf '%s\n' "$reply"; sleep 1; } | "$SCRIPT_BIN" "${script_arguments[@]}" 2>&1)"
    STATUS=$?
    set -e
}

fresh_dir="$TEST_ROOT/fresh"
make_tools "$fresh_dir/bin"
run_setup "$fresh_dir/home" "$fresh_dir/bin" --yes
assert_status 0
assert_file "$fresh_dir/home/.openclaw/workspace/USER.md"
assert_file "$fresh_dir/home/.openclaw/openclaw.json"
assert_file "$fresh_dir/home/.openclaw/crons/channel-monitor.json"
assert_file_contains "$fresh_dir/home/openclaw-calls.log" "config set agents.defaults.workspace $fresh_dir/home/.openclaw/workspace"
assert_file_contains "$fresh_dir/home/openclaw-calls.log" 'config validate'
assert_empty_tmp
pass 'fresh noninteractive install'

custom_paths_dir="$TEST_ROOT/custom-paths"
make_tools "$custom_paths_dir/bin"
OPENCLAW_STATE_DIR="$custom_paths_dir/home/state" \
    OPENCLAW_CONFIG_PATH="$custom_paths_dir/home/active/openclaw.json" \
    run_setup "$custom_paths_dir/home" "$custom_paths_dir/bin" --yes
assert_status 0
assert_file "$custom_paths_dir/home/state/workspace/USER.md"
assert_file "$custom_paths_dir/home/state/crons/channel-monitor.json"
assert_file "$custom_paths_dir/home/active/openclaw.json"
assert_no_path "$custom_paths_dir/home/.openclaw"
assert_file_contains "$custom_paths_dir/home/openclaw-calls.log" "config set agents.defaults.workspace $custom_paths_dir/home/state/workspace"
assert_file_contains "$custom_paths_dir/home/openclaw-calls.log" 'config validate'
assert_empty_tmp
pass 'custom state and active config paths are honored'

repeat_dir="$TEST_ROOT/repeat"
make_tools "$repeat_dir/bin"
run_setup "$repeat_dir/home" "$repeat_dir/bin" --yes
assert_status 0
printf 'custom user settings\n' >"$repeat_dir/home/.openclaw/workspace/USER.md"
printf 'custom local file\n' >"$repeat_dir/home/.openclaw/workspace/LOCAL.md"
rm "$repeat_dir/home/.openclaw/openclaw.json"
run_setup "$repeat_dir/home" "$repeat_dir/bin" --yes
assert_status 0
assert_content "$repeat_dir/home/.openclaw/workspace/USER.md" 'custom user settings'
assert_content "$repeat_dir/home/.openclaw/workspace/LOCAL.md" 'custom local file'
assert_file "$repeat_dir/home/.openclaw/openclaw.json"
run_setup "$repeat_dir/home" "$repeat_dir/bin" --yes
assert_status 0
assert_output_contains 'Plan: 0 new, 11 unchanged, 1 preserved, 0 to replace.'
assert_content "$repeat_dir/home/.openclaw/workspace/USER.md" 'custom user settings'
assert_no_path "$repeat_dir/home/.openclaw/backups"
pass 'repeat install preserves changes and restores missing files'

existing_dir="$TEST_ROOT/existing"
make_tools "$existing_dir/bin"
mkdir -p "$existing_dir/home/.openclaw/workspace"
printf 'keep my workspace\n' >"$existing_dir/home/.openclaw/workspace/USER.md"
printf 'keep my extra file\n' >"$existing_dir/home/.openclaw/workspace/EXTRA.md"
run_setup "$existing_dir/home" "$existing_dir/bin" --yes
assert_status 0
assert_content "$existing_dir/home/.openclaw/workspace/USER.md" 'keep my workspace'
assert_content "$existing_dir/home/.openclaw/workspace/EXTRA.md" 'keep my extra file'
assert_file "$existing_dir/home/.openclaw/workspace/AGENTS.md"
pass 'existing workspace is preserved by default'

nonterminal_dir="$TEST_ROOT/nonterminal"
make_tools "$nonterminal_dir/bin"
mkdir -p "$nonterminal_dir/home/.openclaw/workspace"
printf 'refuse noninteractive replacement\n' >"$nonterminal_dir/home/.openclaw/workspace/USER.md"
run_setup "$nonterminal_dir/home" "$nonterminal_dir/bin" --force
assert_status 1
assert_output_contains 'requires --yes'
assert_content "$nonterminal_dir/home/.openclaw/workspace/USER.md" 'refuse noninteractive replacement'
assert_no_path "$nonterminal_dir/home/.openclaw/config"
assert_no_path "$nonterminal_dir/home/.openclaw/backups"
pass 'non-terminal --force without --yes is refused'

declined_dir="$TEST_ROOT/declined"
make_tools "$declined_dir/bin"
mkdir -p "$declined_dir/home/.openclaw/workspace"
printf 'decline replacement\n' >"$declined_dir/home/.openclaw/workspace/USER.md"
run_setup_pty "$declined_dir/home" "$declined_dir/bin" n --force
assert_status 0
assert_output_contains 'Back up and overwrite 1 existing file(s)?'
assert_output_contains 'Setup cancelled. No files changed.'
assert_content "$declined_dir/home/.openclaw/workspace/USER.md" 'decline replacement'
assert_no_path "$declined_dir/home/.openclaw/workspace/AGENTS.md"
assert_no_path "$declined_dir/home/.openclaw/config"
assert_no_path "$declined_dir/home/.openclaw/crons"
assert_no_path "$declined_dir/home/.openclaw/backups"
assert_empty_tmp
pass 'interactive declined overwrite leaves all user files unchanged'

accepted_dir="$TEST_ROOT/accepted"
make_tools "$accepted_dir/bin"
mkdir -p "$accepted_dir/home/.openclaw/workspace"
printf 'accept replacement\n' >"$accepted_dir/home/.openclaw/workspace/USER.md"
run_setup_pty "$accepted_dir/home" "$accepted_dir/bin" y --force
assert_status 0
assert_output_contains 'Back up and overwrite 1 existing file(s)?'
assert_content "$accepted_dir/home/.openclaw/workspace/USER.md" "$(<"$REPO_ROOT/workspace/USER.md")"
assert_file "$accepted_dir/home/.openclaw/openclaw.json"
accepted_backups=("$accepted_dir/home/.openclaw/backups"/*/workspace/USER.md)
assert_content "${accepted_backups[0]}" 'accept replacement'
assert_empty_tmp
pass 'interactive accepted overwrite creates a backup and completes installation'

forced_dir="$TEST_ROOT/forced"
make_tools "$forced_dir/bin"
mkdir -p "$forced_dir/home/.openclaw/workspace"
printf 'back up my settings\n' >"$forced_dir/home/.openclaw/workspace/USER.md"
run_setup "$forced_dir/home" "$forced_dir/bin" --yes --force
assert_status 0
assert_content "$forced_dir/home/.openclaw/workspace/USER.md" "$(<"$REPO_ROOT/workspace/USER.md")"
backup_files=("$forced_dir/home/.openclaw/backups"/*/workspace/USER.md)
assert_content "${backup_files[0]}" 'back up my settings'
pass 'forced overwrite creates a backup before replacement'

dry_dir="$TEST_ROOT/dry-run"
make_tools "$dry_dir/bin"
run_setup "$dry_dir/home" "$dry_dir/bin" --dry-run --yes --force
assert_status 0
assert_output_contains 'Dry run complete. No files changed.'
assert_no_path "$dry_dir/home/.openclaw"
assert_empty_tmp
mkdir -p "$dry_dir/home/.openclaw/workspace"
printf 'dry run preservation\n' >"$dry_dir/home/.openclaw/workspace/USER.md"
run_setup "$dry_dir/home" "$dry_dir/bin" --dry-run --force
assert_status 0
assert_output_contains 'Would back up and replace workspace/USER.md'
assert_content "$dry_dir/home/.openclaw/workspace/USER.md" 'dry run preservation'
assert_no_path "$dry_dir/home/.openclaw/config"
assert_no_path "$dry_dir/home/.openclaw/backups"
assert_empty_tmp
pass 'dry-run performs no destination or staging writes'

missing_openclaw_dir="$TEST_ROOT/missing-openclaw"
make_tools "$missing_openclaw_dir/bin" openclaw
run_setup "$missing_openclaw_dir/home" "$missing_openclaw_dir/bin" --yes
assert_status 1
assert_output_contains 'missing required commands: openclaw'
assert_no_path "$missing_openclaw_dir/home/.openclaw"
assert_empty_tmp
pass 'missing OpenClaw fails before writes'

missing_git_dir="$TEST_ROOT/missing-git"
make_tools "$missing_git_dir/bin" git
run_setup "$missing_git_dir/home" "$missing_git_dir/bin" --yes
assert_status 1
assert_output_contains 'missing required commands: git'
assert_no_path "$missing_git_dir/home/.openclaw"
assert_empty_tmp
pass 'missing Git fails before writes'

copy_failure_dir="$TEST_ROOT/copy-failure"
make_tools "$copy_failure_dir/bin"
rm "$copy_failure_dir/bin/cp"
printf '#!/bin/bash\nprintf "intentional copy failure\\n" >&2\nexit 1\n' >"$copy_failure_dir/bin/cp"
chmod +x "$copy_failure_dir/bin/cp"
run_setup "$copy_failure_dir/home" "$copy_failure_dir/bin" --yes
assert_status 1
assert_output_contains 'intentional copy failure'
assert_no_path "$copy_failure_dir/home/.openclaw"
assert_empty_tmp
pass 'staging copy failure is visible and prevents installation'

printf 'All %d setup tests passed.\n' "$PASSED"
