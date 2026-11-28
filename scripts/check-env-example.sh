#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
env_example="$repo_root/.env.example"
expected_model="anthropic/claude-opus-4-6"
expected_model_comment="# The repository's default model example is $expected_model."
failures=0
variable_count=0
model_comment_found=false
seen_gateway_token=false
seen_gateway_url=false

fail() {
  printf 'error: %s\n' "$*" >&2
  failures=$((failures + 1))
}

is_supported_operator_var() {
  case "$1" in
    OPENCLAW_HOME|OPENCLAW_STATE_DIR|OPENCLAW_CONFIG_PATH|OPENCLAW_WORKSPACE_DIR|OPENCLAW_PROFILE|OPENCLAW_GIT_DIR|OPENCLAW_INCLUDE_ROOTS|OPENCLAW_SQLITE_LIBRARY)
      return 0
      ;;
    OPENCLAW_GATEWAY_URL|OPENCLAW_GATEWAY_PORT|OPENCLAW_GATEWAY_TOKEN|OPENCLAW_GATEWAY_PASSWORD|OPENCLAW_MAX_PREAUTH_CONNECTIONS_PER_IP)
      return 0
      ;;
    OPENCLAW_LOG_LEVEL|OPENCLAW_DEBUG_MODEL_TRANSPORT|OPENCLAW_DEBUG_MODEL_PAYLOAD|OPENCLAW_DEBUG_SSE|OPENCLAW_DEBUG_CODE_MODE|OPENCLAW_DIAGNOSTICS|OPENCLAW_DIAGNOSTICS_TIMELINE_PATH|OPENCLAW_DIAGNOSTICS_EVENT_LOOP)
      return 0
      ;;
    OPENCLAW_CONFIG_READONLY|OPENCLAW_CONFIG_READONLY_NOTICE|OPENCLAW_GATEWAY_RESTART_RESUME_SCOPE|OPENCLAW_LOAD_SHELL_ENV|OPENCLAW_SHELL_ENV_TIMEOUT_MS|OPENCLAW_EXEC_SHELL_SNAPSHOT|OPENCLAW_OFFLINE|OPENCLAW_BROWSER_HEADLESS|OPENCLAW_DISABLE_BONJOUR|OPENCLAW_NO_AUTO_UPDATE|OPENCLAW_ALLOW_INSECURE_PRIVATE_WS|OPENCLAW_ALLOW_MULTI_GATEWAY|OPENCLAW_SKIP_CHANNELS|OPENCLAW_THEME)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

while IFS= read -r line || [[ -n "$line" ]]; do
  [[ "$line" == "$expected_model_comment" ]] && model_comment_found=true

  if [[ "$line" =~ ^[[:space:]]*$ || "$line" =~ ^[[:space:]]*# ]]; then
    continue
  fi

  if [[ "$line" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)= ]]; then
    name="${BASH_REMATCH[1]}"
    variable_count=$((variable_count + 1))

    if ! is_supported_operator_var "$name"; then
      fail "$name is not in the documented OpenClaw operator contract: https://docs.openclaw.ai/help/environment"
    fi

    case "$name" in
      OPENCLAW_GATEWAY_TOKEN) seen_gateway_token=true ;;
      OPENCLAW_GATEWAY_URL) seen_gateway_url=true ;;
    esac
  else
    fail ".env.example contains a non-comment line that is not an assignment: $line"
  fi
done < "$env_example"

[[ "$variable_count" -gt 0 ]] || fail ".env.example has no operator variables"
[[ "$seen_gateway_token" == true ]] || fail ".env.example must include OPENCLAW_GATEWAY_TOKEN"
[[ "$seen_gateway_url" == true ]] || fail ".env.example must include OPENCLAW_GATEWAY_URL"
[[ "$model_comment_found" == true ]] || fail ".env.example must identify the shared default model: $expected_model"

check_default_models() {
  local relative_path="$1"
  local line
  local model

  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*default_model:[[:space:]]*([^[:space:]#]+) ]]; then
      model="${BASH_REMATCH[1]}"
    else
      continue
    fi

    if [[ "$model" != "$expected_model" ]]; then
      fail "$relative_path uses default model $model, expected $expected_model"
    fi
  done < "$repo_root/$relative_path"
}

for relative_path in \
  config/gateway-template.yaml \
  guides/multi-model-routing.md \
  guides/ollama-setup.md; do
  check_default_models "$relative_path"
done

check_json5_default_model() {
  local relative_path="$1"
  local line
  local model
  local model_found=false

  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*primary:[[:space:]]*\"([^\"]+)\" ]]; then
      model="${BASH_REMATCH[1]}"
      model_found=true
    else
      continue
    fi

    if [[ "$model" != "$expected_model" ]]; then
      fail "$relative_path uses default model $model, expected $expected_model"
    fi
  done < "$repo_root/$relative_path"

  [[ "$model_found" == true ]] || fail "$relative_path must configure the default model with agents.defaults.model.primary"
}

check_json5_default_model guides/secrets.md

while IFS= read -r line || [[ -n "$line" ]]; do
  if [[ "$line" =~ ^[[:space:]]*(apiKey|token|botToken|appToken|signingSecret):[[:space:]]+YOUR_ ]]; then
    fail "config/gateway-template.yaml contains a literal credential placeholder; use \${VAR} substitution instead"
  fi
done < "$repo_root/config/gateway-template.yaml"

check_openclaw_examples() {
  local temp_dir
  local example_count
  local example_index
  local example
  local validation_output

  if ! command -v openclaw >/dev/null 2>&1; then
    printf 'OpenClaw is not installed; skipping JSON5 example validation.\n'
    return
  fi

  temp_dir=$(mktemp -d)
  mkdir -p \
    "$temp_dir/examples" \
    "$temp_dir/state" \
    "$temp_dir/home/.openclaw/secrets"
  printf 'dummy-cerebras-api-key\n' > "$temp_dir/home/.openclaw/secrets/cerebras-api-key.txt"
  chmod 700 "$temp_dir/home/.openclaw" "$temp_dir/home/.openclaw/secrets"
  chmod 600 "$temp_dir/home/.openclaw/secrets/cerebras-api-key.txt"

  if ! example_count=$(awk -v output_dir="$temp_dir/examples" '
    BEGIN { count = 0 }
    /^```json5[[:space:]]*$/ {
      if (in_block) exit 1
      in_block = 1
      count += 1
      output = sprintf("%s/example-%d.json5", output_dir, count)
      next
    }
    /^```[[:space:]]*$/ {
      if (in_block) {
        in_block = 0
        close(output)
        next
      }
    }
    in_block { print > output }
    END {
      if (in_block) exit 1
      print count
    }
  ' "$repo_root/guides/secrets.md"); then
    fail "guides/secrets.md contains an unterminated JSON5 example"
    rm -rf "$temp_dir"
    return
  fi

  if [[ "$example_count" -eq 0 ]]; then
    fail "guides/secrets.md must contain JSON5 examples"
    rm -rf "$temp_dir"
    return
  fi

  for ((example_index = 1; example_index <= example_count; example_index++)); do
    example="$temp_dir/examples/example-$example_index.json5"
    if ! validation_output=$(
      HOME="$temp_dir/home" \
      OPENCLAW_STATE_DIR="$temp_dir/state" \
      OPENCLAW_CONFIG_PATH="$example" \
      OPENCLAW_LOAD_SHELL_ENV=0 \
      CEREBRAS_API_KEY=dummy-cerebras-api-key \
      openclaw config validate --json 2>&1
    ); then
      fail "guides/secrets.md JSON5 example $example_index failed isolated OpenClaw validation"
      printf '%s\n' "$validation_output" >&2
    else
      printf 'JSON5 example %d: %s\n' "$example_index" "$validation_output"
    fi
  done

  printf 'Checked %s JSON5 example(s) with isolated OpenClaw configuration.\n' "$example_count"
  rm -rf "$temp_dir"
}

check_openclaw_examples

if [[ "$failures" -gt 0 ]]; then
  printf 'OpenClaw documentation contract check failed with %d error(s).\n' "$failures" >&2
  exit 1
fi

printf 'OpenClaw documentation contract check passed.\n'
