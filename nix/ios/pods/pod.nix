# Compiles one pod's C, C++ and Objective-C for the simulator, as a static
# library. CocoaPods reads the podspec for the files and settings, so an update
# that moves them needs no change here.
{
  lib,
  jq,
  runCommand,
  stdenvNoCC,
  codegen,
  generated-objects,
  npm-package,
  pod-headers,
  podspec,
  react-native-prebuilt,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
{
  # The pod's name, which is its podspec's too
  name,
  # The npm package it comes in, and any others its podspec looks for
  npm,
  npmDependencies ? [ ],
  # From codegenConfig in package.json, for a pod whose package leaves React
  # Native to generate its code
  generate ? null,
  # Other pods whose headers it includes
  uses ? [ ],
  # Folders of frameworks it includes, and whether its Objective-C has @import
  frameworks ? [ ],
  modules ? false,
  # Other folders of headers
  includes ? [ ],
  # What the Podfile sets for it
  environment ? { },
  # Headers that most files read. Reading React Native's takes fourteen seconds,
  # so they are read once here; Xcode reads them again for every file.
  sharedObjCxx ? [ ],
  sharedCxx ? [ ],
}:
let
  package = npm-package npm;
  generated = codegen (generate // { inherit package; });

  spec = podspec {
    inherit
      name
      npm
      npmDependencies
      environment
      ;
  };

  headers = pod-headers { inherit name package spec; };

  sdk = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";

  # What Xcode passes for a Debug build of any pod, less warnings and caches
  flags = [
    "-target arm64-apple-ios15.1-simulator"
    "-isysroot ${sdk}"
    "-fpascal-strings -O0 -fno-common -fstrict-aliasing -g -w"
    "-DPOD_CONFIGURATION_DEBUG=1 -DDEBUG=1 -DCOCOAPODS=1 -DRCT_REMOVE_LEGACY_ARCH=1"
    "-I${headers}/pods/${name} -I${headers}/pods -iquote ${headers}/by-name"
    (map (pod: "-I${pod.headers}/pods/${pod.podName} -I${pod.headers}/pods") uses)
    # Xcode finds other pods' headers by bare name too.
    "-iquote ${react-native-prebuilt}/React.framework/Headers"
    # Some include their own by bare name.
    (lib.optionalString (generate != null) "-I${generated} -iquote ${generated}/${generate.library}")
    "-I${react-native-prebuilt}/headers -I${react-native-prebuilt}/dependency-headers"
    "-F${react-native-prebuilt}"
    (map (framework: "-F${framework}") frameworks)
    (map (include: "-I${include}") includes)
  ];
  cxx = "-std=c++20 -stdlib=libc++ -D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG";
  objc = "-fobjc-arc -fobjc-abi-version=2 -fobjc-legacy-dispatch -DOBJC_OLD_DISPATCH_PROTOTYPES=0";
  import = headers: lib.concatMapStrings (header: "#import <${header}>\n") headers;
in
stdenvNoCC.mkDerivation {
  pname = "pod-${name}";
  inherit (package) version;
  dontUnpack = true;
  nativeBuildInputs = [
    jq
    compiler-env
  ];
  passthru = {
    inherit spec headers npm;
    podName = name;
    library = generate.library or null;
    # Where pnpm put the package, in shell. One that only another package asks
    # for is not beside the app's own.
    installed = "$(realpath -e node_modules/${npm} || realpath -e node_modules/.pnpm/node_modules/${npm})";
  };

  prefixHeader = ''
    #ifdef __OBJC__
    #import <UIKit/UIKit.h>
    #endif
  '';
  objcxx = import sharedObjCxx;
  cxx = import sharedCxx;
  passAsFile = [
    "prefixHeader"
    "objcxx"
    "cxx"
  ];

  buildPhase = ''
    export HOME="$TMPDIR"
    mkdir objects
    build="$PWD"

    # The podspec's own settings, less folders of other pods, which React
    # Native's release already covers
    settings="$(jq -r --arg root ${package} '[.parts[].settings] | map(
        (.HEADER_SEARCH_PATHS // "" | [scan("\\$\\(PODS_TARGET_SRCROOT\\)[^\" ]*")] | map("-I" + sub("\\$\\(PODS_TARGET_SRCROOT\\)"; $root))),
        (to_entries | map(select(.key == "GCC_PREPROCESSOR_DEFINITIONS" or .key == "GCC_PREPROCESSOR_DEFINITIONS[config=*Debug*]")) |
          map(.value | split(" ") | map(select(. != "" and . != "$(inherited)")) | map("-D" + .))  | add // [])
      ) | add // [] | unique | join(" ")' ${spec})"
    # Xcode gives C++ the C settings too.
    words() {
      jq -r "$1"' | map(split(" ")[]) | map(select(. != "" and . != "$(inherited)" and (startswith("-W") | not)))
        | unique | join(" ") | gsub("\""; "")' ${spec}
    }
    podFlags="$(words '[.parts[] | (.settings.OTHER_CFLAGS // ""), .compiler_flags[]]')"
    cxxSettings="$podFlags $(words '[.parts[] | .settings.OTHER_CPLUSPLUSFLAGS // ""]')"

    clang="${swift-compiler}/usr/bin/clang ${lib.concatStringsSep " " (lib.flatten flags)} $settings"
    c="$clang $podFlags -std=gnu11"
    objc="$c ${objc}${lib.optionalString modules " -fmodules -fmodules-cache-path=$build/modules"}"
    cxx="$clang $cxxSettings ${cxx}"
    objcxx="$cxx ${objc}"

    cp $prefixHeaderPath prefix.pch
    cat prefix.pch $objcxxPath >shared-objcxx.h
    cat prefix.pch $cxxPath >shared-cxx.h
    compiler-env $objcxx -x objective-c++-header shared-objcxx.h -o shared-objcxx.pch &
    headers=($!)
    compiler-env $cxx -x c++-header shared-cxx.h -o shared-cxx.pch &
    headers+=($!)
    compiler-env $objc -x objective-c-header prefix.pch -o shared-objc.pch &
    headers+=($!)
    # One at a time, since a bare wait hides a failure and `wait -n` fails if
    # they have all finished.
    for compiler in "''${headers[@]}"; do
      wait "$compiler"
    done

    cat >compile <<COMPILE
    case "\$1" in
      *.mm) compiler="$objcxx -include-pch $build/shared-objcxx.pch" ;;
      *.m) compiler="$objc -include-pch $build/shared-objc.pch" ;;
      *.c) compiler="$c" ;;
      *) compiler="$cxx -include-pch $build/shared-cxx.pch" ;;
    esac
    \$compiler -c "\$1" -o "$build/objects/\$(echo "\$1" | tr / _).o"
    COMPILE
    jq -r '[.parts[].sources[]] | unique[]' ${spec} >sources
    compiler-env bash -c 'cd "$1" && xargs -P "$NIX_BUILD_CORES" -n 1 bash -e "$2/compile" <"$2/sources"' -- ${package} "$build"
    compiler-env ${swift-compiler}/usr/bin/llvm-ar --format=darwin rcsD lib${name}.a objects/*.o ${
      lib.optionalString (generate != null) "${generated-objects (generate // { inherit package; })}/*.o"
    }
  '';
  installPhase = ''
    mkdir -p $out/lib
    cp lib${name}.a $out/lib/
  '';
  dontFixup = true;
}
