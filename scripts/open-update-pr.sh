#!/usr/bin/env bash
set -euo pipefail

branch="update-${PACKAGE}-v${VERSION}"
open="$(gh pr list --repo "$GITHUB_REPOSITORY" --head "$branch" \
  --state open --json number --jq 'length')"
if [ "$open" != "0" ]; then
  echo "A pull request for $branch is already open; nothing to do."
  echo "opened=false" >>"$GITHUB_OUTPUT"
  exit 0
fi

body="$RUNNER_TEMP/release-notes.md"
gh api --paginate "repos/$UPSTREAM/releases?per_page=100" |
  jq -sr --arg package "$PACKAGE" --arg url "$RELEASE_URL" \
    --arg previous "$PREVIOUS" --arg version "$VERSION" \
    -f scripts/release-notes.jq >"$body"

git switch -c "$branch"
git add "sources/$PACKAGE.json"
git -c user.name="github-actions[bot]" \
  -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
  commit -m "chore(deps): update ${PACKAGE} to v${VERSION}"
gh auth setup-git
git push origin "HEAD:refs/heads/${branch}"
gh pr create --repo "$GITHUB_REPOSITORY" --base main --head "$branch" \
  --title "chore(deps): update ${PACKAGE} from v${PREVIOUS} to v${VERSION}" \
  --body-file "$body"
echo "opened=true" >>"$GITHUB_OUTPUT"
echo "branch=$branch" >>"$GITHUB_OUTPUT"
