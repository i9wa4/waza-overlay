# Waza CLI from the upstream release binaries.
# The version and the per-platform hashes live in source.json, which the
# update workflow rewrites; this file does not change on a release.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  source = builtins.fromJSON (builtins.readFile ./source.json);
  system = stdenvNoCC.hostPlatform.system;
  asset = source.assets.${system} or (throw "waza: unsupported system ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "waza";
  inherit (source) version;

  src = fetchurl {
    url = "https://github.com/microsoft/waza/releases/download/v${source.version}/${asset.asset}";
    inherit (asset) hash;
  };

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/waza"
    runHook postInstall
  '';

  meta = {
    description = "CLI / Framework for Agent Skills";
    homepage = "https://github.com/microsoft/waza";
    license = lib.licenses.mit;
    mainProgram = "waza";
    platforms = builtins.attrNames source.assets;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
