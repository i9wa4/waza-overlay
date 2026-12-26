# waza-overlay

[Microsoft Waza](https://github.com/microsoft/waza) as a Nix flake: a package,
an app and an overlay, built from the upstream release binaries.

## 1. Use

```sh
# Run it once
nix run github:i9wa4/waza-overlay -- --version

# Use it as a flake input
inputs.waza-overlay.url = "github:i9wa4/waza-overlay";
# packages.${system}.waza, apps.${system}.waza, overlays.default
```

Supported systems are `aarch64-darwin`, `aarch64-linux` and `x86_64-linux`: the
platforms for which upstream publishes a binary and that current nixpkgs still
supports. Upstream also publishes an Intel macOS binary, but nixpkgs ends
`x86_64-darwin` support, so it is not packaged.

## 2. How the version is kept current

- `source.json` holds the Waza version and one SHA-256 (SRI) per platform.
  `package.nix` reads it, so a release changes only that file.
- `.github/workflows/update.yaml` runs weekly (Monday 09:17 JST, 00:17 UTC) and
  on demand. `scripts/update-waza.sh` finds the newest stable
  `vMAJOR.MINOR.PATCH` release and compares the hash of every platform in three
  ways: the release's `checksums.txt`, the digest GitHub reports for the asset,
  and the hash of the downloaded binary. It writes `source.json` only when all
  three agree.
- When the version changed, the workflow opens a pull request with the default
  `GITHUB_TOKEN`. Events created with that token start no other workflow, except
  `workflow_dispatch`, so the update workflow then starts `ci.yaml` on the pull
  request branch with `gh workflow run`. The CI checks report on the pull
  request head commit.
- The workflow asks for auto-merge (`gh pr merge --auto --squash`) only when
  main requires the CI checks `build (ubuntu-latest)` and `build (macos-latest)`
  (`scripts/main-requires-checks.sh` reads the rulesets and branch protection
  and fails closed). Otherwise it prints a notice and the pull request waits for
  a person. Auto-merge also needs the repository setting that allows it. With
  both in place, the pull request merges only after those checks pass.
- Repository settings are not managed here. Allowing Actions to create pull
  requests, allowing auto-merge and requiring the two checks on main are steps
  for a person.

`ci.yaml` runs `nix flake check`, `nix build .#waza` and a smoke test
(`waza --version` must contain the version in `source.json`) on Linux and macOS.

Dependency updates (`.github/dependabot.yml`):

- GitHub Actions pins: monthly Dependabot PRs.
- `flake.lock` inputs: monthly Dependabot PRs.
- New Waza releases are not Dependabot's job: they come from the weekly update
  workflow through `source.json`.

## 3. Development checks

The Waza-specific release data and build live in `source.json`, `package.nix`,
and `scripts/update-waza.sh`. The shared checks live in `flake.nix` and run
through the same pre-commit configuration locally and in CI:

- Shell: shfmt (two-space indentation) and ShellCheck.
- YAML and GitHub Actions: yamlfmt, YAML syntax, actionlint and ghalint.
- Markdown: rumdl formatting and linting.
- Nix: nixfmt, statix and deadnix.

Run `nix develop` to install the Git hooks, `nix fmt` to apply formatters, and
`nix flake check` to run the hooks and build the package. The existing CI runs
`nix flake check` before its Linux/macOS build and version smoke test.

## 4. License

See [LICENSE](LICENSE). Waza itself is MIT licensed; this repository packages
its release binaries and does not modify them.
