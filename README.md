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

Auto-merge requires the `ci` check on main. For Dependabot, only npm
patch updates in the `auto-patch` group qualify after CI passes on a single
verified Dependabot commit. Review security, minor, major, GitHub Actions
and Nix updates manually. The separate release updater still requires
manual review for Terraform and Safe Chain.

## 3. Development

See [Contributing](CONTRIBUTING.md) for checks and package updates.

## 4. License

See [LICENSE](LICENSE). Upstream software retains its own license.
