# Safe environment variables and secrets

OpenClaw treats a workspace `.env` as lower-trust input. It ignores provider credentials, endpoint redirects, and every `OPENCLAW_*` runtime control loaded from that file. Do not put gateway tokens or provider credentials in a `.env` in this repository, even though `.gitignore` excludes it.

The official [environment variable reference](https://docs.openclaw.ai/help/environment) is the supported operator contract. `.env.example` is a placeholder reference for a trusted global runtime file, not a file to copy into the workspace. Model IDs in this guide are configuration examples only; see [Compatibility and validated releases](compatibility.md).

## Use a trusted source

The recommended local source is `~/.openclaw/.env`, or `$OPENCLAW_STATE_DIR/.env` when using a custom state directory:

```bash
mkdir -p ~/.openclaw
touch ~/.openclaw/.env
chmod 700 ~/.openclaw
chmod 600 ~/.openclaw/.env
$EDITOR ~/.openclaw/.env
```

Add placeholders like these, replacing them locally with real values:

```bash
OPENCLAW_GATEWAY_TOKEN=replace-with-a-long-random-token
OPENCLAW_GATEWAY_URL=ws://127.0.0.1:18789
ANTHROPIC_API_KEY=replace-with-your-anthropic-key
OPENAI_API_KEY=replace-with-your-openai-key
CEREBRAS_API_KEY=replace-with-your-cerebras-key
```

Other trusted sources are:

- The Gateway process environment, including a protected service manager, container secret, or CI secret.
- The `env.vars` block in `~/.openclaw/openclaw.json`, with file permissions restricted to the owner.
- Optional login-shell import through `env.shellEnv.enabled` or `OPENCLAW_LOAD_SHELL_ENV=1`.

OpenClaw generally does not override values already present in the process environment. Check the process and service configuration if a value in a dotenv file appears to be ignored.

## Reference secrets from configuration

Committed configuration should contain references, not credentials. Edit `~/.openclaw/openclaw.json` (JSON5) and quote `${VAR}` references so they remain valid JSON5 strings:

```json5
{
  agents: {
    defaults: {
      model: {
        primary: "anthropic/claude-opus-4-6",
      },
    },
  },
  models: {
    providers: {
      cerebras: {
        baseUrl: "https://api.cerebras.ai/v1",
        apiKey: "${CEREBRAS_API_KEY}",
        api: "openai-completions",
        models: [
          { id: "gpt-oss-120b", name: "GPT OSS 120B (Cerebras)" },
        ],
      },
    },
  },
}
```

The Gateway loads the active file reported by `openclaw config file`, defaulting to `~/.openclaw/openclaw.json`. For a new setup, `setup.sh` copies `config/openclaw.json` to that path and leaves an existing configuration unchanged.

OpenClaw resolves `${VAR}` when activating configuration, including configuration pulled in with `$include`. A missing or empty variable remains a visible placeholder and emits a warning. Dotenv values themselves are not interpolated, so use fully resolved values and absolute paths where required.

For supported credential fields, a SecretRef can keep a key in an owner-only file instead of configuration or a dotenv file:

```json5
{
  secrets: {
    providers: {
      cerebras_key_file: {
        source: "file",
        path: "~/.openclaw/secrets/cerebras-api-key.txt",
        mode: "singleValue",
      },
    },
  },
  models: {
    providers: {
      cerebras: {
        baseUrl: "https://api.cerebras.ai/v1",
        apiKey: { source: "file", provider: "cerebras_key_file", id: "value" },
        api: "openai-completions",
        models: [
          { id: "gpt-oss-120b", name: "GPT OSS 120B (Cerebras)" },
        ],
      },
    },
  },
}
```

Protect file-backed secrets with `chmod 600` and their parent directory with `chmod 700`. Use SecretRefs only on fields that support them. The `env.vars` block accepts literal strings and does not resolve SecretRefs or `file:...` shorthand. See [Secrets management](https://docs.openclaw.ai/gateway/secrets) for the supported credential surface.

## Never commit real credentials

- Keep real values out of `.env.example`, configuration templates, guides, tickets, and Git history.
- Do not rely on `.gitignore` as secret protection. It prevents accidental tracking, not disclosure through other means.
- Use placeholders in committed files and rotate any credential that was exposed.
- Configure model choices in OpenClaw configuration, not undocumented variables such as `DEFAULT_MODEL` or `REASONING_MODEL`.

Run the repository contract check after editing the example or model documentation:

```bash
./scripts/check-env-example.sh
```
