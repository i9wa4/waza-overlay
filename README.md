# nix-overlay

Personal Nix packages, apps and overlay for Apple Silicon macOS, AArch64 Linux
and x86-64 Linux.

| Package        | Executable(s)                 | Source                                                                  |
| -------------- | ----------------------------- | ----------------------------------------------------------------------- |
| waza           | waza                          | [Waza releases](https://github.com/microsoft/waza/releases)             |
| databricks-cli | databricks                    | [Databricks CLI releases](https://github.com/databricks/cli/releases)   |
| reco           | reco                          | [reco releases](https://github.com/tmknom/reco/releases)                |
| terraform      | terraform                     | [HashiCorp releases](https://releases.hashicorp.com/terraform/)         |
| safe-chain     | safe-chain                    | [Safe Chain releases](https://github.com/AikidoSec/safe-chain/releases) |
| cf             | cf, cloudflare                | [npm](https://www.npmjs.com/package/cf)                                 |
| vde-layout     | vde-layout                    | [npm](https://www.npmjs.com/package/vde-layout)                         |
| vde-monitor    | vde-monitor, vde-monitor-hook | [npm](https://www.npmjs.com/package/vde-monitor)                        |

## 1. Use

```sh
nix run github:i9wa4/nix-overlay#databricks-cli -- --version
```

Use `overlays.default` to add the packages to nixpkgs. Waza is the default
package and app. Allow the non-free licenses for Databricks CLI and Terraform
in your nixpkgs configuration.

## 2. Updates

- Release binaries: `sources/*.json` records versions and SHA-256 hashes for
  each system. Nix packages official binaries without building from source.
  The updater checks stable releases and verifies downloads against GitHub
  asset digests or HashiCorp's signed checksums. It rejects hash changes at
  the same version.
- npm packages: `npm/*/package-lock.json` pins direct and transitive
  dependencies. Nix fetches integrity-pinned tarballs using `importNpmLock`.
- Dependabot updates npm packages, GitHub Actions and flake inputs. npm version
  updates have a three-day cooldown; security updates are exempt.

Before building npm packages, CI runs `safe-chain npm ci --ignore-scripts`
against the same lockfiles Nix consumes. It selects Linux x64, Linux arm64
and macOS arm64 dependencies on Linux. This checks downloads for known
malware. It does not test macOS binaries or guarantee future safety.

The release updater and npm Dependabot checks run daily at 09:17 JST.
The updater opens one PR per package and runs CI. Each PR
includes collapsible upstream notes for up to four stable releases and links
to older releases in the update range.

Auto-merge is requested only if main requires `build (ubuntu-latest)` and the
requirement can be verified. Terraform and Safe Chain release updates require
manual review.

## 3. Development

Run `nix develop` to install pre-commit hooks. Stage new files before running
Nix checks. Review and stage formatter changes.

- `nix fmt` formats Nix, shell and Markdown files.
- `nix flake check` runs the checks and builds all packages.
- After changing workflow dependencies, run `nix run .#gh-actions-lock`
  and commit the updated lockfile.

CI tests CLI entry points
on Linux. The updater verifies release hashes for all supported systems;
macOS runtime checks are local.

From the repository root, run `nix run .#update -- reco` to refresh one pin,
`nix run .#scan` to check npm downloads and `nix run .#smoke` to test CLIs.
CI repeats the scan hourly on the default branch.

For manual npm updates, edit the exact version in `npm/<package>/package.json`
and regenerate the lockfile in that directory:

```sh
cutoff="$(date -u -d '3 days ago' +%FT%TZ)"
npm install --package-lock-only --ignore-scripts --before="$cutoff"
```

Use GNU date or supply an ISO 8601 timestamp. Review lockfile changes before
merging. The overlay does not install npm packages during home activation.

See [CONTRIBUTING.md](CONTRIBUTING.md) for repository settings.

## 4. License

See [LICENSE](LICENSE). Upstream software retains its own license.
