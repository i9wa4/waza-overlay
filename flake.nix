{
  description = "Microsoft Waza as a Nix flake: package, app and overlay";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      # Platforms for which upstream publishes a Waza binary and that current
      # nixpkgs still supports (nixpkgs ends x86_64-darwin support).
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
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
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
