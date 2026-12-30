# Compiles a Swift package the app uses, once, as a static library for each of its
# modules beside its Swift interface. The resources stay as they are, for app.nix
# to put in the app.
{
  lib,
  fetchgit,
  stdenvNoCC,
  swift-compiler,
  compiler-env,
  simulator-sdk,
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
  locked =
    lib.findSingle (dependency: dependency.subpath == package)
      (throw "nix/ios/locks/app.json holds no ${package}")
      (throw "nix/ios/locks/app.json holds ${package} twice")
      state.object.dependencies;

  developer = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle/Developer";
  sdk = "${developer}/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  swiftResources = "${developer}/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";
  # The folder app.nix puts the resources in
  bundle = "${package}_${product}Resources";
  names = map (module: module.name) modules;

  # What SwiftPM writes for a target with resources
  resourceAccessor = builtins.toFile "resource_bundle_accessor.swift" ''
    import Foundation

    extension Foundation.Bundle {
      static let module: Bundle = {
        let url = Bundle.main.bundleURL.appendingPathComponent("${bundle}.bundle")
        guard let bundle = Bundle(url: url) else {
          fatalError("could not load ${product}'s resources from \(url.path)")
        }
        return bundle
      }()
    }
  '';
in
stdenvNoCC.mkDerivation {
  pname = "swift-package-${lib.toLower package}";
  inherit (locked.state.checkoutState) version;
  src = fetchgit {
    url = locked.packageRef.location;
    rev = locked.state.checkoutState.revision;
    hash = hashes.${package};
  };
  nativeBuildInputs = [ compiler-env ];
  passthru = {
    inherit package bundle;
    moduleNames = names;
  };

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
      compiler-env ${swift-compiler}/usr/bin/swiftc -c -emit-module \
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
      compiler-env ${swift-compiler}/usr/bin/llvm-ar --format=darwin rcsD lib${module.name}.a *.o
    '') modules}
    cd "$source"
    runHook postBuild
  '';
  installPhase = ''
    mkdir $out
    cp -r ${resources} $out/Resources
    ${lib.concatMapStrings (name: ''
      cp "$TMPDIR/objects/${name}/lib${name}.a" $out/
      mkdir $out/${name}.swiftmodule
      for kind in swiftmodule swiftdoc; do
        cp "$TMPDIR/modules/${name}.$kind" $out/${name}.swiftmodule/arm64-apple-ios-simulator.$kind
      done
    '') names}
  '';
  dontFixup = true;
}
