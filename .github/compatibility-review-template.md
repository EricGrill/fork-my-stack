# Quarterly compatibility review

Complete this review against a pull request and link evidence before closing the issue.

- [ ] Review current OpenClaw releases and select an explicit candidate version.
- [ ] Review the Ubuntu and macOS CI runners and the Ollama setup guide.
- [ ] Run config, documentation, installer regression, and isolated smoke validation.
- [ ] Require green `Validate`, `Smoke test (ubuntu-24.04)`, and `Smoke test (macos-15)` checks on the release candidate.
- [ ] Reconcile every model example and record only provider or model checks actually performed.
- [ ] Test upgrade, rollback, and isolated restore when those paths changed.
- [ ] Update `guides/compatibility.md` with the actual review date and evidence.
- [ ] Update `CHANGELOG.md` with validated changes and remaining validation limits.
- [ ] Merge the review pull request and link it here.

Do not attach credentials, private prompts, private model output, or user state. An empty runtime validation result is valid evidence, but it must not be described as a passing model test.
