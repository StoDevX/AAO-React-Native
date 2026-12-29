# The app's JavaScript and the images it loads, bundled as `mise run bundle:ios`
# does for the UI tests in CI. That is a build for testing: Metro takes a
# `.mock.ts` file over the one it stands in for, so Sentry never starts.
{
  lib,
  stdenvNoCC,
  nodejs_24,
  pnpmConfigHook,
  pnpm_12,
  sqlite,
  writableTmpDirAsHomeHook,
  zstd,
  npm-packages,
  variant,
}:
stdenvNoCC.mkDerivation {
  name = "all-about-olaf-javascript";
  src = lib.fileset.toSource {
    root = ../..;
    # What the bundle never reads
    fileset = lib.fileset.difference ../.. (
      lib.fileset.unions [
        ../../.github
        ../../flake.lock
        ../../flake.nix
        ../../ios
        ../../ios_scripts
        ../../macos
        ../../nix
        ../../uitests
        (lib.fileset.fileFilter (file: file.hasExt "swift") ../../modules)
      ]
    );
  };

  nativeBuildInputs = [
    nodejs_24
    pnpmConfigHook
    pnpm_12
    sqlite
    writableTmpDirAsHomeHook
    zstd
  ];
  pnpmDeps = npm-packages;

  env = {
    APP_VARIANT = variant;
    APP_MODE = "mocked";
    CI = "1";
    EXPO_NO_TELEMETRY = "1";
    EXPO_OFFLINE = "1";
    # As bundle:ios sets them
    EXPO_UNSTABLE_METRO_OPTIMIZE_GRAPH = "1";
    EXPO_UNSTABLE_TREE_SHAKING = "1";
    KEEP_UITEST_FIXTURES = "1";
  };

  buildPhase = ''
    runHook preBuild
    mkdir bundle
    export PATH="$PWD/node_modules/.bin:$PATH"
    node scripts/bundle-data.mjs --bundle-into-app data/ docs/
    expo export:embed --reset-cache --entry-file index.js --dev false --platform ios \
      --bundle-output bundle/main.jsbundle --sourcemap-output bundle/main.jsbundle.map \
      --assets-dest bundle --max-workers "$NIX_BUILD_CORES"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cp -r bundle $out
    runHook postInstall
  '';
  dontFixup = true;
}
