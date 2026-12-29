# React Native's libraries as its release ships them, for a framework to link to
{
  pod-downloads,
  react-native-prebuilt,
  runCommand,
}:
runCommand "app-binaries" { } ''
  slice=ios-arm64_x86_64-simulator
  mkdir $out hermes dependencies
  ln -s ${react-native-prebuilt}/React.framework $out/
  tar xzf ${pod-downloads.HERMES_ENGINE_TARBALL_PATH} -C hermes
  tar xzf ${pod-downloads.RCT_USE_LOCAL_RN_DEP} -C dependencies
  for name in hermesvm ReactNativeDependencies; do
    cp -r "$(find hermes dependencies -path "*/$name.xcframework/$slice/$name.framework" -prune | head -n 1)" $out/
  done
''
