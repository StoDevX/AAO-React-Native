# Compiles one Swift module for the simulator, as a static library beside its
# Swift interface.
#
# It needs Nix's sandbox, with the default `sandbox-build-dir` of /build: Clang
# refuses a module cache at any path but the one it was made at, and the cache
# here is made in one derivation and read in others.
{
  lib,
  stdenvNoCC,
  expo-core,
  expo-modules-jsi,
  expo-macros,
  codegen,
  generated-objects,
  jq,
  pod-headers,
  react-native-prebuilt,
  runCommand,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
let
  developer = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer";
  sdk = "${developer}/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  swiftResources = "${developer}/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";

  # The compiler, set for the iOS a module needs and the Expo it uses, if any
  compiler =
    ios: withExpo: core:
    lib.concatStringsSep " " (
      [
        "compiler-env ${swift-compiler}/usr/bin/swiftc -c -module-cache-path /build/interfaces"
        "-parse-as-library -Onone -g -suppress-warnings -DDEBUG"
        "-resource-dir ${swiftResources} -Xcc -resource-dir -Xcc ${swiftResources}/clang"
        "-sdk ${sdk} -target arm64-apple-ios${ios}-simulator"
        "-Xfrontend -no-serialize-debugging-options -Xfrontend -enable-cross-import-overlays"
      ]
      ++ lib.optionals withExpo [
        "${
          lib.optionalString (core != null) "-F ${core} "
        }-I ${expo-modules-jsi}/include -Xcc -I${expo-modules-jsi}/include/Headers -F ${react-native-prebuilt}"
        "-Xcc -I${react-native-prebuilt}/headers -Xcc -I${react-native-prebuilt}/dependency-headers"
        "-Xcc -fmodule-map-file=${react-native-prebuilt}/headers/module.modulemap"
        "-load-plugin-executable ${expo-macros}/bin/ExpoModulesMacros#ExpoModulesMacros"
      ]
    );

  # The same for the C and Objective-C in a module
  clang =
    ios: core:
    lib.concatStringsSep " " [
      "${swift-compiler}/usr/bin/clang -target arm64-apple-ios${ios}-simulator -isysroot ${sdk}"
      "-O0 -g -w -DDEBUG=1 -DCOCOAPODS=1 -DRCT_REMOVE_LEGACY_ARCH=1"
      "${
        lib.optionalString (core != null) "-F${core} "
      }-I${expo-modules-jsi}/include/Headers -F${react-native-prebuilt} -I${react-native-prebuilt}/headers"
      "-I${react-native-prebuilt}/dependency-headers"
    ];

  objc = "-fobjc-arc -fobjc-abi-version=2 -fobjc-legacy-dispatch -DOBJC_OLD_DISPATCH_PROTOTYPES=0 -include ${sdk}/System/Library/Frameworks/UIKit.framework/Headers/UIKit.h";

  # Apple's and Expo's interfaces, read once for all the modules that need the
  # same. Doing so takes a minute, and compiling a small module after it takes a
  # second.
  interfaces =
    ios: withExpo: core:
    runCommand
      "swift-interfaces-ios${ios}${
        lib.optionalString withExpo (if core == null then "-expo-javascript" else "-${core.name}")
      }"
      { nativeBuildInputs = [ compiler-env ]; }
      ''
        export HOME="$TMPDIR"
        printf 'import %s\n' SwiftUI UIKit ${
          lib.optionalString withExpo (if core == null then "ExpoModulesJSI" else "ExpoModulesCore")
        } >Interfaces.swift
        ${compiler ios withExpo core} -swift-version 5 -module-name Interfaces Interfaces.swift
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
  # The folder of Expo's core frameworks, for the core's own parts to do without
  core ? expo-core,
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
  # Protocols whose conformers' constants to write down, one .swiftconstvalues a
  # file, for a tool that reads them instead of the code
  constantsOf ? [ ],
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
  protocols = builtins.toFile "protocols.json" (builtins.toJSON constantsOf);
  searches =
    map (framework: "-F${framework}") frameworks
    ++ lib.optional (generate != null) "-I${codegen generate}";

  # CocoaPods makes a pod a module of all its headers.
  allPods = pods ++ lib.optional mixed own;
  podModules = runCommand "pod-modules-${name}" { } (
    "mkdir $out\n"
    + lib.concatMapStrings (pod: ''
      # A module covers the folder of its umbrella header.
      mkdir $out/${pod.podName}
      ln -s ${pod.headers}/public.h $out/${pod.podName}/${pod.podName}-umbrella.h
      echo 'module ${pod.podName} { umbrella header "${pod.podName}-umbrella.h" export * }' >$out/${pod.podName}/${pod.podName}.modulemap
    '') allPods
  );
  podFlags = lib.concatMapStringsSep " " (
    pod:
    "-Xcc -fmodule-map-file=${podModules}/${pod.podName}/${pod.podName}.modulemap -Xcc -I${pod.headers}/pods -Xcc -I${pod.headers}/pods/${pod.podName}"
  ) allPods;
in
stdenvNoCC.mkDerivation {
  name = "swift-module-${name}";
  inherit src;
  dontUnpack = true;
  nativeBuildInputs = [
    jq
    compiler-env
  ];
  passthru = {
    inherit installed ios;
    podName = name;
    library = generate.library or null;
    # For whoever imports it or links it
    inherit frameworks;
    pod = lib.optional mixed own;
  };
  buildPhase = ''
    export HOME="$TMPDIR"
    # A path may hold a space.
    (cd $src && ${sources}) | sed "s|.*|\"$src/&\"|" >sources
    [ -s sources ]
    mkdir objects
    cd objects
    cp -r ${interfaces ios withExpo core} /build/interfaces
    chmod -R u+w /build/interfaces
    ${lib.optionalString mixed ''
      setting() {
        jq -r --arg name "$1" '[.parts[].settings[$name] // "" | split(" ")[] | select(. != "" and . != "$(inherited)")] | join(" ")' ${spec}
      }
      swiftSettings="$(setting OTHER_SWIFT_FLAGS)"
      cxxSettings="$(setting OTHER_CPLUSPLUSFLAGS)"
      cSettings="$(setting OTHER_CFLAGS) $(jq -r '[.parts[].compiler_flags[] | split(" ")[] | select(. != "" and . != "$(inherited)")] | unique | join(" ")' ${spec}) $(setting GCC_PREPROCESSOR_DEFINITIONS | sed -E 's/[^ ]+/-D&/g')"
    ''}
    ${compiler ios withExpo core} -emit-module -emit-module-path ${name}.swiftmodule -module-name ${name} \
      -swift-version ${swiftVersion} \
      ${lib.concatMapStringsSep " " (used: "-I ${used}") uses} \
      ${
        lib.concatMapStringsSep " " (name: "-Xfrontend -import-module -Xfrontend ${name}") implicitImports
      } \
      ${lib.concatMapStringsSep " " (search: "-Xcc ${search}") searches} \
      ${lib.concatMapStringsSep " " (framework: "-F ${framework}") frameworks} \
      ${podFlags} ${lib.optionalString mixed "-import-underlying-module $swiftSettings"}${
        lib.optionalString (
          constantsOf != [ ]
        ) " -emit-const-values -Xfrontend -const-gather-protocols-file -Xfrontend ${protocols}"
      } \
      -emit-objc-header -emit-objc-header-path ${name}-Swift.h \
      -enable-batch-mode -j "$NIX_BUILD_CORES" @../sources
    ${lib.optionalString mixed ''
      cat >../compile <<COMPILE
      case "\$1" in
        *.mm) language="$cxxSettings ${objc} -std=c++20 -stdlib=libc++" ;;
        *.cpp) language="$cxxSettings -std=c++20 -stdlib=libc++" ;;
        *.m) language="${objc} -std=gnu11 -fmodules -fmodules-cache-path=$TMPDIR/modules" ;;
        *) language=-std=gnu11 ;;
      esac
      ${clang ios core} $cSettings \$language -iquote . -iquote ${own.headers}/by-name ${
        lib.concatMapStringsSep " " (
          pod: "-I${pod.headers}/pods -I${pod.headers}/pods/${pod.podName}"
        ) allPods
      } ${toString searches} -c "$src/\$1" -o "\$(echo "\$1" | tr / _).o"
      COMPILE
      jq -r '[.parts[].sources[] | select(test("\\.(c|cpp|mm?)$"))] | unique[]' ${spec} |
        compiler-env xargs -r -P "$NIX_BUILD_CORES" -n 1 bash -e ../compile
    ''}
    compiler-env ${swift-compiler}/usr/bin/llvm-ar --format=darwin rcsD lib${name}.a *.o ${
      lib.optionalString (generate != null) "${generated-objects generate}/*.o"
    }
  '';
  installPhase = ''
    mkdir -p $out/${name}.swiftmodule
    cp lib${name}.a ${name}-Swift.h $out/${
      lib.optionalString (constantsOf != [ ]) "\n    install -Dm644 -t $out/constants *.swiftconstvalues"
    }
    for kind in swiftmodule swiftdoc; do
      cp ${name}.$kind $out/${name}.swiftmodule/arm64-apple-ios-simulator.$kind
    done
  '';
  dontFixup = true;
}
