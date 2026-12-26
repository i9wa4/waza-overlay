#!/usr/bin/env bash
# Update the pin for one upstream release, never accepting a changed hash for
# an already-pinned version.
set -euo pipefail

package="${1:?usage: update-release.sh PACKAGE}"
case "$package" in
waza) repo=microsoft/waza ;;
databricks-cli) repo=databricks/cli ;;
reco) repo=tmknom/reco ;;
safe-chain) repo=AikidoSec/safe-chain ;;
terraform) repo=hashicorp/terraform ;;
*)
  echo "Unknown package: $package" >&2; exit 1
  ;;
esac

target="sources/$package.json"
tag="$(
  gh release list --repo "$repo" --limit 100 --json tagName,isPrerelease \
    --jq '.[] | select(.isPrerelease | not) | .tagName | select(test("^v?[0-9]+\\.[0-9]+\\.[0-9]+$"))' |
    sort -V | tail -n 1
)"
[[ -n $tag ]] || {
  echo "No stable release in $repo" >&2
  exit 1
}
version="${tag#v}"
current="$(jq -r .version "$target")"
if [[ "$(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -n 1)" != "$version" ]]; then
  echo "Ignoring older release $tag"
  if [[ -n ${GITHUB_OUTPUT:-} ]]; then
    echo "changed=false" >>"$GITHUB_OUTPUT"
  fi
  exit 0
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

die() {
  echo "update-$package: $*" >&2
  exit 1
}

if [[ $package == terraform ]]; then
  base="https://releases.hashicorp.com/terraform/$version"
  sums="terraform_${version}_SHA256SUMS"
  curl --fail --silent --show-error --location "$base/$sums" -o "$tmp_dir/checksums"
  curl --fail --silent --show-error --location "$base/$sums.sig" -o "$tmp_dir/checksums.sig"
  curl --fail --silent --show-error --location https://www.hashicorp.com/.well-known/pgp-key.txt -o "$tmp_dir/key.asc"
  export GNUPGHOME="$tmp_dir/gnupg"
  mkdir -m 700 "$GNUPGHOME"
  gpg --batch --import "$tmp_dir/key.asc"
  status="$(gpg --batch --status-fd 1 --verify "$tmp_dir/checksums.sig" "$tmp_dir/checksums")"
  # Pin the published primary fingerprint; refuse unknown signing keys.
  awk '$2 == "VALIDSIG" && $NF == "C874011F0AB405110D02105534365D9472D7468F" { found=1 } END { exit !found }' <<<"$status" ||
    die "unexpected HashiCorp signing key"
else
  base="https://github.com/$repo/releases/download/$tag"
  gh release view "$tag" --repo "$repo" --json assets >"$tmp_dir/release.json"
  if [[ $package != safe-chain ]]; then
    case "$package" in
    waza) sums=checksums.txt ;;
    databricks-cli) sums="databricks_cli_${version}_SHA256SUMS" ;;
    reco) sums=SHA256SUMS ;;
    esac
    gh release download "$tag" --repo "$repo" -p "$sums" -O "$tmp_dir/checksums"
  fi
fi

assets_json='{}'
for system in aarch64-darwin aarch64-linux x86_64-linux; do
  case "$system" in
  aarch64-darwin)
    os=darwin
    arch=arm64
    ;;
  aarch64-linux)
    os=linux
    arch=arm64
    ;;
  x86_64-linux)
    os=linux
    arch=amd64
    ;;
  esac
  case "$package" in
  waza) asset="waza-$os-$arch" ;;
  databricks-cli) asset="databricks_cli_${version}_${os}_${arch}.zip" ;;
  reco) asset="reco_${version}_${os}_${arch}" ;;
  safe-chain)
    case "$system" in
    aarch64-darwin) asset=safe-chain-macos-arm64 ;;
    aarch64-linux) asset=safe-chain-linuxstatic-arm64 ;;
    x86_64-linux) asset=safe-chain-linuxstatic-x64 ;;
    esac
    ;;
  terraform) asset="terraform_${version}_${os}_${arch}.zip" ;;
  esac

  if [[ $package != terraform ]]; then
    digest="$(jq -r --arg a "$asset" '.assets[] | select(.name == $a) | .digest // ""' "$tmp_dir/release.json")"
    [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || die "missing GitHub digest for $asset"
    hex="${digest#sha256:}"
  fi
  if [[ $package != safe-chain ]]; then
    checksum="$(awk -v asset="$asset" '$2 == asset { print $1 }' "$tmp_dir/checksums")"
    [[ $checksum =~ ^[0-9a-f]{64}$ ]] || die "missing checksum for $asset"
    [[ $package == terraform || $hex == "$checksum" ]] || die "GitHub digest mismatch for $asset"
    hex="$checksum"
  fi
  sri="$(nix hash convert --hash-algo sha256 --from base16 --to sri "$hex")"
  fetched="$(nix store prefetch-file --json --hash-type sha256 "$base/$asset" | jq -r .hash)"
  [[ $fetched == "$sri" ]] || die "downloaded hash mismatch for $asset"

  assets_json="$(jq -c --arg s "$system" --arg a "$asset" --arg h "$sri" '. + {($s): {asset: $a, hash: $h}}' <<<"$assets_json")"
done

generated="$tmp_dir/source.json"
jq -n --arg v "$version" --argjson a "$assets_json" '{version: $v, assets: $a}' >"$generated"

changed=false
if ! cmp -s "$generated" "$target"; then
  [[ $current != "$version" ]] || die "hashes changed for pinned version $version; investigate manually"
  install -m 0644 "$generated" "$target"
  changed=true
fi
if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  {
    echo "changed=$changed"
    echo "version=$version"
  } >>"$GITHUB_OUTPUT"
fi
