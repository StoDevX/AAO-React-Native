# Compiles one Swift module for the simulator, as a static library beside its
# Swift interface.
{
  lib,
  stdenvNoCC,
  expo-macros,
  codegen,
  generated-objects,
  jq,
  npm-package,
  pod-headers,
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
    tar xzf ${npm-package "expo-modules-core"}/prebuilds/output/debug/xcframeworks/ExpoModulesWorklets.tar.gz
    cp -r ExpoModulesWorklets.xcframework/$slice/ExpoModulesWorklets.framework $out/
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
        "-parse-as-library -Onone -g -suppress-warnings -DDEBUG"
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

  # The same for the C and Objective-C in a module
  clang =
    ios:
    lib.concatStringsSep " " [
      "${swift}/usr/bin/clang -target arm64-apple-ios${ios}-simulator -isysroot ${sdk}"
      "-O0 -g -w -DDEBUG=1 -DCOCOAPODS=1 -DRCT_REMOVE_LEGACY_ARCH=1"
      "-F${expo} -F${react-native-prebuilt} -I${react-native-prebuilt}/headers"
      "-I${react-native-prebuilt}/dependency-headers"
    ];

  objc = "-fobjc-arc -fobjc-abi-version=2 -fobjc-legacy-dispatch -DOBJC_OLD_DISPATCH_PROTOTYPES=0 -include ${sdk}/System/Library/Frameworks/UIKit.framework/Headers/UIKit.h";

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
        ${compiler ios withExpo} -swift-version 5 -module-name Interfaces Interfaces.swift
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
  # The language its podspec asks for
  swiftVersion ? "5",
  # Without this it is compiled with no Expo or React Native to import.
  withExpo ? true,
  # For a module that is part Objective-C, which its Swift uses: what podspec.nix
  # read, relative to src
  spec ? null,
  # Where its TypeScript is, for one that leaves React Native to generate code:
  # what codegen.nix takes
  generate ? null,
  # Folders of other frameworks it imports
  frameworks ? [ ],
  # Objective-C pods it imports, as pod.nix gives them
  pods ? [ ],
  # What CocoaPods imports into every file of a pod, which some forget to import
  implicitImports ? [ ],
  # Other modules it imports, as this function gives them
  uses ? [ ],
}:
let
  own = {
    podName = name;
    headers = pod-headers {
      inherit name spec;
      package = src;
    };
  };
  mixed = spec != null;
  searches =
    map (framework: "-F${framework}") frameworks
    ++ lib.optional (generate != null) "-I${codegen generate}";

  # CocoaPods makes a pod a module of all its headers.
  allPods = pods ++ lib.optional mixed own;
  podModules = runCommand "pod-modules-${name}" { } (
    "mkdir $out\n"
    + lib.concatMapStrings (pod: ''
      ln -s ${pod.headers}/public.h $out/${pod.podName}-umbrella.h
      echo 'module ${pod.podName} { umbrella header "${pod.podName}-umbrella.h" export * }' >$out/${pod.podName}.modulemap
    '') allPods
  );
  podFlags = lib.concatMapStringsSep " " (
    pod:
    "-Xcc -fmodule-map-file=${podModules}/${pod.podName}.modulemap -Xcc -I${pod.headers}/pods -Xcc -I${pod.headers}/pods/${pod.podName}"
  ) allPods;
in
stdenvNoCC.mkDerivation {
  name = "swift-module-${name}";
  inherit src;
  dontUnpack = true;
  nativeBuildInputs = [
    jq
    swift-env
  ];
  passthru = {
    inherit installed;
    podName = name;
    library = generate.library or null;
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
    ${lib.optionalString mixed ''
      setting() {
        jq -r --arg name "$1" '[.parts[].settings[$name] // "" | split(" ")[] | select(. != "" and . != "$(inherited)")] | join(" ")' ${spec}
      }
      swiftSettings="$(setting OTHER_SWIFT_FLAGS)"
      cxxSettings="$(setting OTHER_CPLUSPLUSFLAGS)"
      cSettings="$(setting OTHER_CFLAGS) $(jq -r '[.parts[].compiler_flags[] | split(" ")[] | select(. != "" and . != "$(inherited)")] | unique | join(" ")' ${spec})"
    ''}
    ${compiler ios withExpo} -emit-module -emit-module-path ${name}.swiftmodule -module-name ${name} \
      -swift-version ${swiftVersion} \
      ${lib.concatMapStringsSep " " (used: "-I ${used}") uses} \
      ${
        lib.concatMapStringsSep " " (name: "-Xfrontend -import-module -Xfrontend ${name}") implicitImports
      } \
      ${lib.concatMapStringsSep " " (search: "-Xcc ${search}") searches} \
      ${lib.concatMapStringsSep " " (framework: "-F ${framework}") frameworks} \
      ${podFlags} ${lib.optionalString mixed "-import-underlying-module $swiftSettings -emit-objc-header -emit-objc-header-path ${name}-Swift.h"} \
      -enable-batch-mode -j "$NIX_BUILD_CORES" @../sources
    ${lib.optionalString mixed ''
      jq -r '[.parts[].sources[] | select(test("\\.(c|cpp|mm?)$"))] | unique[]' ${spec} |
        while read -r file; do
          case "$file" in
            *.mm) language="$cxxSettings ${objc} -std=c++20 -stdlib=libc++" ;;
            *.cpp) language="$cxxSettings -std=c++20 -stdlib=libc++" ;;
            *.m) language="${objc} -std=gnu11 -fmodules -fmodules-cache-path=$TMPDIR/modules" ;;
            *) language=-std=gnu11 ;;
          esac
          swift-env ${clang ios} $cSettings $language -iquote . -iquote ${own.headers}/by-name ${
            lib.concatMapStringsSep " " (
              pod: "-I${pod.headers}/pods -I${pod.headers}/pods/${pod.podName}"
            ) allPods
          } ${toString searches} -c "$src/$file" -o "$(echo "$file" | tr / _).o"
        done
    ''}
    swift-env ${swift}/usr/bin/llvm-ar --format=darwin rcsD lib${name}.a *.o ${
      lib.optionalString (generate != null) "${generated-objects generate}/*.o"
    }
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
