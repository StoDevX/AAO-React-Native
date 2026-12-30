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
  app-packages,
  npm-packages,
  variant,
}:
let
  # A folder without its tests, or the code that Metro does not bundle for iOS.
  # A file that is missed here stops the build: Metro cannot resolve it.
  bundled =
    folder:
    lib.fileset.fromSource (
      lib.cleanSourceWith {
        src = folder;
        filter =
          path: type:
          let
            name = baseNameOf path;
          in
          if type == "directory" then
            !lib.elem name [
              "__tests__"
              "android"
              "ios"
            ]
          else
            !lib.hasInfix ".test." name
            && !lib.hasInfix ".android." name
            && !lib.any (extension: lib.hasSuffix extension name) [
              ".md"
              ".podspec"
              ".swift"
            ];
      }
    );
in
stdenvNoCC.mkDerivation {
  name = "all-about-olaf-javascript";
  # Only what the bundle reads, so that a change to a test, a script, the data or
  # native code does not make it again
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      (bundled ../../app)
      (bundled ../../modules)
      # Expo loads these to read app.config.ts
      (bundled ../../plugins)
      (bundled ../../source)
      ../../app.config.ts
      ../../babel.config.js
      ../../images/icons
      ../../images/map
      ../../images/streaming
      ../../index.js
      ../../metro.config.js
      ../../tsconfig.json
      # The one part of the data that is in the app, and what copies it there
      ../../data/sources.yaml
      ../../scripts/build-sources.mjs
      # Which metro.config.js loads
      ../../scripts/empty-fixture.json
      ../../scripts/metro-fixtures.mjs
      ../../scripts/metro-yaml-transformer.mjs
      ../../scripts/yaml-module.mjs
    ];
  };

  # The npm packages' own files, less what only developers use
  postPatch = ''
    cp -r --no-preserve=mode ${app-packages}/. .
  '';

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
    node scripts/build-sources.mjs data/sources.yaml docs/sources.json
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
