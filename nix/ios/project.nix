# The checkout as `mise run prebuild` leaves it, made without a network: npm
# packages installed, ios/ generated for one app variant, and its pods in place.
{
  lib,
  stdenvNoCC,
  nodejs_24,
  pnpmConfigHook,
  pnpm_12,
  sqlite,
  writableTmpDirAsHomeHook,
  zstd,
  expo-macros,
  ios-env,
  npm-packages,
  pod-downloads,
  x86sim-env,
  variant ? "aao",
}:
let
  # Nix's sandbox has no lookup service for ios-env to hide.
  sandboxed-ios-env = ios-env.override { environment = x86sim-env; };
in
stdenvNoCC.mkDerivation {
  name = "ios-project-${variant}";
  # Only what the native build reads, so that a change to a screen, a module's
  # TypeScript or the data compiles nothing.
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../app.config.ts
      ../../assets
      ../../ios/ci_scripts
      ../../ios_scripts
      (lib.fileset.fileFilter (
        file: !(file.hasExt "ts" || file.hasExt "tsx")
      ) ../../modules)
      ../../package.json
      ../../patches
      (lib.fileset.fileFilter (file: !lib.hasInfix ".test." file.name) ../../plugins)
      ../../pnpm-lock.yaml
      ../../pnpm-workspace.yaml
      ../../react-native.config.js
      ../../tsconfig.json
      ../../uitests
    ];
  };

  nativeBuildInputs = [
    sandboxed-ios-env
    nodejs_24
    pnpmConfigHook
    pnpm_12
    sqlite
    writableTmpDirAsHomeHook
    zstd
  ];
  pnpmDeps = npm-packages;

  env = pod-downloads // {
    APP_VARIANT = variant;
    CI = "1";
    EXPO_NO_TELEMETRY = "1";
    EXPO_OFFLINE = "1";
  };

  buildPhase = ''
    runHook preBuild
    export IOS_HOME="$TMPDIR/ios-home"
    export PATH="$PWD/node_modules/.bin:$PATH"

    # Expo ships these macros built for a Mac only.
    for package in node_modules/.pnpm/expo-modules-macros@*/node_modules/expo-modules-macros; do
      install -m755 ${expo-macros}/bin/ExpoModulesMacros "$package/apple/ExpoModulesMacros"
    done
    # Pods that Nix compiles itself (nix/ios/pods). CocoaPods links a library in
    # place of their sources, which app.nix puts there.
    screens="$(realpath node_modules/react-native-screens)"
    substituteInPlace "$screens/RNScreens.podspec" \
      --replace-fail "source_files_exts = '{h,m,mm,cpp}'" "source_files_exts = 'h'" \
      --replace-fail 'source_files = ["ios/**/*.#{source_files_exts}"]' 'source_files = ["ios/**/*.#{source_files_exts}", "Empty.m"]' \
      --replace-fail '["common/cpp/**/*.{cpp,h}", "cpp/**/*.{cpp,h}"]' '["common/cpp/**/*.h", "cpp/**/*.h"]' \
      --replace-fail '  s.requires_arc = true' '  s.requires_arc = true
      s.vendored_libraries = "libRNScreensNix.a"'
    echo '!<arch>' >"$screens/libRNScreensNix.a"
    # With nothing to compile, CocoaPods would leave out the module that Expo
    # Router imports.
    touch "$screens/Empty.m"

    # Expo gives its scan for modules five seconds, which a busy disk can take.
    for scanner in node_modules/.pnpm/expo-modules-autolinking@*/node_modules/expo-modules-autolinking/build/platforms/apple/moduleScanner.js; do
      substituteInPlace "$scanner" --replace-fail 'timeout: 5000' 'timeout: 120000'
    done

    cp -r ios/ci_scripts "$TMPDIR/ci_scripts"
    ios-env expo prebuild --platform ios --clean --no-install
    cp -r "$TMPDIR/ci_scripts" ios/

    # CocoaPods registers its public index even when no pod comes from there, as
    # none does here. This is one with nothing in it.
    trunk="$IOS_HOME/.cocoapods/repos/trunk"
    mkdir -p "$trunk"
    echo https://cdn.cocoapods.org/ >"$trunk/.url"
    printf -- '---\nmin: 1.0.0\nlast: %s\nprefix_lengths: [1, 1, 1]\n' 1.16.2 >"$trunk/CocoaPods-version.yml"

    # x86sim's stand-ins for the Mac commands that React Native's scripts call
    linux="$IOS_HOME/.local/share/x86sim/tools/dev/cocoapods/node-linux.js"
    echo 'export NODE_OPTIONS="--require=$HOME/.local/share/x86sim/tools/dev/cocoapods/node-linux.js"' >ios/.xcode.env.local
    (
      cd ios
      NODE_OPTIONS="--require=$linux" ios-env pod install 2>&1 | tee "$TMPDIR/pods.log"
    )
    # It exits 0 even when the scan for Expo's modules fails.
    if grep 'error:' "$TMPDIR/pods.log"; then exit 1; fi
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cp -a . $out
    runHook postInstall
  '';
  # Xcode's files and other packages' scripts; nothing here is Nix's to fix.
  dontFixup = true;
}
