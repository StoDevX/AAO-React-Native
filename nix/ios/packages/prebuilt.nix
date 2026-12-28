# Compiles a Swift package the app uses, once, and gives back a package to put
# in its place that holds the result as static libraries. The resources stay as
# they are, since only the app's build can put them in the app.
{
  lib,
  fetchgit,
  stdenvNoCC,
  swift,
  swift-env,
  toolchain,
}:
{
  # The package, as nix/ios/locks/app.json names it
  package,
  product ? package,
  # The product's modules and the folder each is in, after those it imports
  modules,
  # The folder of resources, and the module whose code reads them
  resources,
  resourcesFor ? product,
}:
let
  inherit (lib.importJSON ../locks/app.json) hashes state;
  locked = lib.findSingle (
    dependency: dependency.subpath == package
  ) (throw "nix/ios/locks/app.json holds no ${package}")
    (throw "nix/ios/locks/app.json holds ${package} twice")
    state.object.dependencies;

  developer = "${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer";
  sdk = "${developer}/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.0.sdk";
  swiftResources = "${developer}/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";
  resourcesTarget = "${product}Resources";
  names = map (module: module.name) modules;

  # What SwiftPM writes for a target with resources, here looking for the bundle
  # of the target that holds them below.
  resourceAccessor = builtins.toFile "resource_bundle_accessor.swift" ''
    import Foundation

    extension Foundation.Bundle {
      static let module: Bundle = {
        let url = Bundle.main.bundleURL.appendingPathComponent("${package}_${resourcesTarget}.bundle")
        guard let bundle = Bundle(url: url) else {
          fatalError("could not load ${product}'s resources from \(url.path)")
        }
        return bundle
      }()
    }
  '';

  manifest = builtins.toFile "Package.swift" ''
    // swift-tools-version:6.0
    import PackageDescription

    let package = Package(
        name: "${package}",
        defaultLocalization: "en",
        platforms: [.iOS(.v15)],
        products: [
            .library(name: "${product}", targets: ${builtins.toJSON (names ++ [ resourcesTarget ])})
        ],
        targets: [
            ${lib.concatMapStrings (name: ''.binaryTarget(name: "${name}", path: "${name}.xcframework"), '') names}
            .target(name: "${resourcesTarget}", path: "${resourcesTarget}", resources: [.process("Resources")])
        ]
    )
  '';

  xcframework =
    name:
    builtins.toFile "Info.plist" (
      lib.generators.toPlist { escape = true; } {
        AvailableLibraries = [
          {
            BinaryPath = "lib${name}.a";
            LibraryIdentifier = "ios-arm64-simulator";
            LibraryPath = "lib${name}.a";
            SupportedArchitectures = [ "arm64" ];
            SupportedPlatform = "ios";
            SupportedPlatformVariant = "simulator";
          }
        ];
        CFBundlePackageType = "XFWK";
        XCFrameworkFormatVersion = "1.0";
      }
    );
in
stdenvNoCC.mkDerivation {
  pname = "swift-package-${lib.toLower package}";
  inherit (locked.state.checkoutState) version;
  src = fetchgit {
    url = locked.packageRef.location;
    rev = locked.state.checkoutState.revision;
    hash = hashes.${package};
  };
  nativeBuildInputs = [ swift-env ];
  passthru = { inherit package; };

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    source="$PWD"
    mkdir "$TMPDIR/modules"
    ${lib.concatMapStrings (module: ''
      mkdir -p "$TMPDIR/objects/${module.name}"
      cd "$TMPDIR/objects/${module.name}"
      # A path may hold a space.
      find "$source/${module.path}" -name '*.swift' | sort | sed 's/.*/"&"/' >sources
      swift-env ${swift}/usr/bin/swiftc -c -emit-module \
        -emit-module-path "$TMPDIR/modules/${module.name}.swiftmodule" -I "$TMPDIR/modules" \
        -module-name ${module.name} -package-name ${lib.toLower package} \
        -parse-as-library -swift-version 6 -Onone -g -suppress-warnings \
        -DSWIFT_PACKAGE -DDEBUG ${
          lib.optionalString (
            module.name == resourcesFor
          ) "-DSWIFT_MODULE_RESOURCE_BUNDLE_AVAILABLE ${resourceAccessor}"
        } \
        -resource-dir ${swiftResources} -Xcc -resource-dir -Xcc ${swiftResources}/clang \
        -sdk ${sdk} -target arm64-apple-ios15.0-simulator \
        -Xfrontend -no-serialize-debugging-options -Xfrontend -enable-cross-import-overlays \
        -enable-batch-mode -j "$NIX_BUILD_CORES" @sources
      swift-env ${swift}/usr/bin/llvm-ar --format=darwin rcsD lib${module.name}.a *.o
    '') modules}
    cd "$source"
    runHook postBuild
  '';
  installPhase = ''
    mkdir -p $out/${resourcesTarget}
    cp ${manifest} $out/Package.swift
    cp -r ${resources} $out/${resourcesTarget}/Resources
    echo 'enum Empty {}' >$out/${resourcesTarget}/Empty.swift
    ${lib.concatMapStrings (name: ''
      slice=$out/${name}.xcframework/ios-arm64-simulator
      mkdir -p $slice/${name}.swiftmodule
      cp ${xcframework name} $out/${name}.xcframework/Info.plist
      cp "$TMPDIR/objects/${name}/lib${name}.a" $slice/
      for kind in swiftmodule swiftdoc; do
        cp "$TMPDIR/modules/${name}.$kind" $slice/${name}.swiftmodule/arm64-apple-ios-simulator.$kind
      done
    '') names}
  '';
  dontFixup = true;
}
