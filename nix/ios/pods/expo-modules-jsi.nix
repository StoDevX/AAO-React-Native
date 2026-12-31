# Expo's bridge between Swift and React Native's JavaScript engine: its framework,
# and in include/ what importing it takes.
{
  lib,
  framework-info,
  npm-package,
  react-native-prebuilt,
  runCommand,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
let
  name = "ExpoModulesJSI";
  # As its Package.swift has it
  ios = "16.4";
  package = "${npm-package "expo-modules-jsi"}/apple";

  bundle = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle";
  sdk = "${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  swiftResources = "${bundle}/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";
  target = "-target arm64-apple-ios${ios}-simulator";

  headers = "-I${swift-compiler}/usr/include -I${react-native-prebuilt}/headers -I${react-native-prebuilt}/dependency-headers";
  forClang = flags: lib.concatMapStringsSep " " (flag: "-Xcc ${flag}") (lib.splitString " " flags);
in
runCommand "expo-modules-jsi" { nativeBuildInputs = [ compiler-env ]; } ''
  export HOME="$TMPDIR"
  cxx=${package}/Sources/${name}-Cxx
  # The modules its Swift imports: React Native's, as its generate-modulemap.sh
  # has it, and its own C++
  cat >module.modulemap <<'MODULES'
  module jsi {
    header "${react-native-prebuilt}/headers/jsi/jsi.h"
    header "${react-native-prebuilt}/headers/jsi/instrumentation.h"
    export *
  }
  MODULES
  mkdir cxx
  echo "module ExpoModulesJSI_Cxx { umbrella \"$cxx/include\" export * }" >cxx/module.modulemap

  for file in $cxx/*.cpp; do
    compiler-env ${swift-compiler}/usr/bin/clang ${target} -isysroot ${sdk} -std=c++20 -stdlib=libc++ -O2 -g -w \
      -I$cxx/include -I$cxx/include/Public ${headers} -c "$file" -o "$(basename "$file").o"
  done

  # Its Swift extends C++ types, which the compiler refuses in a framework whose
  # binary may change under its users unless told that the types will not.
  find ${package}/Sources/${name} -name '*.swift' | sort >sources
  compiler-env ${swift-compiler}/usr/bin/swiftc -c -wmo -O -g -suppress-warnings -parse-as-library \
    -module-name ${name} -swift-version 6 -enable-library-evolution -cxx-interoperability-mode=default \
    -enable-experimental-feature AssumeResilientCxxTypes \
    -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature InferIsolatedConformances \
    -resource-dir ${swiftResources} -Xcc -resource-dir -Xcc ${swiftResources}/clang -sdk ${sdk} ${target} \
    -Xfrontend -clang-header-expose-decls=has-expose-attr -Xcc -std=c++20 \
    -Xcc -fmodule-map-file="$PWD/module.modulemap" -Xcc -fmodule-map-file="$PWD/cxx/module.modulemap" \
    -Xcc -I$cxx/include -Xcc -I$cxx/include/Public ${forClang headers} \
    -Xcc -iapinotes-modules -Xcc ${package}/APINotes -o ${name}.o \
    -emit-module -emit-module-path ${name}.swiftmodule \
    -emit-objc-header -emit-objc-header-path ${name}-Swift.h @sources

  # What whoever imports it reads, laid out as Expo's build script has it
  interface=$out/include/${name}.swiftmodule
  headers=$out/include/Headers/${name}
  mkdir -p $interface $headers
  for kind in swiftmodule swiftdoc; do
    cp ${name}.$kind $interface/arm64-apple-ios-simulator.$kind
  done
  cp ${name}-Swift.h $cxx/include/Public/*.h $headers/
  {
    echo 'module ${name} { header "${name}-Swift.h" export *'
    echo 'explicit module Cxx { requires cplusplus'
    for header in $cxx/include/Public/*.h; do
      echo "header \"$(basename "$header")\""
    done
    echo 'export * } }'
  } >$headers/module.modulemap

  # React Native's symbols come from the app.
  framework=$out/${name}.framework
  mkdir -p $framework
  compiler-env ${swift-compiler}/usr/bin/clang ${target} -dynamiclib -isysroot ${sdk} -resource-dir ${swiftResources}/clang \
    -fuse-ld=lld --ld-path=${bundle}/toolset/bin/ld64.lld \
    -install_name @rpath/${name}.framework/${name} -Xlinker -rpath -Xlinker /usr/lib/swift \
    -L${swiftResources}/iphonesimulator -L${sdk}/usr/lib/swift -fobjc-link-runtime -lc++ \
    -Xlinker -undefined -Xlinker dynamic_lookup -Xlinker -dead_strip \
    -Xlinker -unexported_symbols_list -Xlinker ${package}/scripts/unexported-swift-runtime-symbols.txt \
    *.o -o $framework/${name}
  cp ${framework-info name ios} $framework/Info.plist
''
