# What a podspec says to compile, as JSON. CocoaPods reads it, so an update that
# moves files or changes settings needs no change here.
{
  lib,
  cocoapods,
  nodejs_24,
  npm-package,
  runCommand,
  compiler-env,
}:
{
  name,
  # The npm package it comes in, where in it, and any others it looks for
  npm,
  podspec ? "${name}.podspec",
  npmDependencies ? [ ],
  # What the Podfile sets for it
  environment ? { },
}:
let
  # What some podspecs read from the app's package.json
  app = builtins.toJSON (
    lib.filterAttrs (key: _: lib.elem key [ "enriched-markdown" "reanimated" "worklets" ]) (
      lib.importJSON ../../../package.json
    )
  );
in
runCommand "podspec-${name}.json"
  {
    nativeBuildInputs = [
      compiler-env
      nodejs_24
    ];
    env = {
      LANG = "C.UTF-8";
      # Some podspecs check versions with semver, which npm brings along.
      NODE_PATH = "${nodejs_24}/lib/node_modules/npm/node_modules";
      GEM_HOME = "${cocoapods}/gems";
      GEM_PATH = "${cocoapods}/gems";
      RCT_NEW_ARCH_ENABLED = "1";
      RCT_USE_PREBUILT_RNCORE = "1";
      RCT_USE_RN_DEP = "1";
    }
    // environment;
    inherit app;
    passAsFile = [ "app" ];
  }
  ''
    export HOME="$TMPDIR"
    mkdir -p app/ios
    cp $appPath app/package.json
    ${lib.concatMapStrings (dependency: ''
      mkdir -p app/node_modules/${dirOf dependency}
      cp -r ${npm-package dependency} app/node_modules/${dependency}
    '') ([ npm "react-native" ] ++ npmDependencies)}
    # ExpoSQLite's copies files into its package as it loads.
    chmod -R u+w app
    cd app/ios
    compiler-env ${cocoapods}/ruby/bin/ruby ${./podspec.rb} ../node_modules/react-native ../node_modules/${npm}/${podspec} >output
    # Podspecs may print as they load.
    sed -n '/^{$/,$p' output >$out
  ''
