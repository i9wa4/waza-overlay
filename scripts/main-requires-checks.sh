#!/usr/bin/env bash
# Only enable auto-merge when rulesets or classic protection require Linux CI.
set -euo pipefail

repo="repos/${GITHUB_REPOSITORY:?}"
branch="${WAZA_PROTECTED_BRANCH:-main}"
rules="$(gh api "$repo/rules/branches/$branch" \
  --jq '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context' 2>/dev/null)" || rules=""
classic="$(gh api "$repo/branches/$branch" \
  --jq '.protection.required_status_checks.contexts // [] | .[]' 2>/dev/null)" || classic=""

for check in "${@:-build (ubuntu-latest)}"; do
  grep -Fxq -- "$check" <<<"$rules
$classic" || exit 1
done
