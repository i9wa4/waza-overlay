{
  description = "Personal Nix packages and overlay";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      git-hooks,
    }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              config.allowUnfreePredicate =
                pkg:
                builtins.elem (nixpkgs.lib.getName pkg) [
                  "databricks-cli"
                  "terraform"
                ];
            }
          )
        );
      preCommitFor =
        pkgs:
        git-hooks.lib.${pkgs.stdenv.hostPlatform.system}.run {
          src = ./.;
          hooks = {
            # Format and lint the common repository files.
            shfmt = {
              enable = true;
              entry = "${pkgs.shfmt}/bin/shfmt -i 2 -w";
            };
            shellcheck = {
              enable = true;
              formatter = false;
            };
            yamlfmt.enable = true;
            check-yaml = {
              enable = true;
              formatter = false;
            };
            actionlint = {
              enable = true;
              formatter = false;
            };
            ghalint = {
              enable = true;
              entry = "${pkgs.ghalint}/bin/ghalint run";
              files = "^[.]github/workflows/.*[.](yml|yaml)$";
              formatter = false;
            };
            rumdl-format = {
              enable = true;
              entry = "${pkgs.rumdl}/bin/rumdl fmt";
              types = [ "markdown" ];
            };
            rumdl-check = {
              enable = true;
              entry = "${pkgs.rumdl}/bin/rumdl check";
              types = [ "markdown" ];
              formatter = false;
            };
            nixfmt.enable = true;
            statix = {
              enable = true;
              formatter = false;
            };
            deadnix = {
              enable = true;
              formatter = false;
            };
          };
        };
    in
    {
      packages = forAllSystems (
        pkgs:
        let
          packages = import ./packages.nix pkgs;
        in
        packages // { default = packages.waza; }
      );

      apps = forAllSystems (
        pkgs:
        let
          packages = self.packages.${pkgs.stdenv.hostPlatform.system};
        in
        builtins.mapAttrs (_: pkg: {
          type = "app";
          program = "${pkg}/bin/${pkg.meta.mainProgram}";
          meta.description = pkg.meta.description;
        }) (packages // import ./apps.nix { inherit pkgs packages; })
      );

      overlays.default = final: _prev: import ./packages.nix final;

      checks = forAllSystems (
        pkgs:
        builtins.removeAttrs self.packages.${pkgs.stdenv.hostPlatform.system} [ "default" ]
        // {
          pre-commit = preCommitFor pkgs;
        }
      );

      devShells = forAllSystems (
        pkgs:
        let
          inherit (self.checks.${pkgs.stdenv.hostPlatform.system}.pre-commit) shellHook enabledPackages;
        in
        {
          default = pkgs.mkShell {
            inherit shellHook;
            packages = enabledPackages;
          };
        }
      );

      formatter = forAllSystems (
        pkgs: self.checks.${pkgs.stdenv.hostPlatform.system}.pre-commit.formatter
      );
    };
}
