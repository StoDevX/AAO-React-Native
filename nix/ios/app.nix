# The app, linked and put together for the simulator from what Nix compiled
# apart, without Xcode's build system. It holds no JavaScript yet, so it needs
# Metro or a bundle beside it to run.
{
  lib,
  stdenvNoCC,
  nodejs_24,
  app-code,
  app-frameworks,
  cocoapods,
  expo-modules,
  icons,
  ios-env,
  launch-screen,
  maplibre-framework,
  native-packages,
  native-pods,
  other-modules,
  project,
  swift,
  swift-env,
  swift-modules,
  toolchain,
  x86sim-env,
}:
let
  # As project.nix has it: Nix's sandbox has no lookup service for ios-env to hide.
  sandboxed-ios-env = ios-env.override { environment = x86sim-env; };

  bundle = "${toolchain}/.swiftpm/swift-sdks/darwin.artifactbundle";
  platform = "${bundle}/Developer/Platforms/iPhoneSimulator.platform/Developer";
  sdk = "${platform}/SDKs/iPhoneSimulator.sdk";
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
    nodejs_24
    sandboxed-ios-env
    swift-env
  ];
  env = {
    inherit (project) APP_VARIANT;
    CI = "1";
    EXPO_NO_TELEMETRY = "1";
    LANG = "C.UTF-8";
  };

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR" IOS_HOME="$TMPDIR/ios-home"
    app="$PWD/AllAboutAnything.app"
    mkdir -p "$app/Frameworks"

    # CocoaPods lists all that the app links. Its pods are in the libraries
    # here; what is left is Apple's.
    settings="$(sed -n 's/^OTHER_LDFLAGS = //p' '${project}/ios/Pods/Target Support Files/Pods-AllAboutAnything/Pods-AllAboutAnything.debug.xcconfig' | tr -d '"')"
    flags=()
    for name in $(grep -oE -- ' -l[^ ]+' <<<"$settings" | sed 's/ -l//'); do
      if [ ! -d "${project}/ios/Pods/Target Support Files/''${name%Nix}" ]; then
        flags+=("-l$name")
      elif [[ " ${toString compiled} " != *" ''${name%Nix} "* ]]; then
        echo "error: nothing here compiles the pod $name; add it to nix/ios/default.nix" >&2
        exit 1
      fi
    done
    flags+=($(grep -oE -- '-(weak_)?framework [^ ]+' <<<"$settings"))

    swift-env ${swift}/usr/bin/clang -target arm64-apple-ios27.0-simulator -isysroot ${sdk} \
      -resource-dir ${swiftResources}/clang -fuse-ld=lld --ld-path=${bundle}/toolset/bin/ld64.lld \
      -L${swiftResources}/iphonesimulator -L${sdk}/usr/lib/swift ${searches} \
      -Xlinker -rpath -Xlinker /usr/lib/swift -Xlinker -rpath -Xlinker @executable_path/Frameworks \
      -Xlinker -dead_strip -rdynamic -Xlinker -no_deduplicate -fobjc-link-runtime -ObjC \
      -force_load ${app-code}/libAllAboutAnything.a ${app-code.providerObjects}/*.o \
      ${toString libraries} "''${flags[@]}" -framework MapLibre \
      -Xlinker -force_load -Xlinker ${lib.head other-modules.RNSentry.frameworks}/Sentry.framework/Sentry \
      -o "$app/AllAboutAnything"

    # CocoaPods leaves out what only a compiler reads, and the other processor.
    for framework in ${app-frameworks}/*.framework ${maplibre-framework}/*.framework; do
      name="$(basename "$framework" .framework)"
      cp -r "$framework" "$app/Frameworks/"
      chmod -R u+w "$app/Frameworks/$name.framework"
      rm -rf "$app/Frameworks/$name.framework"/{Headers,PrivateHeaders,Modules}
      binary="$app/Frameworks/$name.framework/$name"
      if [ "$(swift-env ${bundle}/toolset/bin/lipo -archs "$binary" | wc -w)" -gt 1 ]; then
        swift-env ${bundle}/toolset/bin/lipo "$binary" -extract arm64 -output "$binary.arm64"
        mv "$binary.arm64" "$binary"
      fi
    done

    cp -r ${icons}/app/. ${launch-screen}/. "$app/"
    cp ${project}/ios/AllAboutAnything/PrivacyInfo.xcprivacy ${project}/ios/AllAboutAnything/Supporting/Expo.plist "$app/"
    printf 'APPL????' >"$app/PkgInfo"
    chmod -R u+w "$app"
    GEM_HOME=${cocoapods}/gems GEM_PATH=${cocoapods}/gems swift-env ${cocoapods}/ruby/bin/ruby \
      ${./app-resources.rb} ${project}/ios ${icons}/Info.plist "$(cat ${project}/made-in)" "$app"

    # The packages' own resources, which SwiftPM would name for them
    ${lib.concatMapStrings (package: ''
      resources="$app/${package.bundle}.bundle"
      cp -r ${package}/Resources "$resources"
      chmod -R u+w "$resources"
      find "$resources" -name '*.xcstrings' | while read -r strings; do
        ios-env ${platform}/usr/bin/xcstringstool compile --output-directory "$resources" "$strings" </dev/null
        rm "$strings"
      done
      cat >"$resources/Info.plist" <<'PLIST'
      ${lib.generators.toPlist { escape = true; } {
        CFBundleDevelopmentRegion = "en";
        CFBundleIdentifier = "${lib.toLower package.package}.resources";
        CFBundleInfoDictionaryVersion = "6.0";
        CFBundleName = package.bundle;
        CFBundlePackageType = "BNDL";
        CFBundleSupportedPlatforms = [ "iPhoneSimulator" ];
        MinimumOSVersion = "15.0";
      }}
      PLIST
    '') native-packages}

    # The app's config, which expo-constants reads
    constants="$(realpath -e ${project}/node_modules/expo-constants || realpath -e ${project}/node_modules/.pnpm/node_modules/expo-constants)"
    (cd ${project} && node "$constants/scripts/getAppConfig.js" ${project} "$app/EXConstants.bundle" ios true development)
    [ -s "$app/EXConstants.bundle/app.config" ]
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
