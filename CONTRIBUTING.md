# Contributing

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
