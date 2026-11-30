#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
expected_version="${OPENCLAW_VERSION:-2026.11.11}"

if ! command -v openclaw >/dev/null 2>&1; then
  printf 'error: OpenClaw %s is required\n' "$expected_version" >&2
  exit 1
fi

actual_version=$(openclaw --version)
if [[ "$actual_version" != *"$expected_version"* ]]; then
  printf 'error: expected OpenClaw %s, got %s\n' "$expected_version" "$actual_version" >&2
  exit 1
fi

temp_dir=$(mktemp -d "${TMPDIR:-/tmp}/fork-my-stack-config.XXXXXX")
trap 'rm -rf "$temp_dir"' EXIT
mkdir -p "$temp_dir/home" "$temp_dir/state"

validation_output=$(
  HOME="$temp_dir/home" \
  OPENCLAW_STATE_DIR="$temp_dir/state" \
  OPENCLAW_CONFIG_PATH="$repo_root/config/openclaw.json" \
  OPENCLAW_LOAD_SHELL_ENV=0 \
  openclaw config validate --json
)
printf '%s\n' "$validation_output"
printf 'OpenClaw %s accepted config/openclaw.json.\n' "$expected_version"
