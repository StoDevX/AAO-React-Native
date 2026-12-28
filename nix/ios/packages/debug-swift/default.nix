# DebugSwift for the simulator, compiled once here as a static library. Its
# strings stay outside, since only the app's build can put them in the app.
{
  lib,
  fetchgit,
  stdenvNoCC,
  swift,
  swift-env,
  toolchain,
}:
let
  inherit (lib.importJSON ../../locks/app.json) hashes state;
  locked =
    lib.findSingle (dependency: dependency.subpath == "DebugSwift")
      (throw "nix/ios/locks/app.json holds no DebugSwift")
      (throw "nix/ios/locks/app.json holds DebugSwift twice")
      state.object.dependencies;
  artifactbundle = "${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer";
  sdk = "${artifactbundle}/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.0.sdk";
  resources = "${artifactbundle}/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";
in
stdenvNoCC.mkDerivation {
  pname = "debug-swift";
  inherit (locked.state.checkoutState) version;
  src = fetchgit {
    url = locked.packageRef.location;
    rev = locked.state.checkoutState.revision;
    hash = hashes.DebugSwift;
  };
  nativeBuildInputs = [ swift-env ];

  # What SwiftPM writes for a target with resources, here looking for the bundle
  # of the target that holds them in the package that stands in for this one.
  resourceAccessor = ''
    import Foundation

    extension Foundation.Bundle {
      static let module: Bundle = {
        let url = Bundle.main.bundleURL.appendingPathComponent("DebugSwift_DebugSwiftResources.bundle")
        guard let bundle = Bundle(url: url) else {
          fatalError("could not load DebugSwift's resources from \(url.path)")
        }
        return bundle
      }()
    }
  '';
  passAsFile = [ "resourceAccessor" ];

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    cp "$resourceAccessorPath" DebugSwift/resource_bundle_accessor.swift
    find "$PWD/DebugSwift" -name '*.swift' | sort | sed 's/.*/"&"/' >sources
    mkdir objects
    cd objects
    swift-env ${swift}/usr/bin/swiftc -c -emit-module -emit-module-path DebugSwift.swiftmodule \
      -module-name DebugSwift -parse-as-library -swift-version 6 -Onone -g -suppress-warnings \
      -DSWIFT_PACKAGE -DDEBUG -DSWIFT_MODULE_RESOURCE_BUNDLE_AVAILABLE \
      -resource-dir ${resources} -Xcc -resource-dir -Xcc ${resources}/clang \
      -sdk ${sdk} -target arm64-apple-ios15.0-simulator \
      -Xfrontend -no-serialize-debugging-options \
      -enable-batch-mode -j "$NIX_BUILD_CORES" @../sources
    swift-env ${swift}/usr/bin/llvm-ar --format=darwin rcsD ../DebugSwift.a *.o
    cd ..
    runHook postBuild
  '';
  # A package in place of DebugSwift's own, holding the result
  installPhase = ''
    slice=$out/DebugSwift.xcframework/ios-arm64-simulator
    modules=$slice/DebugSwift.swiftmodule
    mkdir -p $modules $out/DebugSwiftResources
    cp ${./Package.swift} $out/Package.swift
    cp ${./Info.plist} $out/DebugSwift.xcframework/Info.plist
    cp DebugSwift.a $slice/libDebugSwift.a
    for kind in swiftmodule swiftdoc; do
      cp objects/DebugSwift.$kind $modules/arm64-apple-ios-simulator.$kind
    done
    cp -r DebugSwift/Resources $out/DebugSwiftResources/
    echo 'enum Empty {}' >$out/DebugSwiftResources/Empty.swift
  '';
  dontFixup = true;
}
