# Contributing

## 1. Repository settings

[reco.yaml](reco.yaml) declares the GitHub repository settings. Merging a change
to this file does not apply it.

After merging a settings change, run the following from the updated main
branch with an authenticated GitHub account:

```sh
nix run .#reco -- plan
nix run .#reco -- apply
nix run .#reco -- plan --detailed-exitcode
```

Review the plan before applying. The final check must return 0.

Use `plan --detailed-exitcode` to check for drift at any time:

- 0: settings match.
- 1: error.
- 2: settings differ.

If you change a setting on GitHub, update `reco.yaml` to match it.

CI does not check for drift. A required check would block intentional settings
changes, and the default GitHub Actions token lacks Administration access.
