# Upgrade, rollback, backup, restore, and uninstall

Use these procedures manually. This repository never upgrades or removes a user installation automatically. Check [Compatibility and validated releases](compatibility.md) first and use the exact OpenClaw version listed there.

The command examples use `2026.11.11`. Substituting a newer version is a new validation decision, not a supported no-op. Run commands as the user account that owns the installation. Do not run doctor or update repair as root against another user's state.

Official references: [Updating](https://docs.openclaw.ai/install/updating), [update CLI](https://docs.openclaw.ai/cli/update), [backup CLI](https://docs.openclaw.ai/cli/backup), and [uninstall](https://docs.openclaw.ai/install/uninstall).

## Backup and verify

A full archive can contain configuration, credentials, sessions, and workspace files. Store it in a private location and do not commit it. OpenClaw supports online snapshots, but stopping other writers when practical makes a recovery checkpoint easier to reason about.

```bash
BACKUP_DIR="$HOME/Backups/fork-my-stack"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
openclaw config validate
openclaw backup create --verify --output "$BACKUP_DIR"
```

Record the archive path printed by the command, then verify that exact file:

```bash
ARCHIVE="$HOME/Backups/fork-my-stack/replace-with-exact-archive-name.tar.gz"
openclaw backup verify "$ARCHIVE"
```

Do not treat `backup create --only-config` as a full recovery point. It excludes state, workspaces, credentials, and `$include` dependencies. A setup backup under `~/.openclaw/backups/` protects files replaced by `setup.sh --force`; it is not a substitute for a verified OpenClaw archive.

## Isolated restore drill

Restore to a fresh directory before every upgrade and before trusting a backup for recovery. The target must be empty and outside the live state and workspace directories.

```bash
RESTORE_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/fork-my-stack-restore.XXXXXX")"
chmod 700 "$RESTORE_ROOT"
openclaw backup restore "$ARCHIVE" --target "$RESTORE_ROOT"
```

Restore verifies the archive before extraction and never restores in place. It preserves the archive manifest and `payload/` layout. Inspect the restore report and `manifest.json` to identify the restored state asset and config path. Do not point OpenClaw at the archive root unless the restore report identifies it as the state asset.

Run health checks against the restored paths without starting channels or a gateway. Set `OPENCLAW_STATE_DIR` to the restored state asset and `OPENCLAW_CONFIG_PATH` to its active config, then run:

```bash
OPENCLAW_STATE_DIR="$RESTORED_STATE_DIR" \
OPENCLAW_CONFIG_PATH="$RESTORED_CONFIG" \
OPENCLAW_LOAD_SHELL_ENV=0 \
openclaw config validate

OPENCLAW_STATE_DIR="$RESTORED_STATE_DIR" \
OPENCLAW_CONFIG_PATH="$RESTORED_CONFIG" \
OPENCLAW_LOAD_SHELL_ENV=0 \
openclaw doctor --non-interactive
```

Set `RESTORED_STATE_DIR` and `RESTORED_CONFIG` to absolute paths from the restore report. Restored secret references must remain available for validation. Keep the restored files private and remove only this temporary drill directory after confirming it is no longer needed.

## Upgrade OpenClaw

1. Record the current version and update state:

   ```bash
   openclaw --version
   openclaw update status
   openclaw config validate
   openclaw doctor
   ```

2. Complete a [verified backup](#backup-and-verify) and [isolated restore drill](#isolated-restore-drill).
3. Preview the explicit target. A dry run does not install, restart, or change configuration:

   ```bash
   openclaw update --tag 2026.11.11 --dry-run
   ```

4. Review the output, then run the update interactively:

   ```bash
   openclaw update --tag 2026.11.11
   ```

   OpenClaw prepares the release beside the serving installation and runs release checks. Current managed installations use a trial start and automatic rollback for a candidate that cannot start. This does not replace a full-state backup, especially when schema compatibility changes.

5. Verify the selected release and gateway:

   ```bash
   openclaw --version
   openclaw update status
   openclaw config validate
   openclaw doctor
   openclaw gateway status --require-rpc
   openclaw health
   ```

6. Exercise one non-sensitive model or channel turn that you already use. Record the versions and result before updating the compatibility matrix.

If OpenClaw is owned by the macOS app or a container image, use that owner's update mechanism instead of `openclaw update`. See the official updating guide.

## Update Fork My Stack files

Repository updates and OpenClaw package updates are separate. From your own fork checkout:

```bash
git fetch origin
git switch main
git pull --ff-only origin main
./setup.sh --dry-run
./setup.sh
openclaw config validate
openclaw doctor
```

The default setup preserves differing files. Do not add `--force` until you have reviewed the dry-run plan and created a backup. After a forced replacement, compare the setup backup with the new files and reapply local customizations deliberately.

## Rollback

Stop making writes and capture the failure details. If the update trial failed, check `openclaw update status` first because the managed launcher may already have restored the previous release.

For an explicit package downgrade, use only the exact version that worked before the update:

```bash
PREVIOUS_OPENCLAW_VERSION="replace-with-the-previous-exact-version"
openclaw update --tag "$PREVIOUS_OPENCLAW_VERSION" --dry-run
openclaw update --tag "$PREVIOUS_OPENCLAW_VERSION"
```

Reinstalling a package alone does not undo schema or state migration. If the previous release cannot read the migrated state, stop the gateway and use the verified pre-upgrade archive:

1. Run an [isolated restore](#isolated-restore-drill) and verify the recovered config and state with the previous OpenClaw version.
2. Stop the gateway with `openclaw gateway stop`, or stop its foreground process. Preserve the failed state by moving it to a separate recovery directory rather than deleting it.
3. Move the verified restored state asset into the original state location, or deliberately point the service's `OPENCLAW_STATE_DIR` and `OPENCLAW_CONFIG_PATH` at the restored assets. Keep service account, profile, and ownership unchanged.
4. Run `openclaw config validate`, `openclaw doctor`, and `openclaw gateway restart` for a managed service. For a foreground installation, use `openclaw gateway run`.
5. Check `openclaw gateway status --require-rpc` and `openclaw health` before resuming normal workloads.

If restore validation fails, stay on the stopped or isolated installation and retain both the failed state and the original archive. Do not repeatedly overwrite state with different backups.

## Uninstall

Uninstall is destructive when state or workspace scopes are selected. First create and verify a full archive, then restore it to an isolated directory. Keep the archive outside the state directory you intend to remove.

1. Inspect the active paths and preview every scope:

   ```bash
   openclaw config file
   openclaw uninstall --dry-run --all
   ```

2. Run `openclaw doctor`, review its recommendations, and follow the official uninstall precondition with `openclaw doctor --fix` when you are ready to apply those repairs to this installation.
3. Run the interactive uninstaller:

   ```bash
   openclaw uninstall
   ```

   Select only the intended scopes. State removal does not imply workspace removal unless workspace is also selected. For complete local removal after reviewing the dry run, use `openclaw uninstall --all` and confirm the interactive prompt.

4. Open a new shell and confirm `command -v openclaw` no longer resolves to the removed installation. If it still resolves, inspect the target rather than deleting a shared prefix.
5. Remove the separate Fork My Stack checkout only if you no longer need it. Ollama and its models are separate software and are not removed by OpenClaw uninstall.

Do not use `--yes`, `--non-interactive`, manual `rm -rf`, or service teardown commands until you have verified the profile, state, workspace, backup, and service owner.
