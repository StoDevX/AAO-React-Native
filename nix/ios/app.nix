# The app and its UI tests, compiled for the simulator. It holds no JavaScript
# yet, so it needs Metro or a bundle beside it to run.
{
  lib,
  stdenvNoCC,
  nodejs_24,
  unzip,
  expo-modules,
  ios-env,
  native-packages,
  native-pods,
  other-modules,
  project,
  swift-dependencies,
  swift-modules,
  x86sim-env,
}:
let
  sandboxed-ios-env = ios-env.override { environment = x86sim-env; };

  # The lock file holds what Xcode records once it has fetched the packages,
  # which has to agree with the versions the project pins.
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
  nativeBuildInputs = [
    sandboxed-ios-env
    nodejs_24
    unzip
  ];

  # The generated project remembers this path.
  unpackPhase = ''
    cp -r --no-preserve=ownership ${project} source
    chmod -R u+w source
    cd source
    ${lib.concatMapStrings (pod: ''
      cp ${pod}/lib/lib${pod.podName}.a "${pod.installed}/lib${pod.podName}Nix.a"
    '') native-pods}
    mkdir swift-modules
    ${lib.concatMapStrings
      (module: ''
        cp ${module}/lib${module.podName}.a "${module.installed}/lib${module.podName}Nix.a"
        cp -r ${module}/${module.podName}.swiftmodule swift-modules/
      '')
      (
        lib.filter lib.isDerivation (
          lib.concatMap lib.attrValues [
            swift-modules
            expo-modules
            other-modules
          ]
        )
      )
    }
  '';

  env = {
    inherit (project) APP_VARIANT;
    CI = "1";
    CODE_SIGNING_DISABLED = "true";
    EXPO_NO_TELEMETRY = "1";
    SKIP_BUNDLING = "true";
  };

  configurePhase = ''
    export IOS_HOME="$TMPDIR/ios-home"
    export PATH="$PWD/node_modules/.bin:$PATH"
    mkdir -p DerivedData/SourcePackages
    resolved=ios/AllAboutAnything.xcworkspace/xcshareddata/swiftpm
    mkdir -p "$resolved"
    cp ios_scripts/Package.resolved "$resolved/"
  ''
  + swift-dependencies {
    pname = "app";
    lock = ./locks/app.json;
    directory = "DerivedData/SourcePackages";
  }
  + ''
    # Compiled already, in place of their source
    ${lib.concatMapStrings (built: ''
      rm -rf DerivedData/SourcePackages/checkouts/${built.package}
      cp -r ${built} DerivedData/SourcePackages/checkouts/${built.package}
      chmod -R u+w DerivedData/SourcePackages/checkouts/${built.package}
    '') native-packages}
  '';

  buildPhase = ''
    runHook preBuild
    export NODE_OPTIONS="--require=$IOS_HOME/.local/share/x86sim/tools/dev/cocoapods/node-linux.js"
    ios-env xcodebuild build-for-testing \
      -workspace ios/AllAboutAnything.xcworkspace -scheme AllAboutAnything \
      -configuration Debug -sdk iphonesimulator \
      -derivedDataPath "$PWD/DerivedData" \
      -disableAutomaticPackageResolution \
      -only-testing:AllAboutAnythingUITests \
      CODE_SIGN_IDENTITY= CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir $out
    cp -r DerivedData/Build/Products/*.xctestrun $out/
    mkdir $out/Debug-iphonesimulator
    cp -r DerivedData/Build/Products/Debug-iphonesimulator/*.app $out/Debug-iphonesimulator/
    runHook postInstall
  '';
  dontFixup = true;
}
