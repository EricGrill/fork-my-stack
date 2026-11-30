#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
cd "$repo_root"

shell_files=()
while IFS= read -r file; do
  shell_files+=("$file")
done < <(git ls-files --cached --others --exclude-standard '*.sh')

if (( ${#shell_files[@]} == 0 )); then
  printf 'error: no shell scripts found\n' >&2
  exit 1
fi

bash -n "${shell_files[@]}"
printf 'bash -n passed for %d scripts.\n' "${#shell_files[@]}"

shellcheck "${shell_files[@]}"
printf 'ShellCheck passed for %d scripts.\n' "${#shell_files[@]}"

python3 - "$repo_root" <<'PY'
import json
import sys
from pathlib import Path

repo_root = Path(sys.argv[1])
cron_files = sorted(path for path in (repo_root / "crons").iterdir() if path.is_file())
if not cron_files:
    raise SystemExit("error: no cron files found")
for path in cron_files:
    with path.open(encoding="utf-8") as cron_file:
        json.load(cron_file)
    print(f"Valid JSON: {path.relative_to(repo_root)}")
PY

python3 scripts/check-markdown.py
./scripts/check-openclaw-config.sh
./scripts/check-env-example.sh
