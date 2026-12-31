# Builds one program from a Swift package without the network, with the
# dependencies recorded in `lock` (see swift-dependencies.nix).
{
  lib,
  stdenvNoCC,
  swift-dependencies,
  unzip,
  swift-env,
}:
{
  pname,
  version,
  src,
  lock,
  # Left out, everything in the package is built.
  product ? null,
  buildFlags ? [ ],
  env ? { },
  patches ? [ ],
  sourceRoot ? null,
  installPhase,
}:
stdenvNoCC.mkDerivation {
  inherit
    pname
    version
    src
    env
    patches
    installPhase
    sourceRoot
    ;
  nativeBuildInputs = [
    unzip
    swift-env
  ];
  configurePhase = ''
    export HOME="$NIX_BUILD_TOP/home"
    mkdir -p "$HOME" .build
  ''
  + swift-dependencies {
    inherit pname lock;
    directory = ".build";
  };
  buildPhase = ''
    runHook preBuild
    swift-env swift build -c release ${lib.optionalString (product != null) "--product ${product} "}\
      --skip-update --disable-automatic-resolution --disable-sandbox \
      --disable-experimental-prebuilts -j "$NIX_BUILD_CORES" \
      ${lib.escapeShellArgs buildFlags}
    runHook postBuild
  '';
  dontFixup = true;
}
