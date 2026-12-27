# react-native-screens, compiled for the simulator as a static library.
{
  lib,
  stdenvNoCC,
  fetchurl,
  project,
  react-native-prebuilt,
  swift,
  swift-env,
  toolchain,
}:
let
  sdk = "${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.0.sdk";

  # What Xcode passes for a Debug build of this pod, less warnings, caches and
  # search paths that turn out empty
  flags = [
    "-target arm64-apple-ios15.1-simulator"
    "-isysroot ${sdk}"
    "-std=c++20 -stdlib=libc++ -fobjc-arc"
    "-fpascal-strings -O0 -fno-common -fstrict-aliasing -g -w"
    "-fobjc-abi-version=2 -fobjc-legacy-dispatch"
    "-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG -DOBJC_OLD_DISPATCH_PROTOTYPES=0"
    "-DPOD_CONFIGURATION_DEBUG=1 -DDEBUG=1 -DCOCOAPODS=1"
    "-DRCT_REMOVE_LEGACY_ARCH=1 -DRCT_NEW_ARCH_ENABLED=1 -DRNS_GAMMA_ENABLED=1"
    "-I$PWD/headers -I$PWD/common/cpp -iquote $PWD/own-headers"
    "-I${project}/ios/build/generated/ios/ReactCodegen"
    "-I${react-native-prebuilt}/headers -I${react-native-prebuilt}/dependency-headers"
    "-F${react-native-prebuilt}"
  ];
in
stdenvNoCC.mkDerivation {
  pname = "pod-RNScreens";
  version = "4.30.0";
  src = fetchurl {
    url = "https://registry.npmjs.org/react-native-screens/-/react-native-screens-4.30.0.tgz";
    hash = "sha512-FrZG/Q5gqoDu0SgP4d2Ly0qdio5DR1KdGPEYImhkz7tmrhpML4C39m6RYLGd5TVLHZwcCh8NPvW9rylevjD0uQ==";
  };
  patches = [
    (builtins.path {
      name = "react-native-screens.patch";
      path = ../../../patches + "/react-native-screens@4.30.0.patch";
    })
  ];
  nativeBuildInputs = [ swift-env ];

  buildPhase = ''
    export HOME="$TMPDIR"
    # CocoaPods puts all of a pod's headers in one folder, and this podspec
    # puts the shared C++ ones in another inside it. Xcode finds a pod's own
    # headers by bare name as well.
    mkdir -p headers/rnscreens own-headers objects
    find "$PWD/ios" -name '*.h' -not -path '*/ios/stubs/*' -exec ln -sf -t headers {} +
    find "$PWD/common/cpp" "$PWD/cpp" -name '*.h' -exec ln -sf -t headers/rnscreens {} +
    ln -s "$PWD"/headers/rnscreens/* own-headers/
    echo '#ifdef __OBJC__
    #import <UIKit/UIKit.h>
    #endif' >prefix.pch

    find ios common/cpp cpp \( -name '*.m' -o -name '*.mm' -o -name '*.cpp' \) -not -path 'ios/stubs/*' | sort >sources
    # Nearly every file reads these, which takes fourteen seconds, so they are
    # read once for each language. Xcode reads them again for every file.
    cat prefix.pch - >shared.h <<HEADERS
    #import <React/RCTViewComponentView.h>
    #import <react/renderer/components/rnscreens/ComponentDescriptors.h>
    #import <react/renderer/components/rnscreens/EventEmitters.h>
    #import <react/renderer/components/rnscreens/Props.h>
    #import <react/renderer/components/rnscreens/RCTComponentViewHelpers.h>
    HEADERS
    clang="${swift}/usr/bin/clang ${lib.concatStringsSep " " flags}"
    swift-env $clang -x objective-c++-header shared.h -o shared.pch &
    grep -v -e React/ -e RCTComponentViewHelpers shared.h | sed 's/^#import/#include/' >shared-cpp.h
    swift-env $clang -x c++-header shared-cpp.h -o shared-cpp.pch &
    wait -n
    wait -n

    cat >compile <<COMPILE
    case "\$1" in
      *.mm) shared="-include-pch shared.pch" ;;
      *) shared="-include-pch shared-cpp.pch" ;;
    esac
    $clang \$shared -c "\$1" -o "objects/\$(echo "\$1" | tr / _).o"
    COMPILE
    swift-env bash -c 'xargs -P "$NIX_BUILD_CORES" -n 1 bash -e compile <sources'
    swift-env ${swift}/usr/bin/llvm-ar --format=darwin rcsD libRNScreens.a objects/*.o
  '';
  installPhase = ''
    mkdir -p $out/lib
    cp libRNScreens.a $out/lib/
  '';
  dontFixup = true;
}
