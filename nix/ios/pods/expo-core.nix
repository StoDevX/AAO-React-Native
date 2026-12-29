# Expo's core, which all of its modules import, and its worklets half, each
# compiled from its npm package. expo-frameworks.nix says how to go back to the
# ones Expo publishes.
{
  expo-module,
  framework,
  symlinkJoin,
}:
let
  build =
    name: core:
    framework {
      module = expo-module {
        inherit name;
        npm = "expo-modules-core";
        folder = "";
        options = {
          inherit core;
          swiftVersion = "6";
        };
      };
      links = if core == null then [ ] else [ core ];
    };
  core = build "ExpoModulesCore" null;
in
symlinkJoin {
  name = "expo-core";
  paths = [
    core
    (build "ExpoModulesWorklets" core)
  ];
}
