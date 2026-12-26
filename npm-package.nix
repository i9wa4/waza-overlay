{
  lib,
  importNpmLock,
  nodejs_24,
  stdenv,
  autoPatchelfHook,
  pname,
  mainProgram ? pname,
  description,
  homepage,
  license,
}:
let
  npmRoot = ./npm + "/${pname}";
  package = lib.importJSON (npmRoot + "/package.json");
  version = package.dependencies.${pname};
  lock = lib.importJSON (npmRoot + "/package-lock.json");
  bins = builtins.attrNames lock.packages."node_modules/${pname}".bin;
in
importNpmLock.buildNodeModules {
  inherit npmRoot;
  nodejs = nodejs_24;
  derivationArgs = {
    inherit pname version;
    # cf includes the workerd native executable.
    nativeBuildInputs = lib.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
    buildInputs = lib.optional stdenv.hostPlatform.isLinux stdenv.cc.cc.lib;
    dontStrip = true;
    postInstall = ''
      mkdir -p "$out/bin"
      for bin in ${lib.escapeShellArgs bins}; do
        ln -s "../node_modules/.bin/$bin" "$out/bin/$bin"
      done
    '';
    meta = {
      inherit
        description
        homepage
        license
        mainProgram
        ;
      platforms = nodejs_24.meta.platforms;
    };
  };
}
