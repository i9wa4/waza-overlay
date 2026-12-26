{
  description = "Personal Nix packages and overlay";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    markdown-formatter = {
      url = "github:i9wa4/markdown-formatter";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        git-hooks.follows = "git-hooks";
        treefmt-nix.follows = "treefmt-nix";
      };
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      imports = [
        inputs.git-hooks.flakeModule
        inputs.treefmt-nix.flakeModule
      ];

      perSystem =
        {
          config,
          pkgs,
          system,
          ...
        }:
        let
          tools = import ./packages.nix pkgs;
          apps = import ./apps.nix {
            inherit pkgs;
            packages = tools;
          };
          ghWorkflowFiles = "^\\.github/workflows/.*\\.(yml|yaml)$";
          rumdlConfig = pkgs.writeText "rumdl.toml" ''
            disable = ["MD041"]

            [MD013]
            code-blocks = false
            headings = false
            reflow = true
          '';
        in
        {
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfreePredicate =
              pkg:
              builtins.elem (inputs.nixpkgs.lib.getName pkg) [
                "databricks-cli"
                "terraform"
              ];
          };

          packages = tools // {
            default = tools.waza;
            inherit (pkgs) gh-actions-lock;
          };

          apps = builtins.mapAttrs (_: pkg: {
            type = "app";
            program = "${pkg}/bin/${pkg.meta.mainProgram}";
            meta.description = pkg.meta.description;
          }) (tools // apps // { default = tools.waza; });

          checks = tools;

          # nix develop
          devShells.default = pkgs.mkShell {
            packages = config.pre-commit.settings.enabledPackages;
            shellHook = config.pre-commit.installationScript;
          };

          devShells.ci = pkgs.mkShellNoCC {
            packages = [
              pkgs.gitleaks
              pkgs.betterleaks
            ];
          };

          # nix fmt
          treefmt = {
            projectRootFile = "flake.nix";
            programs = {
              nixfmt.enable = true;
              shfmt = {
                enable = true;
                indent_size = 2;
              };
            };
            settings.formatter.rumdl = {
              command = "${pkgs.rumdl}/bin/rumdl";
              options = [
                "fmt"
                "--config"
                "${rumdlConfig}"
              ];
              includes = [ "*.md" ];
            };
          };

          # nix flake check
          pre-commit = {
            check.enable = true;
            settings.package = pkgs.pre-commit;
            settings.hooks = {
              # === General file checks ===
              end-of-file-fixer.enable = true;
              trim-trailing-whitespace = {
                enable = true;
                stages = [ "pre-commit" ];
              };
              check-added-large-files = {
                enable = true;
                stages = [ "pre-commit" ];
              };
              detect-private-keys.enable = true;
              check-merge-conflicts.enable = true;
              check-json.enable = true;
              check-yaml.enable = true;

              yamlfmt.enable = true;

              # === Secrets detection ===
              gitleaks = {
                enable = true;
                entry = "${pkgs.gitleaks}/bin/gitleaks protect --verbose --redact --staged";
                args = [ ];
                pass_filenames = false;
              };

              betterleaks = {
                enable = true;
                entry = "${pkgs.betterleaks}/bin/betterleaks git --pre-commit --redact --staged";
                pass_filenames = false;
              };

              # === GitHub Actions linters ===
              actionlint.enable = true;

              actions-lock = {
                enable = true;
                entry = "${pkgs.writeShellScript "actions-lock-verify-local" ''
                  export GH_ACTIONS_LOCK_REPO_ROOT="$PWD"
                  exec ${config.packages.gh-actions-lock}/bin/gh-actions-lock --verify-local
                ''}";
                files = "^\\.github/workflows/(.*\\.(yml|yaml)|actions\\.lock)$";
                pass_filenames = false;
              };

              ghalint = {
                enable = true;
                entry = "${pkgs.ghalint}/bin/ghalint run";
                files = ghWorkflowFiles;
              };

              pinact = {
                enable = true;
                entry = "${pkgs.pinact}/bin/pinact run --fix=false --no-api";
                files = ghWorkflowFiles;
              };

              zizmor = {
                enable = true;
                entry = "${pkgs.zizmor}/bin/zizmor";
                files = ghWorkflowFiles;
              };

              # === Nix linter ===
              statix = {
                enable = true;
                entry = "${pkgs.statix}/bin/statix check .";
                pass_filenames = false;
              };
              deadnix.enable = true;

              # === Markdown ===
              rumdl-check = {
                enable = true;
                entry = "${pkgs.rumdl}/bin/rumdl check --config ${rumdlConfig}";
                types = [ "markdown" ];
              };
              markdown-formatter = {
                enable = true;
                entry = "${inputs.markdown-formatter.packages.${system}.default}/bin/mdfmt --write";
                types = [ "markdown" ];
              };

              # === Shell ===
              shellcheck.enable = true;

              # === Unified formatter ===
              treefmt = {
                enable = true;
                entry = "${config.treefmt.build.wrapper}/bin/treefmt";
              };
            };
          };
        };

      flake.overlays.default = final: _prev: import ./packages.nix final;
    };
}
