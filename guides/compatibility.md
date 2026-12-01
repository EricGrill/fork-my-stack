# Compatibility and validated releases

**Last compatibility review: 2026-12-01.**

The current tested repository release is [v0.1.0](https://github.com/EricGrill/fork-my-stack/releases/tag/v0.1.0). A version or model that is not listed as tested has unknown compatibility, not a promise of support or a claim that it is broken.

## What validation means

- **Installer and schema tested:** the pinned CLI accepted the starter config and the fresh-install and repeat-install smoke tests passed with isolated temporary state.
- **Configuration example accepted:** OpenClaw accepted the JSON5 syntax and schema. The provider was not contacted and the model did not generate a response.
- **Example only:** the tag illustrates configuration or routing policy. No maintainer validation is recorded.
- **Maintainer validated:** a maintainer ran the stated check on the stated versions and linked dated evidence. This label is never inferred from a successful schema check.

CI does not start a gateway, contact a model or messaging provider, read user credentials, or require Ollama.

## OpenClaw and operating system matrix

| Fork My Stack release | OpenClaw | Operating system | Validation | Evidence |
|---|---|---|---|---|
| v0.1.0 | 2026.11.11 | Ubuntu 24.04 | Fresh and repeat install, config schema, shell checks, documentation contracts | [CI workflow](https://github.com/EricGrill/fork-my-stack/actions/workflows/ci.yml), 2026-12-01 |
| v0.1.0 | 2026.11.11 | macOS 15 | Fresh and repeat install with isolated temporary state | [CI workflow](https://github.com/EricGrill/fork-my-stack/actions/workflows/ci.yml), 2026-12-01 |

Other OpenClaw versions and operating systems, including Windows, have no recorded maintainer validation. The local shell's OpenClaw version is not evidence for this matrix. Update the pinned version in `.github/workflows/ci.yml`, the setup documentation, and this table together, then link the passing run for the exact release commit.

## Ollama matrix

| Ollama version | Operating system | Status |
|---|---|---|
| No version pinned or validated | All | Ollama installation and inference are outside current CI coverage |

A user can validate a chosen Ollama release locally with the sanity prompts in [Ollama Setup](ollama-setup.md). That user check does not change the maintainer validation status in this repository.

## Model examples and validation status

**No model tag currently has recorded maintainer runtime validation.** The shared examples are consistent so a substitution is deliberate and reviewable, not because every provider or tag has been tested.

| Example model ID | Used for | Recorded validation |
|---|---|---|
| `anthropic/claude-opus-4-6` | Primary model in starter config and primary/fallback examples | Starter config and the JSON5 example in `guides/secrets.md` are schema checked; no model call |
| `openai/gpt-4.1` | Frontier fallback and policy examples | Example only; no model call |
| `openai-codex/gpt-5.3-codex` | Coding lane pseudocode and task map | Example only; no model call |
| `ollama/phi4:14b` | Low-cost, frequent local tasks | Example only; Ollama and model not tested by CI |
| `ollama/gemma3:27b` | General local tasks and fallback | Example only; Ollama and model not tested by CI |
| `ollama/qwen3:30b` | Heavier local reasoning | Example only; Ollama and model not tested by CI |
| `cerebras/gpt-oss-120b` with provider model ID `gpt-oss-120b` | SecretRef and provider configuration examples | JSON5 schema checked with a dummy credential; no provider or model call |

Do not add a maintainer-validated model row without the exact provider, model tag, OpenClaw version, operating system, test date, and a link to reproducible evidence. Do not record real prompts, private output, credentials, or provider keys as evidence.

## Substitute a model safely

1. Check the provider's current model identifier and the [OpenClaw model reference](https://docs.openclaw.ai/concepts/models). Provider availability and account access are separate from repository compatibility.
2. Record the current model and create a verified backup using [Backup and verify](upgrade-and-recovery.md#backup-and-verify).
3. Edit the active file reported by `openclaw config file`. Change only the intended `agents.defaults.model.primary`, fallback, or provider model ID. Preserve the `provider/model-id` form and the existing `main` agent and workspace.
4. Pull an Ollama example explicitly before using it, for example `ollama pull phi4:14b`. Model tags are case-sensitive and a new tag can change quality, memory use, cost, and latency.
5. Validate configuration and local health:

   ```bash
   openclaw config validate
   openclaw doctor
   openclaw agents list
   ```

6. Test one non-sensitive turn with the selected route. `openclaw agent --local -m "Reply with OK."` tests the default route and can incur provider charges. For an Ollama route, also run a direct `ollama run <tag> "Reply with OK."` sanity check.
7. Keep the previous model as a fallback until the new route passes the tasks that matter to you. If validation fails, restore the previous model value or follow [Rollback](upgrade-and-recovery.md#rollback).

Never infer support from a model name appearing in this repository. Do not enable automatic upgrades or change every route at once.
