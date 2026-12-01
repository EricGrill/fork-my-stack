#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)

: "${GH_TOKEN:?GH_TOKEN is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"

existing_issue=$(
  gh issue list \
    --repo "$GITHUB_REPOSITORY" \
    --state open \
    --search 'in:title "Quarterly compatibility review"' \
    --limit 1 \
    --json number \
    --jq '.[0].number // empty'
)

if [[ -n "$existing_issue" ]]; then
  printf 'Open compatibility review already exists: #%s\n' "$existing_issue"
  exit 0
fi

year=$(date -u +'%Y')
month=$(date -u +'%-m')
quarter=$(( (month - 1) / 3 + 1 ))
title="Quarterly compatibility review: $year Q$quarter"

gh issue create \
  --repo "$GITHUB_REPOSITORY" \
  --title "$title" \
  --body-file "$repo_root/.github/compatibility-review-template.md"

printf 'Created %s.\n' "$title"
