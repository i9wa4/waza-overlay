{ pkgs, packages }:
let
  app =
    name: runtimeInputs: text:
    pkgs.writeShellApplication {
      inherit name runtimeInputs text;
      meta = {
        mainProgram = name;
        description = "Run the overlay ${name} task";
      };
    };
in
{
  update =
    app "update"
      (with pkgs; [
        coreutils
        curl
        gawk
        gh
        gnupg
        jq
        nix
      ])
      ''
        exec ${pkgs.bash}/bin/bash ${./scripts/update-release.sh} "$@"
      '';

  scan =
    app "scan"
      [
        packages.safe-chain
        pkgs.nodejs_24
        pkgs.coreutils
      ]
      ''
        work="$(mktemp -d)"
        trap 'rm -rf "$work"' EXIT
        for dir in npm/*/; do
          cp "$dir/package.json" "$dir/package-lock.json" "$work/"
          for target in linux-x64 linux-arm64 darwin-arm64; do
            echo "$dir $target"
            (cd "$work" && safe-chain npm ci --ignore-scripts --no-audit --no-fund \
              --os="''${target%-*}" --cpu="''${target#*-}" --include=optional \
              --cache="$(mktemp -d "$work/cache.XXXXXX")")
          done
        done
      '';

  smoke = app "smoke" [ pkgs.jq ] ''
    for source in sources/*.json; do
      name="''${source#sources/}"
      output="$(nix run ".#''${name%.json}" -- --version)"
      echo "$output"
      [[ $output == *"$(jq -r .version "$source")"* ]]
    done
    ${packages.cf}/bin/cf --version
    ${packages.vde-layout}/bin/vde-layout --help
    ${packages.vde-monitor}/bin/vde-monitor claude hooks print | jq -e '.hooks | has("PreToolUse")'
    test -x ${packages.cf}/bin/cloudflare
    test -x ${packages.vde-monitor}/bin/vde-monitor-hook
  '';
}
