# The code React Native generates for one pod (see codegen.nix), compiled for
# the simulator. It goes into the pod's own library.
{
  lib,
  runCommand,
  codegen,
  react-native-prebuilt,
  swift-compiler,
  compiler-env,
  simulator-sdk,
}:
generate:
let
  code = codegen generate;
  sdk = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  # What Xcode passes for ReactCodegen, the pod that holds this code otherwise
  clang = lib.concatStringsSep " " [
    "${swift-compiler}/usr/bin/clang -target arm64-apple-ios15.1-simulator -isysroot ${sdk}"
    "-fpascal-strings -O0 -fno-common -fstrict-aliasing -g -w -std=c++20 -stdlib=libc++"
    "-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_DEBUG"
    "-DPOD_CONFIGURATION_DEBUG=1 -DDEBUG=1 -DCOCOAPODS=1 -DRCT_REMOVE_LEGACY_ARCH=1"
    "-DFOLLY_MOBILE=1 -DFOLLY_USE_LIBCPP=1 -DFOLLY_CFG_NO_COROUTINES=1 -DFOLLY_HAVE_CLOCK_GETTIME=1"
    "-I${code} -I${code}/react/renderer/components"
    "-I${react-native-prebuilt}/headers -I${react-native-prebuilt}/dependency-headers"
    "-F${react-native-prebuilt}"
  ];
  objc = "-fobjc-arc -fobjc-abi-version=2 -fobjc-legacy-dispatch -DOBJC_OLD_DISPATCH_PROTOTYPES=0 -include ${sdk}/System/Library/Frameworks/UIKit.framework/Headers/UIKit.h";
in
runCommand "generated-${generate.library}" { nativeBuildInputs = [ compiler-env ]; } ''
  export HOME="$TMPDIR"
  mkdir $out
  cat >compile <<'COMPILE'
  case "$1" in
    *.mm) flags="${objc}" ;;
    *) flags= ;;
  esac
  ${clang} $flags -c "$1" -o "$out/generated-$(echo "$1" | tr / _).o"
  COMPILE
  build="$PWD"
  cd ${code}
  find * -name '*.mm' -o -name '*.cpp' | sort |
    compiler-env xargs -P "$NIX_BUILD_CORES" -n 1 bash -e "$build/compile"
''
