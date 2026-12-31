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
  app-packages,
  expo-macros,
  expo-modules,
  ios-env,
  native-pods,
  npm-packages,
  other-modules,
  pod-downloads,
  swift-modules,
  x86sim-env,
  variant,
}:
let
  # Nix's sandbox has no lookup service for ios-env to hide.
  sandboxed-ios-env = ios-env.override { environment = x86sim-env; };

  modules = lib.filter lib.isDerivation (
    lib.concatMap lib.attrValues [
      swift-modules
      expo-modules
      other-modules
    ]
  );
  # What React Native calls the code it generates for each
  generated = lib.filter (library: library != null) (
    map (pod: pod.library or null) (native-pods ++ modules)
  );
in
stdenvNoCC.mkDerivation {
  name = "ios-project-${variant}";
  # Only what the native build reads, so that a change to a screen, a module's
  # TypeScript or the data compiles nothing. Its Swift is compiled apart (see
  # swift-modules.nix).
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../app.config.ts
      ../../assets
      ../../ios/ci_scripts
      ../../ios_scripts
      # Which app.config.ts imports
      ../../modules/colors/adaptive-colors.json
      (lib.fileset.fileFilter (
        file:
        file.hasExt "podspec"
        || lib.elem file.name [
          "expo-module.config.json"
          "package.json"
        ]
      ) ../../modules)
      (lib.fileset.fileFilter (file: !lib.hasInfix ".test." file.name) ../../plugins)
      ../../react-native.config.js
      ../../tsconfig.json
    ];
  };

  # The npm packages' own files, less what only developers use
  postPatch = ''
    cp -r --no-preserve=mode ${app-packages}/. .
    # plugins/with-app-intents.ts lists these by name, so their contents, which
    # app-sources.nix takes, are left out.
    mkdir -p modules/campus-answers/ios/AppTarget
    touch ${
      lib.concatMapStringsSep " " (file: "modules/campus-answers/ios/AppTarget/${file}") (
        lib.attrNames (builtins.readDir ../../modules/campus-answers/ios/AppTarget)
      )
    }
  '';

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
    # Pods that Nix compiles itself (nix/ios/pods). CocoaPods lists each in the
    # settings app.nix links by, so it needs a library to find, if an empty one.
    ${lib.concatMapStrings (pod: ''
      package="${pod.installed}"
      cat ${./pods/prebuilt.rb} >>"$package/${pod.podName}.podspec"
      echo '!<arch>' >"$package/lib${pod.podName}Nix.a"
      touch "$package/Empty.cxx"
    '') native-pods}
    # Swift modules, whoever's they are, likewise (nix/ios/swift-modules.nix,
    # expo-modules.nix and other-modules.nix)
    ${lib.concatMapStrings (module: ''
      cat ${./swift-modules.rb} >>"${module.installed}/${module.podName}.podspec"
      echo '!<arch>' >"${module.installed}/lib${module.podName}Nix.a"
      touch "${module.installed}/Empty.cxx"
    '') modules}

    # The code React Native generates for them is in those libraries too, so its
    # own pod keeps only what is written for the app as a whole.
    cat >>"$(realpath -e node_modules/react-native)/scripts/codegen/templates/ReactCodegen.podspec.template" <<'RUBY'
    .tap do |spec|
      spec.exclude_files = Array(spec.attributes_hash["exclude_files"]) + %w[${
        lib.concatMapStringsSep " " (
          library: "${library}/*.mm react/renderer/components/${library}/*.cpp"
        ) generated
      }]
    end
    RUBY

    # Xcode's object IDs, counted rather than random, so that the project comes
    # out the same each time. One of digits alone would be read back as a number.
    for project in node_modules/.pnpm/xcode@*/node_modules/xcode/lib/pbxProject.js; do
      sed -E -i 's/(uuid\.v4|crypto\.randomUUID)\(\)/("AA" + (global.xcodeObjects = (global.xcodeObjects || 0) + 1).toString(16).padStart(22, "0"))/' "$project"
      grep -q xcodeObjects "$project"
    done

    # Expo gives its scan for modules five seconds, which a busy disk can take.
    for scanner in node_modules/.pnpm/expo-modules-autolinking@*/node_modules/expo-modules-autolinking/build/platforms/apple/moduleScanner.js; do
      substituteInPlace "$scanner" --replace-fail 'timeout: 5000' 'timeout: 120000'
    done

    # The UI tests are compiled apart (see uitests.nix), so their target is empty.
    mkdir uitests
    cp -r ios/ci_scripts "$TMPDIR/ci_scripts"
    ios-env expo prebuild --platform ios --clean --no-install
    cp -r "$TMPDIR/ci_scripts" ios/
    # x86sim sets RUBYOPT itself, so the Podfile loads this.
    sed -i "1i require '${./counted-ids.rb}'" ios/Podfile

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
    # pnpm's own records, which hold the time and a temporary path
    rm node_modules/.modules.yaml node_modules/.pnpm-workspace-state-v1.json
    cp -a . $out
    # Some of its files name the folder it was made in.
    echo "$PWD" >$out/made-in
    runHook postInstall
  '';
  # Xcode's files and other packages' scripts; nothing here is Nix's to fix.
  dontFixup = true;
}
