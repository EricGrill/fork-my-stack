#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
expected_version="${OPENCLAW_VERSION:-2026.11.11}"
test_root=$(mktemp -d "${TMPDIR:-/tmp}/fork-my-stack-smoke.XXXXXX")
trap 'rm -rf "$test_root"' EXIT

export HOME="$test_root/home"
export OPENCLAW_STATE_DIR="$test_root/state"
export OPENCLAW_CONFIG_PATH="$test_root/active/openclaw.json"
export OPENCLAW_LOAD_SHELL_ENV=0
export XDG_CACHE_HOME="$test_root/cache"
export XDG_CONFIG_HOME="$test_root/xdg-config"
export XDG_STATE_HOME="$test_root/xdg-state"
mkdir -p "$HOME"

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

assert_file() {
  [[ -f "$1" ]] || fail "expected file: $1"
}

assert_no_path() {
  [[ ! -e "$1" && ! -L "$1" ]] || fail "expected no path: $1"
}

run_setup() {
  local output
  if ! output=$(/bin/bash "$repo_root/setup.sh" --yes 2>&1); then
    printf '%s\n' "$output" >&2
    fail "setup.sh --yes failed"
  fi
  printf '%s\n' "$output"
}

validate_config() {
  local output
  if ! output=$(openclaw config validate --json 2>&1); then
    printf '%s\n' "$output" >&2
    fail "OpenClaw rejected the installed config"
  fi
  printf '%s\n' "$output"
}

actual_version=$(openclaw --version)
[[ "$actual_version" == *"$expected_version"* ]] || \
  fail "expected OpenClaw $expected_version, got $actual_version"

run_setup
assert_file "$OPENCLAW_STATE_DIR/workspace/USER.md"
assert_file "$OPENCLAW_STATE_DIR/crons/channel-monitor.json"
assert_file "$OPENCLAW_CONFIG_PATH"
workspace=$(openclaw config get agents.defaults.workspace)
[[ "$workspace" == "$OPENCLAW_STATE_DIR/workspace" ]] || \
  fail "installed workspace is $workspace, expected $OPENCLAW_STATE_DIR/workspace"
validate_config
printf 'ok 1 - fresh install with OpenClaw %s\n' "$expected_version"

printf 'custom user settings\n' >"$OPENCLAW_STATE_DIR/workspace/USER.md"
printf 'custom local file\n' >"$OPENCLAW_STATE_DIR/workspace/LOCAL.md"
repeat_output=$(/bin/bash "$repo_root/setup.sh" --yes 2>&1) || {
  printf '%s\n' "$repeat_output" >&2
  fail "repeat setup failed"
}
printf '%s\n' "$repeat_output"
[[ "$(<"$OPENCLAW_STATE_DIR/workspace/USER.md")" == "custom user settings" ]] || \
  fail "repeat install replaced custom user settings"
[[ "$(<"$OPENCLAW_STATE_DIR/workspace/LOCAL.md")" == "custom local file" ]] || \
  fail "repeat install removed a custom local file"
[[ "$repeat_output" == *"0 replaced"* ]] || fail "repeat install unexpectedly replaced files"
assert_no_path "$OPENCLAW_STATE_DIR/backups"
validate_config
leftover=$(find "$OPENCLAW_STATE_DIR" "$test_root/active" -name '*.setup-tmp.*' -print -quit)
[[ -z "$leftover" ]] || fail "setup left a temporary file: $leftover"
printf 'ok 2 - repeat install preserves local changes and remains valid\n'
