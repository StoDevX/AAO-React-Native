# Expo's core, as its npm package ships it, and what it says of its JavaScript
# half, which expo-modules-jsi.nix compiles
{ npm-package, runCommand }:
runCommand "expo-modules-core-prebuilt" { } ''
  mkdir $out
  slice=ios-arm64_x86_64-simulator
  tar xzf ${npm-package "expo-modules-core"}/prebuilds/output/debug/xcframeworks/ExpoModulesCore.tar.gz
  cp -r ExpoModulesCore.xcframework/$slice/ExpoModulesCore.framework $out/
  tar xzf ${npm-package "expo-modules-core"}/prebuilds/output/debug/xcframeworks/ExpoModulesWorklets.tar.gz
  cp -r ExpoModulesWorklets.xcframework/$slice/ExpoModulesWorklets.framework $out/
  tar xzf ${npm-package "expo-modules-jsi"}/prebuilds/output/headers/xcframeworks/ExpoModulesJSIHeaders.tar.gz
  cp -r ExpoModulesJSIHeaders.xcframework/$slice $out/javascript
''
