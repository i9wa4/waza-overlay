#!/usr/bin/env bash
# Update source.json to the newest stable Waza release, with verified hashes.
#
# For every platform the script
#   1. reads the SHA-256 from the release's checksums.txt,
#   2. compares it with the digest GitHub reports for the release asset,
#   3. downloads the binary with nix store prefetch-file and compares the
#      hash Nix computes with the checksums.txt value,
# and writes source.json only when all three agree for all platforms.
#
# Environment (all optional):
#   WAZA_REPO           upstream repository (default microsoft/waza)
#   WAZA_SOURCE_FILE    file to rewrite (default source.json)
#   WAZA_TAG            release tag to use instead of the newest stable one
#   WAZA_ALLOW_OLDER    set to 1 to allow a tag older than the current version
#   WAZA_SKIP_PREFETCH  set to 1 to skip step 3 (tests only; the update
#                       workflow never sets it)
# When GITHUB_OUTPUT is set, "changed" and "version" are appended to it.
set -euo pipefail

repo="${WAZA_REPO:-microsoft/waza}"
target="${WAZA_SOURCE_FILE:-source.json}"

# Nix system -> upstream asset name. A case statement instead of an
# associative array, because shfmt reads the hyphens in array subscripts as
# subtraction and rewrites them.
asset_for() {
  case "$1" in
  aarch64-darwin) echo waza-darwin-arm64 ;;
  aarch64-linux) echo waza-linux-arm64 ;;
  x86_64-linux) echo waza-linux-amd64 ;;
  *) return 1 ;;
  esac
}
systems=(aarch64-darwin aarch64-linux x86_64-linux)

die() {
  echo "update-waza: $*" >&2
  exit 1
}

tag="${WAZA_TAG:-}"
if [[ -z $tag ]]; then
  # The repository also publishes tags for another artifact, so match only
  # plain vMAJOR.MINOR.PATCH tags and skip prereleases.
  tag="$(
    gh release list --repo "$repo" --limit 100 --json tagName,isPrerelease \
      --jq 'map(select(.isPrerelease | not) | select(.tagName | test("^v[0-9]+\\.[0-9]+\\.[0-9]+$"))) | .[0].tagName // ""'
  )"
fi
[[ -n $tag ]] || die "no stable release tag found in $repo"
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "unexpected tag format: $tag"
version="${tag#v}"

current=""
if [[ -f $target ]]; then
  current="$(jq -r '.version // ""' "$target")"
fi
if [[ -n $current && ${WAZA_ALLOW_OLDER:-0} != 1 ]]; then
  newest="$(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -n 1)"
  if [[ $newest != "$version" ]]; then
    echo "update-waza: $version is older than the current $current; nothing to do"
    if [[ -n ${GITHUB_OUTPUT:-} ]]; then
      echo "changed=false" >>"$GITHUB_OUTPUT"
    fi
    exit 0
  fi
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

gh release download "$tag" --repo "$repo" -p checksums.txt -D "$tmp_dir" --clobber >/dev/null
checksums="$tmp_dir/checksums.txt"
gh release view "$tag" --repo "$repo" --json assets >"$tmp_dir/release.json"

assets_json='{}'
for system in "${systems[@]}"; do
  asset="$(asset_for "$system")"

  hex="$(awk -v asset="$asset" '$2 == asset { print $1 }' "$checksums")"
  [[ $hex =~ ^[0-9a-f]{64}$ ]] || die "no valid checksum for $asset in $repo $tag"

  api_digest="$(jq -r --arg a "$asset" '.assets[] | select(.name == $a) | .digest // ""' "$tmp_dir/release.json")"
  [[ $api_digest == "sha256:$hex" ]] || die "GitHub digest for $asset ($api_digest) differs from checksums.txt (sha256:$hex)"

  sri="$(nix hash convert --hash-algo sha256 --from base16 --to sri "$hex")"

  if [[ ${WAZA_SKIP_PREFETCH:-0} != 1 ]]; then
    url="https://github.com/$repo/releases/download/$tag/$asset"
    fetched="$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -r '.hash')"
    [[ $fetched == "$sri" ]] || die "downloaded $asset hashes to $fetched, not $sri"
  fi

  assets_json="$(jq -c --arg s "$system" --arg a "$asset" --arg h "$sri" '. + {($s): {asset: $a, hash: $h}}' <<<"$assets_json")"
  echo "verified $system $asset $sri"
done

generated="$tmp_dir/source.json"
jq -n --arg v "$version" --argjson a "$assets_json" '{version: $v, assets: $a}' >"$generated"

changed=true
if [[ -f $target ]] && cmp -s "$generated" "$target"; then
  changed=false
  echo "source.json already at $tag"
else
  install -m 0644 "$generated" "$target"
  echo "updated $target to $tag"
fi
if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  {
    echo "changed=$changed"
    echo "version=$version"
  } >>"$GITHUB_OUTPUT"
fi
