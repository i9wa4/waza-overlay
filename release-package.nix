{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  pname,
  mainProgram,
  homepage,
  description,
  license,
  releaseUrl,
  installInLibexec ? false,
}:
let
  source = lib.importJSON (./sources + "/${pname}.json");
  system = stdenvNoCC.hostPlatform.system;
  asset = source.assets.${system} or (throw "${pname}: unsupported system ${system}");
  isZip = lib.hasSuffix ".zip" asset.asset;
in
stdenvNoCC.mkDerivation {
  inherit pname;
  inherit (source) version;

  src = fetchurl {
    url = "${releaseUrl source.version}/${asset.asset}";
    inherit (asset) hash;
  };

  nativeBuildInputs = lib.optional isZip unzip;
  dontUnpack = true;

  installPhase =
    if isZip then
      ''
        runHook preInstall
        unzip -q "$src" -d unpacked
        install -Dm755 "$(find unpacked -type f -name '${mainProgram}')" "$out/bin/${mainProgram}"
        runHook postInstall
      ''
    else if installInLibexec then
      ''
        runHook preInstall
        install -Dm755 "$src" "$out/libexec/${mainProgram}"
        mkdir -p "$out/bin"
        ln -s "../libexec/${mainProgram}" "$out/bin/${mainProgram}"
        runHook postInstall
      ''
    else
      ''
        runHook preInstall
        install -Dm755 "$src" "$out/bin/${mainProgram}"
        runHook postInstall
      '';

  meta = {
    inherit
      description
      homepage
      license
      mainProgram
      ;
    platforms = builtins.attrNames source.assets;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
