# Builds one program from a Swift package without the network. `lock` holds the
# state SwiftPM records once it has fetched a package's dependencies, and a
# hash for each checkout.
{
  lib,
  stdenvNoCC,
  fetchgit,
  fetchurl,
  linkFarm,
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
let
  inherit (lib.importJSON lock) hashes state;

  checkouts = linkFarm "${pname}-checkouts" (
    map (dependency: {
      name = dependency.subpath;
      path = fetchgit {
        url = dependency.packageRef.location;
        rev = dependency.state.checkoutState.revision;
        hash = hashes.${dependency.subpath};
      };
    }) state.object.dependencies
  );

  # SwiftPM records where it unpacked each binary dependency, as a full path.
  stateFile = builtins.toFile "workspace-state.json" (
    builtins.toJSON (
      lib.recursiveUpdate state {
        object.artifacts = map (
          artifact: artifact // { path = "@build@/${artifact.path}"; }
        ) state.object.artifacts;
      }
    )
  );

  unpackArtifact = artifact: ''
    mkdir -p "$(dirname ".build/${artifact.path}")"
    unzip -q ${
      fetchurl {
        inherit (artifact.source) url;
        sha256 = artifact.source.checksum;
      }
    } -d "$(dirname ".build/${artifact.path}")"
  '';
in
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
    mkdir .build/checkouts
    cp -rH ${checkouts}/* .build/checkouts/
    chmod -R u+w .build/checkouts
    ${lib.concatMapStrings unpackArtifact state.object.artifacts}
    substitute ${stateFile} .build/workspace-state.json --replace-quiet @build@ "$PWD/.build"
  '';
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
