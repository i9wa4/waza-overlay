# waza-overlay

Personal Nix packages, apps and overlay for Apple Silicon macOS, AArch64 Linux
and x86-64 Linux.

| Package | Executable(s) | Source |
| --- | --- | --- |
| waza | waza | [Waza releases](https://github.com/microsoft/waza/releases) |
| databricks-cli | databricks | [Databricks CLI releases](https://github.com/databricks/cli/releases) |
| reco | reco | [reco releases](https://github.com/tmknom/reco/releases) |
| terraform | terraform | [HashiCorp releases](https://releases.hashicorp.com/terraform/) |
| cf | cf, cloudflare | [npm](https://www.npmjs.com/package/cf) |
| vde-layout | vde-layout | [npm](https://www.npmjs.com/package/vde-layout) |
| vde-monitor | vde-monitor, vde-monitor-hook | [npm](https://www.npmjs.com/package/vde-monitor) |

## 1. Use

```sh
nix run github:i9wa4/waza-overlay#databricks-cli -- --version
```

Use the flake's `overlays.default` to add these packages to your own nixpkgs.
The default package and app remain Waza. For Databricks CLI and Terraform,
allow the respective non-free licenses in the consuming nixpkgs configuration.

## 2. Updates

- `sources/*.json` pins official release binaries by version and SHA-256 for
  each system. `release-package.nix` packages them without building from
  source.
- `scripts/update-release.sh` checks stable releases and compares the
  published checksums with downloaded assets and GitHub asset digests (or
  HashiCorp's signed checksums). It refuses a hash change at the same version.
- The update workflow runs daily (09:17 JST) and opens a separate pull request
  for each changed package, with a link to release notes. It dispatches CI
  explicitly because updates use the default GitHub token.
- Auto-merge is requested only when main requires `build (ubuntu-latest)`.
  Terraform updates always wait for a person.
- `npm/*/package-lock.json` pins the npm package and its transitive dependencies.
  Nix fetches the integrity-pinned tarballs using `importNpmLock`. The initial
  pins use a 72-hour release-age cutoff. Dependabot checks npm packages daily
  (09:17 JST), with a three-day cooldown for version updates. Security updates
  are not subject to that cooldown. The initial vde-monitor pin was 0.9.2.
- Dependabot also manages GitHub Actions and flake input updates. Its pull
  requests are eligible for squash auto-merge after the required Linux CI check
  passes. If the check is not required on main, auto-merge is not enabled.

## 3. Development

Run `nix develop` to install the Git hooks, `nix fmt` to apply formatters and
`nix flake check` to run hooks and build all packages. CI checks the package
entry points on Linux only. The release updater still checks hashes for all
supported systems; macOS runtime checks are done on the local machine.

For manual npm updates, edit the exact dependency version in
`npm/<package>/package.json` and regenerate the lockfile in that directory:

```sh
cutoff="$(date -u -d '3 days ago' +%FT%TZ)"
npm install --package-lock-only --ignore-scripts --before="$cutoff"
```

Use GNU date (or provide the cutoff as an ISO 8601 timestamp). Review the
lockfile changes before merging. The overlay itself does not install npm
packages during home activation.

## 4. License

See [LICENSE](LICENSE). Upstream software retains its own license.
