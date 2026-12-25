{
  description = "Microsoft Waza as a Nix flake: package, app and overlay";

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
      # Platforms for which upstream publishes a Waza binary and that current
      # nixpkgs still supports (nixpkgs ends x86_64-darwin support).
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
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
      packages = forAllSystems (pkgs: rec {
        waza = pkgs.callPackage ./package.nix { };
        default = waza;
      });

      apps = forAllSystems (pkgs: rec {
        waza = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.waza}/bin/waza";
          meta.description = "Run the Waza CLI";
        };
        default = waza;
      });

      overlays.default = final: _prev: {
        waza = final.callPackage ./package.nix { };
      };

      checks = forAllSystems (pkgs: {
        build = self.packages.${pkgs.stdenv.hostPlatform.system}.waza;
        pre-commit = preCommitFor pkgs;
      });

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
