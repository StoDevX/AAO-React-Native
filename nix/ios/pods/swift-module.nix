# Compiles one Swift module for the simulator, as a static library beside its
# Swift interface.
{
  lib,
  stdenvNoCC,
  expo-macros,
  npm-package,
  react-native-prebuilt,
  runCommand,
  swift,
  swift-env,
  toolchain,
}:
let
  # Expo's core, as its npm package ships it, and what it says of its JavaScript
  # half, which only the app's build compiles
  expo = runCommand "expo-modules-core-prebuilt" { } ''
    mkdir $out
    slice=ios-arm64_x86_64-simulator
    tar xzf ${npm-package "expo-modules-core"}/prebuilds/output/debug/xcframeworks/ExpoModulesCore.tar.gz
    cp -r ExpoModulesCore.xcframework/$slice/ExpoModulesCore.framework $out/
    tar xzf ${npm-package "expo-modules-jsi"}/prebuilds/output/headers/xcframeworks/ExpoModulesJSIHeaders.tar.gz
    cp -r ExpoModulesJSIHeaders.xcframework/$slice $out/javascript
  '';

  developer = "${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer";
  sdk = "${developer}/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.0.sdk";
  swiftResources = "${developer}/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";

  # The compiler, set for the iOS a module needs and whether it uses Expo
  compiler =
    ios: withExpo:
    lib.concatStringsSep " " (
      [
        "swift-env ${swift}/usr/bin/swiftc -c -module-cache-path /build/interfaces"
        "-parse-as-library -swift-version 5 -Onone -g -suppress-warnings -DDEBUG"
        "-resource-dir ${swiftResources} -Xcc -resource-dir -Xcc ${swiftResources}/clang"
        "-sdk ${sdk} -target arm64-apple-ios${ios}-simulator"
        "-Xfrontend -no-serialize-debugging-options -Xfrontend -enable-cross-import-overlays"
      ]
      ++ lib.optionals withExpo [
        "-F ${expo} -I ${expo}/javascript -Xcc -I${expo}/javascript/Headers -F ${react-native-prebuilt}"
        "-Xcc -I${react-native-prebuilt}/headers -Xcc -I${react-native-prebuilt}/dependency-headers"
        "-Xcc -fmodule-map-file=${react-native-prebuilt}/headers/module.modulemap"
        "-load-plugin-executable ${expo-macros}/bin/ExpoModulesMacros#ExpoModulesMacros"
      ]
    );

  # Apple's and Expo's interfaces, read once for all the modules that need the
  # same. Doing so takes a minute, and compiling a small module after it takes a
  # second.
  interfaces =
    ios: withExpo:
    runCommand "swift-interfaces-ios${ios}${lib.optionalString withExpo "-expo"}"
      { nativeBuildInputs = [ swift-env ]; }
      ''
        export HOME="$TMPDIR"
        printf 'import %s\n' SwiftUI UIKit ${lib.optionalString withExpo "ExpoModulesCore"} >Interfaces.swift
        ${compiler ios withExpo} -module-name Interfaces Interfaces.swift
        cp -r /build/interfaces $out
      '';
in
{
  # The module's name, which is its pod's too
  name,
  src,
  # Shell that lists its Swift files, from inside src
  sources ? "find . -name '*.swift' | sort",
  # The folder its podspec is in, once the app is unpacked; shell may work it out
  installed,
  # The oldest iOS it runs on
  ios,
  # Without this it is compiled with no Expo or React Native to import.
  withExpo ? true,
  # What CocoaPods imports into every file of a pod, which some forget to import
  implicitImports ? [ ],
  # Other modules it imports, as this function gives them
  uses ? [ ],
}:
stdenvNoCC.mkDerivation {
  name = "swift-module-${name}";
  inherit src;
  dontUnpack = true;
  nativeBuildInputs = [ swift-env ];
  passthru = {
    inherit installed;
    podName = name;
  };
  buildPhase = ''
    export HOME="$TMPDIR"
    # A path may hold a space.
    (cd $src && ${sources}) | sed "s|.*|\"$src/&\"|" >sources
    [ -s sources ]
    mkdir objects
    cd objects
    cp -r ${interfaces ios withExpo} /build/interfaces
    chmod -R u+w /build/interfaces
    ${compiler ios withExpo} -emit-module -emit-module-path ${name}.swiftmodule -module-name ${name} \
      ${lib.concatMapStringsSep " " (used: "-I ${used}") uses} \
      ${lib.concatMapStringsSep " " (name: "-Xfrontend -import-module -Xfrontend ${name}") implicitImports} \
      -enable-batch-mode -j "$NIX_BUILD_CORES" @../sources
    swift-env ${swift}/usr/bin/llvm-ar --format=darwin rcsD lib${name}.a *.o
  '';
  installPhase = ''
    mkdir -p $out/${name}.swiftmodule
    cp lib${name}.a $out/
    for kind in swiftmodule swiftdoc; do
      cp ${name}.$kind $out/${name}.swiftmodule/arm64-apple-ios-simulator.$kind
    done
  '';
  dontFixup = true;
}
