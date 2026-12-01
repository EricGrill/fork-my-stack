# Changelog

All notable user-visible changes are documented here after validation. Dates use ISO format. Compatibility claims are limited to the evidence in [the compatibility matrix](guides/compatibility.md).

## [0.1.0] - 2026-12-01

### Added

- Current OpenClaw quick start with a schema-valid JSON5 starter configuration.
- Safe, idempotent setup with dry-run, noninteractive, preservation, and backup behavior.
- CI validation and isolated fresh-install and repeat-install smoke tests for OpenClaw 2026.11.11 on Ubuntu 24.04 and macOS 15.
- A dated compatibility matrix that separates installer and schema checks from model validation.
- Consistent model examples and a safe substitution procedure.
- Manual upgrade, rollback, backup, isolated restore, and uninstall guides based on supported OpenClaw commands.
- A quarterly compatibility issue schedule and a gated release maintenance process.

### Validation limits

- CI validates configuration and installer behavior without starting a gateway or contacting providers.
- No Ollama release, model response, messaging channel, production deployment, or live user-state migration is certified by this release.
- Upgrade and rollback instructions document supported commands; they are not evidence that every historical installation can migrate automatically.

[0.1.0]: https://github.com/EricGrill/fork-my-stack/releases/tag/v0.1.0
