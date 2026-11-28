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

if [[ "$failures" -gt 0 ]]; then
  printf 'OpenClaw documentation contract check failed with %d error(s).\n' "$failures" >&2
  exit 1
fi

printf 'OpenClaw documentation contract check passed.\n'
