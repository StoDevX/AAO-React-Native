# MapLibre for the simulator, at the version the app's Swift packages lock.
{
  lib,
  fetchurl,
  runCommand,
  unzip,
}:
let
  source =
    (lib.findSingle (artifact: artifact.targetName == "MapLibre")
      (throw "nix/ios/locks/app.json holds no MapLibre")
      (throw "nix/ios/locks/app.json holds MapLibre twice")
      (lib.importJSON ../locks/app.json).state.object.artifacts
    ).source;
in
runCommand "maplibre-framework" { nativeBuildInputs = [ unzip ]; } ''
  unzip -q ${
    fetchurl {
      inherit (source) url;
      sha256 = source.checksum;
    }
  }
  mkdir $out
  cp -r MapLibre.xcframework/ios-arm64_x86_64-simulator/MapLibre.framework $out/
''
