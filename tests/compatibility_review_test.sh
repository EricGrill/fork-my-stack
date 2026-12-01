#!/usr/bin/env bash

set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
test_root=$(mktemp -d "${TMPDIR:-/tmp}/fork-my-stack-review-test.XXXXXX")
trap 'rm -rf "$test_root"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'FAKE_GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"$GH_LOG"
if [[ "$1 $2" == "issue list" ]]; then
  printf '%s\n' "${GH_LIST_RESULT:-}"
  exit 0
fi
if [[ "$1 $2" == "issue create" ]]; then
  while (( $# > 0 )); do
    if [[ "$1" == "--body-file" ]]; then
      shift
      [[ -f "$1" ]] || exit 1
      exit 0
    fi
    shift
  done
  exit 1
fi
exit 1
FAKE_GH
chmod +x "$test_root/bin/gh"

export PATH="$test_root/bin:$PATH"
export GH_TOKEN="test-only-token"
export GITHUB_REPOSITORY="example/fork-my-stack"

export GH_LOG="$test_root/existing.log"
export GH_LIST_RESULT="42"
"$repo_root/scripts/create-compatibility-review.sh"
[[ "$(<"$GH_LOG")" == *"issue list"* ]] || fail 'existing review search did not run'
[[ "$(<"$GH_LOG")" != *"issue create"* ]] || fail 'duplicate review issue was created'
printf 'ok 1 - existing open review prevents a duplicate\n'

export GH_LOG="$test_root/new.log"
export GH_LIST_RESULT=""
"$repo_root/scripts/create-compatibility-review.sh"
[[ "$(<"$GH_LOG")" == *"issue create"* ]] || fail 'new review issue was not created'
[[ "$(<"$GH_LOG")" == *"Quarterly compatibility review:"*" Q"* ]] || fail 'review title lacks year and quarter'
[[ "$(<"$GH_LOG")" == *"--body-file "*"compatibility-review-template.md"* ]] || fail 'review template was not supplied'
printf 'ok 2 - missing review creates an issue from the maintained template\n'
