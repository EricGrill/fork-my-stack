# Compatibility and release maintenance

Releases document tested repository snapshots. They do not certify every current provider model or automatically update user installations.

## Quarterly compatibility review

A maintainer reviews compatibility during January, April, July, and October. After this workflow reaches the default branch, `.github/workflows/compatibility-review.yml` creates one open GitHub issue per quarter using `.github/compatibility-review-template.md`. An already open review issue prevents duplicates. Maintainers can also run the workflow manually.

The review owner must:

1. Check the OpenClaw release notes and supported update path, Ollama releases, operating system runners, and every model example.
2. Choose an explicit candidate OpenClaw version and update the CI pin only in a pull request.
3. Run `./scripts/validate.sh`, `./tests/setup_test.sh`, and `./tests/install_smoke_test.sh` with the candidate CLI and isolated state. Require the GitHub `Validate`, `Smoke test (ubuntu-24.04)`, and `Smoke test (macos-15)` checks.
4. Test model substitutions only with authorized provider access and non-sensitive prompts. Record the exact provider, tag, runtime, OS, date, and evidence. No credentials or private prompts belong in the issue or repository.
5. Update [the compatibility matrix](compatibility.md), all model examples, and the last-review date. Mark untested rows honestly instead of carrying forward an old validation claim.
6. Test upgrade and rollback with a verified archive and an isolated restore. Note schema or service limitations in the changelog.
7. Close the review issue only after the documentation pull request merges and its evidence is linked. Open a corrective issue immediately when a validated combination fails.

A quarter with no version changes still requires a review. Change the review date only after the checks actually run.

## Changelog policy

`CHANGELOG.md` records user-visible changes that were validated before release. Group entries under Added, Changed, Fixed, or Removed, and link the relevant pull request or CI run. State validation boundaries, especially when model, channel, Ollama, upgrade, or restore behavior was not tested.

Do not copy commit titles wholesale or list speculative work. Unreleased changes stay under `Unreleased` until their validation is complete. Release notes use the corresponding changelog entry.

## Release gates

Every tagged release must satisfy all gates on the exact commit to be tagged:

- The config migration from CHA-5867 is merged.
- The config and documentation contract checks pass.
- `tests/setup_test.sh` passes.
- Fresh-install and repeat-install smoke tests pass on Ubuntu 24.04 and macOS 15.
- The compatibility matrix names the tested OpenClaw version and review date.
- The changelog entry contains only validated changes and explicit validation limits.
- The branch is merged to `main` through review. Never tag an unmerged pull request head as a repository release.

For the initial v0.1.0 release, this maintenance pull request must merge first. The release manager then confirms green CI on the resulting `main` commit before creating the tag. If any gate fails, fix it through another pull request and leave the release unpublished.

## Publish a release

Run these maintainer commands only after the gates pass:

```bash
git switch main
git pull --ff-only origin main
RELEASE_SHA="$(git rev-parse HEAD)"
VERSION="v0.1.0"
gh run list --repo EricGrill/fork-my-stack --commit "$RELEASE_SHA" --limit 20
```

Confirm that every required run belongs to `$RELEASE_SHA` and passed. Create the release interactively so the notes can be taken from the matching `CHANGELOG.md` section:

```bash
gh release create "$VERSION" \
  --repo EricGrill/fork-my-stack \
  --target "$RELEASE_SHA" \
  --title "Fork My Stack $VERSION"
```

Verify that the tag points to `$RELEASE_SHA` and that the release notes match the changelog. Do not move an existing tag. Publish a patch release with a new changelog entry if a release needs correction.
