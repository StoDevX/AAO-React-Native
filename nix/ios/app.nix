# The app, linked and put together for the simulator from what Nix compiled
# apart, without Xcode's build system. It holds no JavaScript yet, so it needs
# Metro or a bundle beside it to run.
{
  lib,
  stdenvNoCC,
  app-code,
  app-frameworks,
  app-intents,
  app-resources,
  expo-modules,
  icons,
  launch-screen,
  maplibre-framework,
  native-packages,
  native-pods,
  other-modules,
  package-resources,
  swift-compiler,
  compiler-env,
  swift-modules,
  simulator-sdk,
}:
let
  bundle = "${simulator-sdk}/.swiftpm/swift-sdks/darwin.artifactbundle";
  sdk = "${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk";
  swiftResources = "${bundle}/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift";

  modules = lib.filter lib.isDerivation (
    lib.concatMap lib.attrValues [
      swift-modules
      expo-modules
      other-modules
    ]
  );
  libraries =
    map (pod: "${pod}/lib/lib${pod.podName}.a") native-pods
    ++ map (module: "${module}/lib${module.podName}.a") modules
    ++ lib.concatMap (
      package: map (name: "${package}/lib${name}.a") package.moduleNames
    ) native-packages;
  # What stands in for a pod of its name in CocoaPods' list
  compiled = map (library: library.podName) (native-pods ++ modules) ++ [
    "ReactAppDependencyProvider"
    "ReactCodegen"
  ];
  searches = lib.concatMapStringsSep " " (folder: "-F${folder}") (
    [
      app-frameworks
      maplibre-framework
    ]
    ++ lib.concatMap (module: module.frameworks) modules
  );
  # The packages compiled are those that locks/app.json names, which has to
  # agree with the versions the project pins.
  revisions = map (pin: pin.state.revision) (lib.importJSON ../../ios_scripts/Package.resolved).pins;
  locked =
    map (dependency: dependency.state.checkoutState.revision)
      (lib.importJSON ./locks/app.json).state.object.dependencies;
in
assert lib.assertMsg (
  lib.naturalSort revisions == lib.naturalSort locked
) "nix/ios/locks/app.json does not match ios_scripts/Package.resolved";
stdenvNoCC.mkDerivation {
  name = "all-about-olaf-simulator";
  # Its debug information names the folder of all that it was built from. A
  # debugger can use them where they exist, but whoever fetches the app does not
  # need them, and Nix would fetch gigabytes along with it.
  __structuredAttrs = true;
  unsafeDiscardReferences.out = true;
  dontUnpack = true;
  nativeBuildInputs = [
    compiler-env
  ];

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR"
    app="$PWD/AllAboutAnything.app"
    mkdir -p "$app/Frameworks"

    # Of what CocoaPods lists, its own pods are in the libraries here; what is
    # left is Apple's.
    settings="$(<${app-resources}/link-settings)"
    flags=()
    for name in $(grep -oE -- ' -l[^ ]+' <<<"$settings" | sed 's/ -l//'); do
      if ! grep -qxF "''${name%Nix}" ${app-resources}/pods; then
        flags+=("-l$name")
      elif [[ " ${toString compiled} " != *" ''${name%Nix} "* ]]; then
        echo "error: nothing here compiles the pod $name; add it to nix/ios/default.nix" >&2
        exit 1
      fi
    done
    flags+=($(grep -oE -- '-(weak_)?framework [^ ]+' <<<"$settings"))

    compiler-env ${swift-compiler}/usr/bin/clang -target arm64-apple-ios27.0-simulator -isysroot ${sdk} \
      -resource-dir ${swiftResources}/clang -fuse-ld=lld --ld-path=${bundle}/toolset/bin/ld64.lld \
      -L${swiftResources}/iphonesimulator -L${sdk}/usr/lib/swift ${searches} \
      -Xlinker -rpath -Xlinker /usr/lib/swift -Xlinker -rpath -Xlinker @executable_path/Frameworks \
      -Xlinker -dead_strip -rdynamic -Xlinker -no_deduplicate -fobjc-link-runtime -ObjC \
      -force_load ${app-code}/libAllAboutAnything.a ${app-code.providerObjects}/*.o \
      ${toString libraries} "''${flags[@]}" -framework MapLibre \
      -Xlinker -force_load -Xlinker ${lib.head other-modules.RNSentry.frameworks}/Sentry.framework/Sentry \
      -sectcreate __TEXT __entitlements ${app-resources}/entitlements \
      -o "$app/AllAboutAnything"

    # A simulator reads these from the program, not from a signature.
    grep -aq application-identifier "$app/AllAboutAnything"

    # CocoaPods leaves out what only a compiler reads, and the other processor.
    for framework in ${app-frameworks}/*.framework ${maplibre-framework}/*.framework; do
      name="$(basename "$framework" .framework)"
      cp -r "$framework" "$app/Frameworks/"
      chmod -R u+w "$app/Frameworks/$name.framework"
      rm -rf "$app/Frameworks/$name.framework"/{Headers,PrivateHeaders,Modules}
      binary="$app/Frameworks/$name.framework/$name"
      if [ "$(compiler-env ${bundle}/toolset/bin/lipo -archs "$binary" | wc -w)" -gt 1 ]; then
        compiler-env ${bundle}/toolset/bin/lipo "$binary" -extract arm64 -output "$binary.arm64"
        mv "$binary.arm64" "$binary"
      fi
    done

    cp -r ${icons}/app/. ${launch-screen}/. ${app-resources}/app/. ${app-intents}/. "$app/"
    printf 'APPL????' >"$app/PkgInfo"
    chmod -R u+w "$app"
    cp -r ${package-resources}/. "$app/"
    chmod -R u+w "$app"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Debug-iphonesimulator
    cp -r AllAboutAnything.app $out/Debug-iphonesimulator/
    runHook postInstall
  '';
  dontFixup = true;
}
