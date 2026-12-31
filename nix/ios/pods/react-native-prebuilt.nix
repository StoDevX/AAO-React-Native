# React Native as its release ships it for iOS: the framework and the headers
# of everything built into it, unpacked as its podspecs would.
{ runCommand, pod-downloads }:
runCommand "react-native-prebuilt" { } ''
  mkdir -p $out/headers core dependencies
  tar xzf ${pod-downloads.RCT_TESTONLY_RNCORE_TARBALL_PATH} -C core
  tar xzf ${pod-downloads.RCT_USE_LOCAL_RN_DEP} -C dependencies

  slice=ios-arm64_x86_64-simulator
  cp -r core/React.xcframework/$slice/React.framework $out/
  cp -r core/ReactNativeHeaders.xcframework/$slice/Headers/. $out/headers/
  # Apart, since a module map in the first covers only that
  mkdir $out/dependency-headers
  cp -r "$(find dependencies -type d -name Headers | sort | head -n 1)"/. $out/dependency-headers/
''
