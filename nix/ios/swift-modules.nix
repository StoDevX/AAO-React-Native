# The app's own Swift modules, each compiled by itself. There is no list to
# keep: any folder in one of modules/ with a podspec is one, and its podspec
# gives its name, the iOS it needs, and the other modules it uses.
{
  lib,
  stdenvNoCC,
  npm-package,
  react-native-prebuilt,
  runCommand,
  swift,
  swift-env,
  toolchain,
}:
let
  root = ../../modules;
  foldersIn =
    path: lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));

  # Every quoted word that follows `before` in the podspec
  quoted =
    before: podspec:
    map lib.head (lib.filter lib.isList (builtins.split "${before}[^'\n]*'([^']+)'" podspec));

  read =
    folder:
    let
      source = root + "/${folder}";
      podspecs = lib.filter (lib.hasSuffix ".podspec") (lib.attrNames (builtins.readDir source));
      podspec = builtins.readFile (source + "/${lib.head podspecs}");
      dependencies = quoted "s\\.dependency" podspec;
    in
    lib.optional (podspecs != [ ]) {
      inherit folder source;
      name = lib.head (quoted "s\\.name " podspec);
      ios =
        let
          asked = lib.head (quoted ":ios =>" podspec);
        in
        if lib.versionOlder asked oldest then oldest else asked;
      # A module that leaves this out is compiled without Expo or React Native,
      # and fails if it turns out to need them.
      withExpo = lib.elem "ExpoModulesCore" dependencies;
      uses = lib.remove "ExpoModulesCore" dependencies;
    };

  all = lib.concatMap (
    module: lib.concatMap (folder: read "${module}/${folder}") (foldersIn (root + "/${module}"))
  ) (foldersIn root);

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

  # The oldest iOS that Expo's core runs on
  oldest = "16.4";

  # The compiler, set for one module
  compiler =
    { ios, withExpo, ... }:
    lib.concatStringsSep " " [
      "swift-env ${swift}/usr/bin/swiftc -c -module-cache-path /build/interfaces"
      "-parse-as-library -swift-version 5 -Onone -g -suppress-warnings -DDEBUG"
      "-resource-dir ${swiftResources} -Xcc -resource-dir -Xcc ${swiftResources}/clang"
      "-sdk ${sdk} -target arm64-apple-ios${ios}-simulator"
      "-Xfrontend -no-serialize-debugging-options -Xfrontend -enable-cross-import-overlays"
    ]
    + lib.optionalString withExpo (
      lib.concatMapStrings (flag: " " + flag) [
        "-F ${expo} -I ${expo}/javascript -Xcc -I${expo}/javascript/Headers -F ${react-native-prebuilt}"
        "-Xcc -I${react-native-prebuilt}/headers -Xcc -I${react-native-prebuilt}/dependency-headers"
        "-Xcc -fmodule-map-file=${react-native-prebuilt}/headers/module.modulemap"
      ]
    );

  # Apple's and Expo's interfaces, read once for all the modules that need the
  # same iOS. Doing so takes a minute, and compiling a small module after it
  # takes a second.
  interfaces =
    module@{ ios, withExpo, ... }:
    runCommand "swift-interfaces-ios${ios}${lib.optionalString withExpo "-expo"}" {
      nativeBuildInputs = [ swift-env ];
    } ''
      export HOME="$TMPDIR"
      printf 'import %s\n' SwiftUI UIKit ${lib.optionalString withExpo "ExpoModulesCore"} >Interfaces.swift
      ${compiler module} -module-name Interfaces Interfaces.swift
      cp -r /build/interfaces $out
    '';

  build =
    module@{
      name,
      folder,
      source,
      uses,
      ...
    }:
    stdenvNoCC.mkDerivation {
      name = "swift-module-${lib.replaceStrings [ "/" ] [ "-" ] folder}";
      src = lib.fileset.toSource {
        root = source;
        fileset = lib.fileset.fileFilter (file: file.hasExt "swift") source;
      };
      nativeBuildInputs = [ swift-env ];
      passthru = {
        inherit folder;
        podName = name;
      };
      buildPhase = ''
        export HOME="$TMPDIR"
        find "$PWD" -name '*.swift' | sort | sed 's/.*/"&"/' >"$TMPDIR/sources"
        mkdir "$TMPDIR/objects"
        cd "$TMPDIR/objects"
        cp -r ${interfaces module} /build/interfaces
        chmod -R u+w /build/interfaces
        ${compiler module} -emit-module -emit-module-path ${name}.swiftmodule -module-name ${name} \
          ${lib.concatMapStringsSep " " (used: "-I ${modules.${used}}") uses} \
          -enable-batch-mode -j "$NIX_BUILD_CORES" @"$TMPDIR/sources"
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
    };

  modules = lib.listToAttrs (
    map (module: lib.nameValuePair module.name (build module)) all
  );
in
modules
