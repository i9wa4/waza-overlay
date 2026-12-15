#!/usr/bin/env bash
# Exit 0 only if the default branch requires every CI check named below, either
# through a ruleset or through classic branch protection. Any other outcome,
# including a failed read, exits 1 (fail closed), so callers never request
# auto-merge without a CI gate.
#
# Usage: main-requires-checks.sh [CHECK_CONTEXT ...]
#   With no arguments it requires the two jobs of ci.yaml.
# Environment: GITHUB_REPOSITORY (owner/name, set by Actions), optional
#   WAZA_PROTECTED_BRANCH (default main). Reads need no special permission on a
#   public repository; if a read fails, the answer is "not required".
set -euo pipefail

repo="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}"
branch="${WAZA_PROTECTED_BRANCH:-main}"

required=("$@")
if [[ ${#required[@]} -eq 0 ]]; then
  required=("build (ubuntu-latest)" "build (macos-latest)")
fi

contexts=""

# Rulesets that apply to the branch.
if rules="$(gh api "repos/$repo/rules/branches/$branch" 2>/dev/null)"; then
  contexts+="$(jq -r '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context' <<<"$rules")"$'\n'
fi

# Classic branch protection (visible to the token only when it may read it).
if classic="$(gh api "repos/$repo/branches/$branch" --jq '.protection.required_status_checks.contexts // [] | .[]' 2>/dev/null)"; then
  contexts+="$classic"$'\n'
fi

for check in "${required[@]}"; do
  if ! grep -Fxq -- "$check" <<<"$contexts"; then
    echo "main-requires-checks: '$check' is not a required check on $branch (or it could not be read)" >&2
    exit 1
  fi
done
echo "main-requires-checks: $branch requires: ${required[*]}"
